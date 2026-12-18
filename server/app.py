"""ReelLog Personal VPS Incremental Sync Server (FastAPI + SQLite).

Strictly implements SPEC.md Section 4.3:
- Header auth: `X-ReelLog-Token: <personal-secret>`
- `GET /health`
- `GET /api/sync/version`
- `GET /api/sync/pull?since_version=N`
- `POST /api/sync/push`

Conflict-free merge guarantees:
- `watch_sessions`: strictly append-only (`INSERT OR IGNORE` by `session_id`).
- `media_items`, `reviews`, `video_sources`: last-write-wins by `updated_at`.
- `timestamp_notes`: upsert by `note_id` without syncing local `snapshot_path`.
"""

from __future__ import annotations

import os
import sqlite3
from contextlib import contextmanager
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Iterator

from fastapi import Depends, FastAPI, Header, HTTPException, Query, status
from pydantic import BaseModel, Field

DEFAULT_DB_PATH = os.environ.get("REELLOG_DB_PATH", "./data/reellog_sync.db")
DEFAULT_API_TOKEN = os.environ.get("REELLOG_API_TOKEN", "")


def _utc_now_iso() -> str:
    return datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")


def _parse_iso_ts(value: str | None) -> float:
    """Parse ISO-8601 timestamp string into epoch seconds for LWW comparison."""
    if not value:
        return 0.0
    raw = value.strip()
    if raw.endswith("Z"):
        raw = raw[:-1] + "+00:00"
    try:
        dt = datetime.fromisoformat(raw)
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=timezone.utc)
        return dt.timestamp()
    except ValueError:
        return 0.0


class MediaItemPayload(BaseModel):
    id: str
    title: str
    category: str
    poster_url: str | None = None
    status: str = "wishlist"
    total_episodes: int = 0
    current_episode: int = 0
    current_ep_title: str | None = None
    last_position_sec: int = 0
    air_weekday: int | None = None
    meta_json: str = "{}"
    updated_at: str


class WatchSessionPayload(BaseModel):
    session_id: str
    media_id: str
    episode_num: int = 1
    episode_title: str | None = None
    start_time: str
    end_time: str
    wall_duration_sec: int
    media_duration_sec: int
    playback_speed: float = 1.0
    rewatch_count: int = 1
    device_type: str = "android_phone"
    is_manual: bool = False
    created_at: str


class ReviewPayload(BaseModel):
    review_id: str
    media_id: str
    rating: float
    content: str
    ticket_style: str = "light"
    watched_summary: str | None = None
    is_deleted: bool = False
    updated_at: str


class TimestampNotePayload(BaseModel):
    note_id: str
    media_id: str
    episode_num: int = 1
    media_timestamp_sec: int
    note_text: str
    created_at: str


class VideoSourcePayload(BaseModel):
    source_id: str
    name: str
    type: str = "rule_json"
    rule_payload: str = "{}"
    priority: int = 0
    enabled: bool = True
    updated_at: str


class SyncPushRequest(BaseModel):
    media_items: list[MediaItemPayload] = Field(default_factory=list)
    watch_sessions: list[WatchSessionPayload] = Field(default_factory=list)
    reviews: list[ReviewPayload] = Field(default_factory=list)
    timestamp_notes: list[TimestampNotePayload] = Field(default_factory=list)
    video_sources: list[VideoSourcePayload] = Field(default_factory=list)


class SyncStore:
    """Thread-safe SQLite repository with monotonic sync_version tracking."""

    def __init__(self, db_path: str) -> None:
        self.db_path = db_path
        self._initialized = False

    def _ensure_initialized(self) -> None:
        if self._initialized:
            return
        if self.db_path != ":memory:":
            Path(self.db_path).parent.mkdir(parents=True, exist_ok=True)
        self._initialized = True
        self._init_schema()

    @contextmanager
    def _connect(self) -> Iterator[sqlite3.Connection]:
        self._ensure_initialized()
        conn = sqlite3.connect(self.db_path, timeout=30.0)
        conn.row_factory = sqlite3.Row
        conn.execute("PRAGMA journal_mode=WAL;")
        conn.execute("PRAGMA foreign_keys=OFF;")
        try:
            yield conn
            conn.commit()
        except Exception:
            conn.rollback()
            raise
        finally:
            conn.close()

    def _init_schema(self) -> None:
        with self._connect() as conn:
            conn.executescript(
                """
                CREATE TABLE IF NOT EXISTS sync_meta (
                    id INTEGER PRIMARY KEY CHECK (id = 1),
                    version INTEGER NOT NULL DEFAULT 0,
                    updated_at TEXT NOT NULL
                );

                INSERT OR IGNORE INTO sync_meta (id, version, updated_at)
                VALUES (1, 0, '1970-01-01T00:00:00Z');

                CREATE TABLE IF NOT EXISTS media_items (
                    id TEXT PRIMARY KEY,
                    title TEXT NOT NULL,
                    category TEXT NOT NULL,
                    poster_url TEXT,
                    status TEXT NOT NULL DEFAULT 'wishlist',
                    total_episodes INTEGER NOT NULL DEFAULT 0,
                    current_episode INTEGER NOT NULL DEFAULT 0,
                    current_ep_title TEXT,
                    last_position_sec INTEGER NOT NULL DEFAULT 0,
                    air_weekday INTEGER,
                    meta_json TEXT NOT NULL DEFAULT '{}',
                    updated_at TEXT NOT NULL,
                    sync_version INTEGER NOT NULL DEFAULT 0
                );

                CREATE TABLE IF NOT EXISTS watch_sessions (
                    session_id TEXT PRIMARY KEY,
                    media_id TEXT NOT NULL,
                    episode_num INTEGER NOT NULL DEFAULT 1,
                    episode_title TEXT,
                    start_time TEXT NOT NULL,
                    end_time TEXT NOT NULL,
                    wall_duration_sec INTEGER NOT NULL,
                    media_duration_sec INTEGER NOT NULL,
                    playback_speed REAL NOT NULL DEFAULT 1.0,
                    rewatch_count INTEGER NOT NULL DEFAULT 1,
                    device_type TEXT NOT NULL DEFAULT 'android_phone',
                    is_manual INTEGER NOT NULL DEFAULT 0,
                    created_at TEXT NOT NULL,
                    sync_version INTEGER NOT NULL DEFAULT 0
                );

                CREATE TABLE IF NOT EXISTS reviews (
                    review_id TEXT PRIMARY KEY,
                    media_id TEXT NOT NULL,
                    rating REAL NOT NULL,
                    content TEXT NOT NULL,
                    ticket_style TEXT NOT NULL DEFAULT 'light',
                    watched_summary TEXT,
                    is_deleted INTEGER NOT NULL DEFAULT 0,
                    updated_at TEXT NOT NULL,
                    sync_version INTEGER NOT NULL DEFAULT 0
                );

                CREATE TABLE IF NOT EXISTS timestamp_notes (
                    note_id TEXT PRIMARY KEY,
                    media_id TEXT NOT NULL,
                    episode_num INTEGER NOT NULL DEFAULT 1,
                    media_timestamp_sec INTEGER NOT NULL,
                    note_text TEXT NOT NULL,
                    created_at TEXT NOT NULL,
                    sync_version INTEGER NOT NULL DEFAULT 0
                );

                CREATE TABLE IF NOT EXISTS video_sources (
                    source_id TEXT PRIMARY KEY,
                    name TEXT NOT NULL,
                    type TEXT NOT NULL DEFAULT 'rule_json',
                    rule_payload TEXT NOT NULL DEFAULT '{}',
                    priority INTEGER NOT NULL DEFAULT 0,
                    enabled INTEGER NOT NULL DEFAULT 1,
                    updated_at TEXT NOT NULL,
                    sync_version INTEGER NOT NULL DEFAULT 0
                );

                CREATE INDEX IF NOT EXISTS idx_media_sync_ver ON media_items(sync_version);
                CREATE INDEX IF NOT EXISTS idx_sessions_sync_ver ON watch_sessions(sync_version);
                CREATE INDEX IF NOT EXISTS idx_reviews_sync_ver ON reviews(sync_version);
                CREATE INDEX IF NOT EXISTS idx_notes_sync_ver ON timestamp_notes(sync_version);
                CREATE INDEX IF NOT EXISTS idx_sources_sync_ver ON video_sources(sync_version);
                """
            )

    def get_version(self) -> dict[str, Any]:
        with self._connect() as conn:
            row = conn.execute(
                "SELECT version, updated_at FROM sync_meta WHERE id = 1"
            ).fetchone()
            return {
                "version": int(row["version"]) if row else 0,
                "updated_at": row["updated_at"] if row else _utc_now_iso(),
            }

    def pull(self, since_version: int) -> dict[str, Any]:
        with self._connect() as conn:
            meta = conn.execute(
                "SELECT version, updated_at FROM sync_meta WHERE id = 1"
            ).fetchone()
            current_ver = int(meta["version"]) if meta else 0

            media_rows = conn.execute(
                """
                SELECT id, title, category, poster_url, status, total_episodes,
                       current_episode, current_ep_title, last_position_sec,
                       air_weekday, meta_json, updated_at
                FROM media_items
                WHERE sync_version > ?
                ORDER BY sync_version ASC
                """,
                (since_version,),
            ).fetchall()

            session_rows = conn.execute(
                """
                SELECT session_id, media_id, episode_num, episode_title,
                       start_time, end_time, wall_duration_sec, media_duration_sec,
                       playback_speed, rewatch_count, device_type, is_manual, created_at
                FROM watch_sessions
                WHERE sync_version > ?
                ORDER BY sync_version ASC
                """,
                (since_version,),
            ).fetchall()

            review_rows = conn.execute(
                """
                SELECT review_id, media_id, rating, content, ticket_style,
                       watched_summary, is_deleted, updated_at
                FROM reviews
                WHERE sync_version > ?
                ORDER BY sync_version ASC
                """,
                (since_version,),
            ).fetchall()

            note_rows = conn.execute(
                """
                SELECT note_id, media_id, episode_num, media_timestamp_sec,
                       note_text, created_at
                FROM timestamp_notes
                WHERE sync_version > ?
                ORDER BY sync_version ASC
                """,
                (since_version,),
            ).fetchall()

            source_rows = conn.execute(
                """
                SELECT source_id, name, type, rule_payload, priority, enabled, updated_at
                FROM video_sources
                WHERE sync_version > ?
                ORDER BY sync_version ASC
                """,
                (since_version,),
            ).fetchall()

            return {
                "version": current_ver,
                "updated_at": meta["updated_at"] if meta else _utc_now_iso(),
                "media_items": [dict(r) for r in media_rows],
                "watch_sessions": [
                    {**dict(r), "is_manual": bool(r["is_manual"])} for r in session_rows
                ],
                "reviews": [
                    {**dict(r), "is_deleted": bool(r["is_deleted"])}
                    for r in review_rows
                ],
                "timestamp_notes": [dict(r) for r in note_rows],
                "video_sources": [
                    {**dict(r), "enabled": bool(r["enabled"])} for r in source_rows
                ],
            }

    def push(self, payload: SyncPushRequest) -> dict[str, Any]:
        with self._connect() as conn:
            conn.execute("BEGIN IMMEDIATE;")
            meta = conn.execute(
                "SELECT version FROM sync_meta WHERE id = 1"
            ).fetchone()
            current_ver = int(meta["version"]) if meta else 0
            next_ver = current_ver + 1

            applied = {
                "media_items": 0,
                "watch_sessions": 0,
                "reviews": 0,
                "timestamp_notes": 0,
                "video_sources": 0,
            }

            # 1. media_items (last-write-wins by updated_at)
            for item in payload.media_items:
                existing = conn.execute(
                    "SELECT updated_at FROM media_items WHERE id = ?", (item.id,)
                ).fetchone()
                if existing is None or _parse_iso_ts(item.updated_at) > _parse_iso_ts(
                    existing["updated_at"]
                ):
                    conn.execute(
                        """
                        INSERT INTO media_items (
                            id, title, category, poster_url, status, total_episodes,
                            current_episode, current_ep_title, last_position_sec,
                            air_weekday, meta_json, updated_at, sync_version
                        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                        ON CONFLICT(id) DO UPDATE SET
                            title = excluded.title,
                            category = excluded.category,
                            poster_url = excluded.poster_url,
                            status = excluded.status,
                            total_episodes = excluded.total_episodes,
                            current_episode = excluded.current_episode,
                            current_ep_title = excluded.current_ep_title,
                            last_position_sec = excluded.last_position_sec,
                            air_weekday = excluded.air_weekday,
                            meta_json = excluded.meta_json,
                            updated_at = excluded.updated_at,
                            sync_version = excluded.sync_version
                        """,
                        (
                            item.id,
                            item.title,
                            item.category,
                            item.poster_url,
                            item.status,
                            item.total_episodes,
                            item.current_episode,
                            item.current_ep_title,
                            item.last_position_sec,
                            item.air_weekday,
                            item.meta_json,
                            item.updated_at,
                            next_ver,
                        ),
                    )
                    applied["media_items"] += 1

            # 2. watch_sessions (strictly append-only INSERT OR IGNORE)
            for sess in payload.watch_sessions:
                cur = conn.execute(
                    """
                    INSERT OR IGNORE INTO watch_sessions (
                        session_id, media_id, episode_num, episode_title,
                        start_time, end_time, wall_duration_sec, media_duration_sec,
                        playback_speed, rewatch_count, device_type, is_manual,
                        created_at, sync_version
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        sess.session_id,
                        sess.media_id,
                        sess.episode_num,
                        sess.episode_title,
                        sess.start_time,
                        sess.end_time,
                        sess.wall_duration_sec,
                        sess.media_duration_sec,
                        sess.playback_speed,
                        sess.rewatch_count,
                        sess.device_type,
                        1 if sess.is_manual else 0,
                        sess.created_at,
                        next_ver,
                    ),
                )
                if cur.rowcount > 0:
                    applied["watch_sessions"] += 1

            # 3. reviews (last-write-wins by updated_at, supports soft delete)
            for rev in payload.reviews:
                existing = conn.execute(
                    "SELECT updated_at FROM reviews WHERE review_id = ?",
                    (rev.review_id,),
                ).fetchone()
                if existing is None or _parse_iso_ts(rev.updated_at) > _parse_iso_ts(
                    existing["updated_at"]
                ):
                    conn.execute(
                        """
                        INSERT INTO reviews (
                            review_id, media_id, rating, content, ticket_style,
                            watched_summary, is_deleted, updated_at, sync_version
                        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                        ON CONFLICT(review_id) DO UPDATE SET
                            media_id = excluded.media_id,
                            rating = excluded.rating,
                            content = excluded.content,
                            ticket_style = excluded.ticket_style,
                            watched_summary = excluded.watched_summary,
                            is_deleted = excluded.is_deleted,
                            updated_at = excluded.updated_at,
                            sync_version = excluded.sync_version
                        """,
                        (
                            rev.review_id,
                            rev.media_id,
                            rev.rating,
                            rev.content,
                            rev.ticket_style,
                            rev.watched_summary,
                            1 if rev.is_deleted else 0,
                            rev.updated_at,
                            next_ver,
                        ),
                    )
                    applied["reviews"] += 1

            # 4. timestamp_notes (INSERT OR IGNORE; local snapshot_path never synced)
            for note in payload.timestamp_notes:
                cur = conn.execute(
                    """
                    INSERT OR IGNORE INTO timestamp_notes (
                        note_id, media_id, episode_num, media_timestamp_sec,
                        note_text, created_at, sync_version
                    ) VALUES (?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        note.note_id,
                        note.media_id,
                        note.episode_num,
                        note.media_timestamp_sec,
                        note.note_text,
                        note.created_at,
                        next_ver,
                    ),
                )
                if cur.rowcount > 0:
                    applied["timestamp_notes"] += 1

            # 5. video_sources (last-write-wins by updated_at)
            for src in payload.video_sources:
                existing = conn.execute(
                    "SELECT updated_at FROM video_sources WHERE source_id = ?",
                    (src.source_id,),
                ).fetchone()
                if existing is None or _parse_iso_ts(src.updated_at) > _parse_iso_ts(
                    existing["updated_at"]
                ):
                    conn.execute(
                        """
                        INSERT INTO video_sources (
                            source_id, name, type, rule_payload, priority,
                            enabled, updated_at, sync_version
                        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                        ON CONFLICT(source_id) DO UPDATE SET
                            name = excluded.name,
                            type = excluded.type,
                            rule_payload = excluded.rule_payload,
                            priority = excluded.priority,
                            enabled = excluded.enabled,
                            updated_at = excluded.updated_at,
                            sync_version = excluded.sync_version
                        """,
                        (
                            src.source_id,
                            src.name,
                            src.type,
                            src.rule_payload,
                            src.priority,
                            1 if src.enabled else 0,
                            src.updated_at,
                            next_ver,
                        ),
                    )
                    applied["video_sources"] += 1

            total_applied = sum(applied.values())
            now_iso = _utc_now_iso()
            final_ver = current_ver
            if total_applied > 0:
                final_ver = next_ver
                conn.execute(
                    "UPDATE sync_meta SET version = ?, updated_at = ? WHERE id = 1",
                    (final_ver, now_iso),
                )

            return {
                "version": final_ver,
                "updated_at": now_iso,
                "applied": applied,
            }


def create_app(
    *,
    db_path: str | None = None,
    api_token: str | None = None,
) -> FastAPI:
    resolved_db = db_path or DEFAULT_DB_PATH
    resolved_token = (
        api_token if api_token is not None else os.environ.get("REELLOG_API_TOKEN", "")
    )
    store = SyncStore(resolved_db)

    app = FastAPI(
        title="ReelLog Personal VPS Sync Server",
        version="1.0.0",
        description="Minimal token-authenticated SQLite incremental sync server for ReelLog.",
    )

    def verify_token(
        x_reellog_token: str | None = Header(default=None, alias="X-ReelLog-Token"),
    ) -> None:
        if not resolved_token:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="Server REELLOG_API_TOKEN is not configured.",
            )
        if not x_reellog_token or x_reellog_token != resolved_token:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid or missing X-ReelLog-Token header.",
            )

    @app.get("/health")
    def health() -> dict[str, str]:
        return {"status": "ok", "service": "reellog-sync"}

    @app.get("/api/sync/version", dependencies=[Depends(verify_token)])
    def get_sync_version() -> dict[str, Any]:
        return store.get_version()

    @app.get("/api/sync/pull", dependencies=[Depends(verify_token)])
    def pull_sync(
        since_version: int = Query(default=0, ge=0),
    ) -> dict[str, Any]:
        return store.pull(since_version)

    @app.post("/api/sync/push", dependencies=[Depends(verify_token)])
    def push_sync(payload: SyncPushRequest) -> dict[str, Any]:
        return store.push(payload)

    return app


app = create_app()
