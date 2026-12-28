from __future__ import annotations

import os
import secrets
import sqlite3
import subprocess
import tempfile
import uuid
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Any

from fastapi import Depends, FastAPI, Header, HTTPException, Request
from fastapi.responses import Response
from pydantic import BaseModel, Field

APP_VERSION = os.getenv("APP_VERSION", "1.0.0")
DATABASE_PATH = Path(os.getenv("DATABASE_PATH", "/data/app.db"))
PUBLIC_BASE_URL = os.getenv("PUBLIC_BASE_URL", "").rstrip("/")
ADMIN_TOKEN = os.getenv("ADMIN_TOKEN", "")
PROFILE_SIGN_CERT = os.getenv("PROFILE_SIGN_CERT", "/run/secrets/profile_sign_cert")
PROFILE_SIGN_KEY = os.getenv("PROFILE_SIGN_KEY", "/run/secrets/profile_sign_key")
DEVICE_CA_BUNDLE = os.getenv("DEVICE_CA_BUNDLE", "/run/secrets/device_ca_bundle")

app = FastAPI(title="IPA Signer Private Backend", version=APP_VERSION)


def db() -> sqlite3.Connection:
    DATABASE_PATH.parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(DATABASE_PATH)
    conn.row_factory = sqlite3.Row
    return conn


def init_db() -> None:
    with db() as conn:
        conn.execute("""
            CREATE TABLE IF NOT EXISTS udid_sessions (
                id TEXT PRIMARY KEY,
                challenge TEXT NOT NULL,
                created_at TEXT NOT NULL,
                expires_at TEXT NOT NULL,
                used_at TEXT,
                udid TEXT,
                product TEXT,
                os_version TEXT
            )
        """)
        conn.execute("""
            CREATE TABLE IF NOT EXISTS app_release (
                id INTEGER PRIMARY KEY CHECK (id = 1),
                version TEXT NOT NULL,
                build TEXT NOT NULL,
                notes TEXT NOT NULL,
                download_url TEXT NOT NULL,
                minimum_version TEXT NOT NULL,
                published_at TEXT NOT NULL
            )
        """)


@app.on_event("startup")
def startup() -> None:
    init_db()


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
    download_url: str = Field(min_length=8, max_length=2048)
    minimum_version: str = Field(default="1.0.0", max_length=40)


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


@app.put("/api/v1/admin/release", dependencies=[Depends(require_admin)])
def publish_release(payload: ReleaseInput) -> dict[str, str]:
    now = datetime.now(timezone.utc).isoformat()
    with db() as conn:
        conn.execute("""
            INSERT INTO app_release(id,version,build,notes,download_url,minimum_version,published_at)
            VALUES(1,?,?,?,?,?,?)
            ON CONFLICT(id) DO UPDATE SET
              version=excluded.version, build=excluded.build, notes=excluded.notes,
              download_url=excluded.download_url, minimum_version=excluded.minimum_version,
              published_at=excluded.published_at
        """, (payload.version, payload.build, payload.notes, payload.download_url,
              payload.minimum_version, now))
    return {"status": "published", "version": payload.version}


@app.post("/api/v1/udid/sessions", dependencies=[Depends(require_admin)])
def create_udid_session() -> dict[str, str]:
    if not PUBLIC_BASE_URL.startswith("https://"):
        raise HTTPException(status_code=503, detail="必须先配置 HTTPS 公网域名")
    session_id = secrets.token_urlsafe(24)
    challenge = secrets.token_urlsafe(32)
    now = datetime.now(timezone.utc)
    expires = now + timedelta(minutes=10)
    with db() as conn:
        conn.execute(
            "INSERT INTO udid_sessions(id,challenge,created_at,expires_at) VALUES(?,?,?,?)",
            (session_id, challenge, now.isoformat(), expires.isoformat()),
        )
    profile = {
        "PayloadType": "Profile Service",
        "PayloadVersion": 1,
        "PayloadIdentifier": "com.yxdz.sign.profile-service",
        "PayloadUUID": str(uuid.uuid4()).upper(),
        "PayloadDisplayName": "IPA签名工具 - 设备信息登记",
        "PayloadDescription": "安装此临时描述文件以读取本机设备标识。完成后可在设置中移除。",
        "PayloadOrganization": "IPA Signer",
        "PayloadContent": {
            "URL": f"{PUBLIC_BASE_URL}/api/v1/udid/callback/{session_id}",
            "DeviceAttributes": ["UDID", "VERSION", "PRODUCT"],
            "Challenge": challenge,
        },
    }
    import plistlib
    body = plistlib.dumps(profile, fmt=plistlib.FMT_XML, sort_keys=False)
    signed = sign_profile(body)
    return {
        "session_id": session_id,
        "expires_at": expires.isoformat(),
        "profile_url": f"{PUBLIC_BASE_URL}/api/v1/udid/profile/{session_id}.mobileconfig",
        "profile_base64": __import__("base64").b64encode(signed).decode("ascii"),
    }


def sign_profile(payload: bytes) -> bytes:
    for path in (PROFILE_SIGN_CERT, PROFILE_SIGN_KEY):
        if not Path(path).is_file():
            raise HTTPException(status_code=503, detail="Profile Service 签名证书尚未配置")
    with tempfile.TemporaryDirectory() as tmp:
        source = Path(tmp) / "profile.plist"
        target = Path(tmp) / "profile.der"
        source.write_bytes(payload)
        result = subprocess.run([
            "openssl", "cms", "-sign", "-binary", "-in", str(source),
            "-signer", PROFILE_SIGN_CERT, "-inkey", PROFILE_SIGN_KEY,
            "-outform", "DER", "-out", str(target), "-nodetach",
        ], capture_output=True, timeout=15)
        if result.returncode != 0:
            raise HTTPException(status_code=503, detail="描述文件签名失败")
        return target.read_bytes()


@app.get("/api/v1/udid/profile/{session_id}.mobileconfig")
def download_profile(session_id: str) -> Response:
    with db() as conn:
        row = conn.execute("SELECT * FROM udid_sessions WHERE id=?", (session_id,)).fetchone()
    if row is None or row["used_at"] or datetime.fromisoformat(row["expires_at"]) < datetime.now(timezone.utc):
        raise HTTPException(status_code=404, detail="登记请求不存在或已过期")
    import plistlib
    profile = {
        "PayloadType": "Profile Service",
        "PayloadVersion": 1,
        "PayloadIdentifier": "com.yxdz.sign.profile-service",
        "PayloadUUID": str(uuid.uuid4()).upper(),
        "PayloadDisplayName": "IPA签名工具 - 设备信息登记",
        "PayloadDescription": "临时设备信息登记描述文件",
        "PayloadOrganization": "IPA Signer",
        "PayloadContent": {
            "URL": f"{PUBLIC_BASE_URL}/api/v1/udid/callback/{session_id}",
            "DeviceAttributes": ["UDID", "VERSION", "PRODUCT"],
            "Challenge": row["challenge"],
        },
    }
    return Response(sign_profile(plistlib.dumps(profile, fmt=plistlib.FMT_XML)),
                    media_type="application/x-apple-aspen-config",
                    headers={"Content-Disposition": 'attachment; filename="IPA-Signer-UDID.mobileconfig"'})


@app.post("/api/v1/udid/callback/{session_id}")
async def udid_callback(session_id: str, request: Request) -> Response:
    body = await request.body()
    if len(body) > 256 * 1024:
        raise HTTPException(status_code=413, detail="请求过大")
    with db() as conn:
        row = conn.execute("SELECT * FROM udid_sessions WHERE id=?", (session_id,)).fetchone()
    if row is None or row["used_at"] or datetime.fromisoformat(row["expires_at"]) < datetime.now(timezone.utc):
        raise HTTPException(status_code=410, detail="登记请求已过期")
    if not Path(DEVICE_CA_BUNDLE).is_file():
        raise HTTPException(status_code=503, detail="Apple 设备证书信任链尚未配置")
    import plistlib
    with tempfile.TemporaryDirectory() as tmp:
        cms_file = Path(tmp) / "device.cms"
        plist_file = Path(tmp) / "device.plist"
        cms_file.write_bytes(body)
        verify = subprocess.run([
            "openssl", "cms", "-verify", "-binary", "-inform", "DER",
            "-in", str(cms_file), "-CAfile", DEVICE_CA_BUNDLE,
            "-purpose", "any", "-out", str(plist_file),
        ], capture_output=True, timeout=15)
        if verify.returncode != 0:
            raise HTTPException(status_code=400, detail="设备签名验证失败")
        try:
            attributes = plistlib.loads(plist_file.read_bytes())
        except Exception as exc:
            raise HTTPException(status_code=400, detail="设备信息格式无效") from exc
    challenge = attributes.get("CHALLENGE") or attributes.get("Challenge")
    udid = attributes.get("UDID")
    if not isinstance(udid, str) or not udid or not secrets.compare_digest(str(challenge or ""), row["challenge"]):
        raise HTTPException(status_code=400, detail="设备标识或一次性挑战校验失败")
    now = datetime.now(timezone.utc).isoformat()
    with db() as conn:
        conn.execute("""
            UPDATE udid_sessions SET used_at=?, udid=?, product=?, os_version=?
            WHERE id=? AND used_at IS NULL
        """, (now, udid, str(attributes.get("PRODUCT", "")),
              str(attributes.get("VERSION", "")), session_id))
    # Profile Service expects a signed configuration profile response.
    empty_profile = {
        "PayloadType": "Configuration",
        "PayloadVersion": 1,
        "PayloadIdentifier": "com.yxdz.sign.udid-complete",
        "PayloadUUID": str(uuid.uuid4()).upper(),
        "PayloadDisplayName": "设备信息登记完成",
        "PayloadOrganization": "IPA Signer",
        "PayloadContent": [],
    }
    return Response(sign_profile(plistlib.dumps(empty_profile, fmt=plistlib.FMT_XML)),
                    media_type="application/x-apple-aspen-config")


@app.get("/api/v1/admin/udid/sessions", dependencies=[Depends(require_admin)])
def list_udid_sessions() -> list[dict[str, Any]]:
    with db() as conn:
        rows = conn.execute("""
            SELECT id,created_at,expires_at,used_at,udid,product,os_version
            FROM udid_sessions ORDER BY created_at DESC LIMIT 100
        """).fetchall()
    return [dict(row) for row in rows]
