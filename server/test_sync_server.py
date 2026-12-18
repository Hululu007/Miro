"""End-to-end HTTP + SQLite tests for the ReelLog personal VPS sync server."""

from __future__ import annotations

import json
import socket
import tempfile
import threading
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

import uvicorn

from app import create_app


def _find_free_port() -> int:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.bind(("127.0.0.1", 0))
        return int(s.getsockname()[1])


def _http_json(
    base_url: str,
    path: str,
    *,
    method: str = "GET",
    token: str | None = None,
    body: dict[str, Any] | None = None,
) -> tuple[int, dict[str, Any]]:
    headers = {"Accept": "application/json"}
    if token is not None:
        headers["X-ReelLog-Token"] = token
    data = None
    if body is not None:
        data = json.dumps(body).encode("utf-8")
        headers["Content-Type"] = "application/json"

    req = urllib.request.Request(
        f"{base_url}{path}", data=data, headers=headers, method=method
    )
    try:
        with urllib.request.urlopen(req, timeout=5) as resp:
            return resp.status, json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as err:
        raw = err.read().decode("utf-8")
        return err.code, json.loads(raw) if raw else {}


def test_vps_sync_protocol_end_to_end() -> None:
    token = "test-reellog-secret-token"
    with tempfile.TemporaryDirectory() as tmpdir:
        db_path = str(Path(tmpdir) / "reellog_test.db")
        app = create_app(db_path=db_path, api_token=token)
        port = _find_free_port()
        config = uvicorn.Config(app, host="127.0.0.1", port=port, log_level="error")
        server = uvicorn.Server(config)

        thread = threading.Thread(target=server.run, daemon=True)
        thread.start()
        base_url = f"http://127.0.0.1:{port}"

        # Wait for server to bind
        for _ in range(50):
            try:
                code, health = _http_json(base_url, "/health")
                if code == 200 and health["status"] == "ok":
                    break
            except Exception:
                time.sleep(0.05)

        try:
            # 1. Missing / wrong token rejected with 401
            code, _ = _http_json(base_url, "/api/sync/version")
            assert code == 401
            code, _ = _http_json(base_url, "/api/sync/version", token="wrong")
            assert code == 401

            # 2. Initial version is 0
            code, ver0 = _http_json(base_url, "/api/sync/version", token=token)
            assert code == 200
            assert ver0["version"] == 0

            # 3. Push initial media, session, review, note, source
            push_body = {
                "media_items": [
                    {
                        "id": "bgm_frieren",
                        "title": "葬送的芙莉莲",
                        "category": "日漫",
                        "status": "watching",
                        "total_episodes": 28,
                        "current_episode": 8,
                        "current_ep_title": "葬送的芙莉莲",
                        "last_position_sec": 980,
                        "air_weekday": 5,
                        "meta_json": "{}",
                        "updated_at": "2026-12-18T10:00:00Z",
                    }
                ],
                "watch_sessions": [
                    {
                        "session_id": "sess-uuid-1",
                        "media_id": "bgm_frieren",
                        "episode_num": 8,
                        "episode_title": "葬送的芙莉莲",
                        "start_time": "2026-12-18T09:00:00Z",
                        "end_time": "2026-12-18T09:24:00Z",
                        "wall_duration_sec": 1440,
                        "media_duration_sec": 1440,
                        "playback_speed": 1.0,
                        "rewatch_count": 1,
                        "device_type": "android_phone",
                        "is_manual": False,
                        "created_at": "2026-12-18T09:24:00Z",
                    }
                ],
                "reviews": [
                    {
                        "review_id": "rev-1",
                        "media_id": "bgm_frieren",
                        "rating": 5.0,
                        "content": "极简克制的奇幻公路片",
                        "ticket_style": "light",
                        "watched_summary": "2026.12.18 · 24m",
                        "is_deleted": False,
                        "updated_at": "2026-12-18T10:00:00Z",
                    }
                ],
                "timestamp_notes": [
                    {
                        "note_id": "note-1",
                        "media_id": "bgm_frieren",
                        "episode_num": 8,
                        "media_timestamp_sec": 312,
                        "note_text": "花田魔法镜头",
                        "created_at": "2026-12-18T09:10:00Z",
                    }
                ],
                "video_sources": [
                    {
                        "source_id": "src-1",
                        "name": "Kazumi 规则源",
                        "type": "rule_json",
                        "rule_payload": "{}",
                        "priority": 1,
                        "enabled": True,
                        "updated_at": "2026-12-18T10:00:00Z",
                    }
                ],
            }
            code, res1 = _http_json(
                base_url, "/api/sync/push", method="POST", token=token, body=push_body
            )
            assert code == 200
            assert res1["version"] == 1
            assert res1["applied"]["watch_sessions"] == 1
            assert res1["applied"]["media_items"] == 1

            # 4. Duplicate watch_session is IGNORED (append-only); older media_item is IGNORED
            stale_push = {
                "media_items": [
                    {
                        **push_body["media_items"][0],
                        "title": "旧标题不应覆盖",
                        "updated_at": "2026-12-18T08:00:00Z",
                    }
                ],
                "watch_sessions": [
                    {
                        **push_body["watch_sessions"][0],
                        "wall_duration_sec": 99999,
                    }
                ],
            }
            code, res2 = _http_json(
                base_url, "/api/sync/push", method="POST", token=token, body=stale_push
            )
            assert code == 200
            assert res2["version"] == 1  # No changes applied, version unchanged
            assert res2["applied"]["media_items"] == 0
            assert res2["applied"]["watch_sessions"] == 0

            # 5. Newer media_item updates & increments version to 2
            newer_push = {
                "media_items": [
                    {
                        **push_body["media_items"][0],
                        "current_episode": 9,
                        "updated_at": "2026-12-18T12:00:00Z",
                    }
                ]
            }
            code, res3 = _http_json(
                base_url, "/api/sync/push", method="POST", token=token, body=newer_push
            )
            assert code == 200
            assert res3["version"] == 2
            assert res3["applied"]["media_items"] == 1

            # 6. Pull since_version=0 returns full state; since_version=1 returns only v2 media delta
            code, full_pull = _http_json(
                base_url, "/api/sync/pull?since_version=0", token=token
            )
            assert code == 200
            assert full_pull["version"] == 2
            assert len(full_pull["media_items"]) == 1
            assert full_pull["media_items"][0]["current_episode"] == 9
            assert full_pull["watch_sessions"][0]["wall_duration_sec"] == 1440

            code, delta_pull = _http_json(
                base_url, "/api/sync/pull?since_version=1", token=token
            )
            assert code == 200
            assert len(delta_pull["media_items"]) == 1
            assert len(delta_pull["watch_sessions"]) == 0
            assert len(delta_pull["reviews"]) == 0
        finally:
            server.should_exit = True
            thread.join(timeout=3)
