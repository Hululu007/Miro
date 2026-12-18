import assert from "node:assert/strict";
import test from "node:test";
import worker, { MAX_MEDIA_BYTES } from "./src/index.js";

/** In-memory mock implementing the Cloudflare R2Bucket subset used by the worker. */
class MemoryR2Bucket {
  constructor() {
    this.store = new Map();
  }

  async get(key) {
    const entry = this.store.get(key);
    if (!entry) return null;
    return {
      async json() {
        return JSON.parse(new TextDecoder().decode(entry));
      },
      async arrayBuffer() {
        return entry.buffer.slice(
          entry.byteOffset,
          entry.byteOffset + entry.byteLength
        );
      },
    };
  }

  async put(key, value) {
    if (typeof value === "string") {
      this.store.set(key, new TextEncoder().encode(value));
    } else if (value instanceof ArrayBuffer) {
      this.store.set(key, new Uint8Array(value));
    } else if (ArrayBuffer.isView(value)) {
      this.store.set(
        key,
        new Uint8Array(value.buffer, value.byteOffset, value.byteLength)
      );
    } else {
      throw new TypeError("Unsupported value type");
    }
  }
}

const VALID_HASH = "a1b2c3d4e5f60718293a4b5c6d7e8f90";

test("health check and input validation", async () => {
  const env = { REEL_BUCKET: new MemoryR2Bucket() };

  const health = await worker.fetch(new Request("https://sync.test/health"), env);
  assert.equal(health.status, 200);
  assert.equal((await health.json()).status, "ok");

  const badHash = await worker.fetch(
    new Request("https://sync.test/api/sync/not-a-valid-hash/version"),
    env
  );
  assert.equal(badHash.status, 400);
});

test("version, push, and incremental pull flow", async () => {
  const env = { REEL_BUCKET: new MemoryR2Bucket() };

  // Initial version is 0
  const v0Resp = await worker.fetch(
    new Request(`https://sync.test/api/sync/${VALID_HASH}/version`),
    env
  );
  assert.equal(v0Resp.status, 200);
  assert.equal((await v0Resp.json()).version, 0);

  // Push delta #1 (encrypted base64 blob)
  const p1Resp = await worker.fetch(
    new Request(`https://sync.test/api/sync/${VALID_HASH}/push`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ payload: "UkxHMV9lbmNyeXB0ZWRfZGVsdGFfMQ==" }),
    }),
    env
  );
  assert.equal(p1Resp.status, 200);
  assert.equal((await p1Resp.json()).version, 1);

  // Push delta #2
  const p2Resp = await worker.fetch(
    new Request(`https://sync.test/api/sync/${VALID_HASH}/push`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ payload: "UkxHMV9lbmNyeXB0ZWRfZGVsdGFfMg==" }),
    }),
    env
  );
  assert.equal(p2Resp.status, 200);
  assert.equal((await p2Resp.json()).version, 2);

  // Pull since=0 returns both deltas in order
  const fullPull = await worker.fetch(
    new Request(`https://sync.test/api/sync/${VALID_HASH}/pull?since=0`),
    env
  );
  assert.equal(fullPull.status, 200);
  const fullJson = await fullPull.json();
  assert.equal(fullJson.version, 2);
  assert.equal(fullJson.deltas.length, 2);
  assert.equal(fullJson.deltas[0].version, 1);
  assert.equal(fullJson.deltas[1].version, 2);

  // Pull since=1 returns only delta #2
  const incPull = await worker.fetch(
    new Request(`https://sync.test/api/sync/${VALID_HASH}/pull?since=1`),
    env
  );
  const incJson = await incPull.json();
  assert.equal(incJson.version, 2);
  assert.equal(incJson.deltas.length, 1);
  assert.equal(incJson.deltas[0].payload, "UkxHMV9lbmNyeXB0ZWRfZGVsdGFfMg==");
});

test("encrypted media PUT/GET and 500 KB size guard", async () => {
  const env = { REEL_BUCKET: new MemoryR2Bucket() };
  const sampleEnc = new Uint8Array([82, 76, 77, 49, 1, 2, 3, 4, 5, 6]);

  // Upload encrypted still frame
  const putResp = await worker.fetch(
    new Request(`https://sync.test/api/sync/${VALID_HASH}/media/note_abc-123`, {
      method: "PUT",
      headers: { "Content-Type": "application/octet-stream" },
      body: sampleEnc,
    }),
    env
  );
  assert.equal(putResp.status, 200);
  const putJson = await putResp.json();
  assert.equal(putJson.ok, true);
  assert.equal(putJson.size, sampleEnc.byteLength);

  // Download encrypted still frame
  const getResp = await worker.fetch(
    new Request(`https://sync.test/api/sync/${VALID_HASH}/media/note_abc-123`),
    env
  );
  assert.equal(getResp.status, 200);
  const downloaded = new Uint8Array(await getResp.arrayBuffer());
  assert.deepEqual(downloaded, sampleEnc);

  // Oversized (> 500 KB) media is rejected with 413
  const oversized = new Uint8Array(MAX_MEDIA_BYTES + 1);
  const rejectResp = await worker.fetch(
    new Request(`https://sync.test/api/sync/${VALID_HASH}/media/note_big`, {
      method: "PUT",
      headers: { "Content-Type": "application/octet-stream" },
      body: oversized,
    }),
    env
  );
  assert.equal(rejectResp.status, 413);

  // Missing media returns 404
  const missingResp = await worker.fetch(
    new Request(`https://sync.test/api/sync/${VALID_HASH}/media/note_missing`),
    env
  );
  assert.equal(missingResp.status, 404);
});
