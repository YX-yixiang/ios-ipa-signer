from __future__ import annotations

import os
import secrets
import sqlite3
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

from fastapi import Depends, FastAPI, Header, HTTPException
from pydantic import BaseModel, Field, HttpUrl

from .udid import init_udid_table, router as udid_router

APP_VERSION = os.getenv("APP_VERSION", "1.0.0")
DATABASE_PATH = Path(os.getenv("DATABASE_PATH", "/data/app.db"))
ADMIN_TOKEN = os.getenv("ADMIN_TOKEN", "")
app = FastAPI(title="IPA Signer Backend", version=APP_VERSION)

def db() -> sqlite3.Connection:
    DATABASE_PATH.parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(DATABASE_PATH)
    conn.row_factory = sqlite3.Row
    return conn

@app.on_event("startup")
def startup() -> None:
    with db() as conn:
        conn.execute("""CREATE TABLE IF NOT EXISTS app_release (
            id INTEGER PRIMARY KEY CHECK (id=1), version TEXT NOT NULL, build TEXT NOT NULL,
            notes TEXT NOT NULL, download_url TEXT NOT NULL, minimum_version TEXT NOT NULL,
            published_at TEXT NOT NULL)""")
        conn.execute("""CREATE TABLE IF NOT EXISTS announcements (
            id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, body TEXT NOT NULL,
            published INTEGER NOT NULL DEFAULT 1, created_at TEXT NOT NULL)""")

def require_admin(authorization: str | None = Header(default=None)) -> None:
    if not ADMIN_TOKEN:
        raise HTTPException(status_code=503, detail="后台管理员密钥尚未配置")
    supplied = authorization.removeprefix("Bearer ").strip() if authorization else ""
    if not secrets.compare_digest(supplied, ADMIN_TOKEN):
        raise HTTPException(status_code=401, detail="未授权")

class ReleaseInput(BaseModel):
    version: str = Field(min_length=1, max_length=40)
    build: str = Field(min_length=1, max_length=40)
    notes: str = Field(default="", max_length=4000)
    download_url: HttpUrl
    minimum_version: str = Field(default="1.0.0", max_length=40)

class AnnouncementInput(BaseModel):
    title: str = Field(min_length=1, max_length=120)
    body: str = Field(min_length=1, max_length=8000)
    published: bool = True

@app.get("/health")
def health() -> dict[str, str]:
    return {"status": "ok", "service": "ipa-signer-backend"}

@app.get("/api/v1/app/version")
def get_release() -> dict[str, Any]:
    with db() as conn:
        row = conn.execute("SELECT * FROM app_release WHERE id=1").fetchone()
    if row is None:
        return {"published": False, "version": APP_VERSION}
    return {"published": True, **dict(row)}

@app.get("/api/v1/app/announcements")
def get_announcements() -> dict[str, Any]:
    with db() as conn:
        rows = conn.execute("SELECT id,title,body,created_at FROM announcements WHERE published=1 ORDER BY id DESC LIMIT 20").fetchall()
    return {"items": [dict(row) for row in rows]}

@app.put("/api/v1/admin/release", dependencies=[Depends(require_admin)])
def publish_release(payload: ReleaseInput) -> dict[str, str]:
    now = datetime.now(timezone.utc).isoformat()
    with db() as conn:
        conn.execute("""INSERT INTO app_release(id,version,build,notes,download_url,minimum_version,published_at)
            VALUES(1,?,?,?,?,?,?) ON CONFLICT(id) DO UPDATE SET version=excluded.version,
            build=excluded.build, notes=excluded.notes, download_url=excluded.download_url,
            minimum_version=excluded.minimum_version, published_at=excluded.published_at""",
            (payload.version, payload.build, payload.notes, str(payload.download_url), payload.minimum_version, now))
    return {"status": "published", "version": payload.version}

@app.post("/api/v1/admin/announcements", dependencies=[Depends(require_admin)])
def create_announcement(payload: AnnouncementInput) -> dict[str, Any]:
    now = datetime.now(timezone.utc).isoformat()
    with db() as conn:
        cursor = conn.execute("INSERT INTO announcements(title,body,published,created_at) VALUES(?,?,?,?)",
                              (payload.title, payload.body, int(payload.published), now))
        item_id = cursor.lastrowid
    return {"status": "created", "id": item_id, "created_at": now}

@app.get("/api/v1/admin/announcements", dependencies=[Depends(require_admin)])
def admin_announcements() -> dict[str, Any]:
    with db() as conn:
        rows = conn.execute("SELECT * FROM announcements ORDER BY id DESC LIMIT 100").fetchall()
    return {"items": [dict(row) for row in rows]}

@app.delete("/api/v1/admin/announcements/{item_id}", dependencies=[Depends(require_admin)])
def delete_announcement(item_id: int) -> dict[str, str]:
    with db() as conn:
        cursor = conn.execute("DELETE FROM announcements WHERE id=?", (item_id,))
    if cursor.rowcount == 0:
        raise HTTPException(status_code=404, detail="公告不存在")
    return {"status": "deleted"}



app.include_router(udid_router)
