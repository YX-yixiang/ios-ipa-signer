from __future__ import annotations

import hashlib
import os
import plistlib
import secrets
import sqlite3
import subprocess
import tempfile
import uuid
from datetime import datetime, timedelta, timezone
from pathlib import Path

from fastapi import APIRouter, HTTPException, Request
from fastapi.responses import Response

router = APIRouter()
DB_PATH = Path(os.getenv("DATABASE_PATH", "/data/app.db"))
BASE_URL = os.getenv("PUBLIC_BASE_URL", "https://sign.yixsc.cn").rstrip("/")
ROOT_CA = Path(os.getenv("APPLE_ROOT_CA_PATH", "/certs/AppleRootCA.pem"))
SIGNING_CERT = Path(os.getenv("PROFILE_SIGNING_CERT_PATH", "/certs/ProfileService.crt"))
SIGNING_KEY = Path(os.getenv("PROFILE_SIGNING_KEY_PATH", "/certs/ProfileService.key"))
TTL = max(120, min(int(os.getenv("UDID_SESSION_TTL_SECONDS", "600")), 1800))


def connect():
    DB_PATH.parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    return conn


def init_udid_table():
    with connect() as conn:
        conn.execute("""CREATE TABLE IF NOT EXISTS udid_sessions (
            session_id TEXT PRIMARY KEY, token_hash TEXT NOT NULL, challenge TEXT NOT NULL,
            expires_at TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'pending',
            udid TEXT, device_version TEXT, product TEXT, created_at TEXT NOT NULL)""")


def session(session_id: str, token: str):
    with connect() as conn:
        row = conn.execute("SELECT * FROM udid_sessions WHERE session_id=?", (session_id,)).fetchone()
    digest = hashlib.sha256(token.encode()).hexdigest()
    if row is None or not secrets.compare_digest(row["token_hash"], digest):
        raise HTTPException(404, "请求不存在或已失效")
    if datetime.fromisoformat(row["expires_at"]) <= datetime.now(timezone.utc):
        raise HTTPException(410, "请求已过期，请重新获取")
    return row


def xml_plist(value: dict) -> bytes:
    return plistlib.dumps(value, fmt=plistlib.FMT_XML, sort_keys=False)


def verify_device_cms(body: bytes) -> bytes:
    if not ROOT_CA.is_file():
        raise HTTPException(503, "后台未配置 Apple Root CA，无法验证设备签名")
    with tempfile.TemporaryDirectory(prefix="udid-") as temp:
        source = Path(temp) / "signed.cms"
        output = Path(temp) / "signed.plist"
        signer = Path(temp) / "device-signer.pem"
        source.write_bytes(body)
        args = ["openssl", "cms", "-verify", "-binary", "-inform", "DER",
                "-in", str(source), "-CAfile", str(ROOT_CA), "-no_check_time",
                "-purpose", "any", "-signer", str(signer), "-out", str(output)]
        try:
            result = subprocess.run(args, capture_output=True, timeout=12, check=False)
        except (OSError, subprocess.TimeoutExpired) as exc:
            raise HTTPException(503, "设备签名验证服务不可用") from exc
        if result.returncode != 0 or not output.is_file() or not signer.is_file():
            raise HTTPException(400, "设备签名或 Apple 证书链验证失败")
        issuer = subprocess.run(["openssl", "x509", "-in", str(signer), "-noout", "-issuer"],
                                capture_output=True, text=True, timeout=5, check=False)
        if issuer.returncode != 0 or "Apple iPhone Device CA" not in issuer.stdout:
            raise HTTPException(403, "签名者不是 Apple iPhone Device CA 颁发的设备证书")
        return output.read_bytes()



def sign_profile(profile_data: bytes) -> bytes:
    if not SIGNING_CERT.is_file() or not SIGNING_KEY.is_file():
        raise HTTPException(503, "后台未配置 Profile Service 签名证书和私钥")
    with tempfile.TemporaryDirectory(prefix="profile-sign-") as temp:
        source = Path(temp) / "profile.plist"
        output = Path(temp) / "profile.der"
        source.write_bytes(profile_data)
        args = ["openssl", "cms", "-sign", "-binary", "-in", str(source),
                "-signer", str(SIGNING_CERT), "-inkey", str(SIGNING_KEY),
                "-outform", "DER", "-nodetach", "-out", str(output)]
        try:
            result = subprocess.run(args, capture_output=True, timeout=12, check=False)
        except (OSError, subprocess.TimeoutExpired) as exc:
            raise HTTPException(503, "Profile Service 签名服务不可用") from exc
        if result.returncode != 0 or not output.is_file():
            raise HTTPException(503, "无法生成签名描述文件")
        return output.read_bytes()


@router.post("/api/v1/device/udid/sessions")
def create_session():
    if not BASE_URL.startswith("https://"):
        raise HTTPException(503, "设备识别服务必须使用 HTTPS")
    init_udid_table()
    sid, token, challenge = str(uuid.uuid4()), secrets.token_urlsafe(32), secrets.token_urlsafe(32)
    now = datetime.now(timezone.utc)
    expiry = now + timedelta(seconds=TTL)
    with connect() as conn:
        conn.execute("DELETE FROM udid_sessions WHERE expires_at < ?", (now.isoformat(),))
        conn.execute("INSERT INTO udid_sessions(session_id,token_hash,challenge,expires_at,created_at) VALUES(?,?,?,?,?)",
                     (sid, hashlib.sha256(token.encode()).hexdigest(), challenge, expiry.isoformat(), now.isoformat()))
    return {"session_id": sid, "profile_url": f"{BASE_URL}/api/v1/device/udid/profile/{sid}?token={token}",
            "status_url": f"{BASE_URL}/api/v1/device/udid/sessions/{sid}", "access_token": token}


@router.get("/api/v1/device/udid/profile/{session_id}")
def get_profile(session_id: str, token: str):
    row = session(session_id, token)
    callback = f"{BASE_URL}/api/v1/device/udid/profile/{session_id}?token={token}"
    profile = {
        "PayloadContent": {"URL": callback, "DeviceAttributes": ["UDID", "VERSION", "PRODUCT"],
                           "Challenge": row["challenge"]},
        "PayloadOrganization": "艺祥签", "PayloadDisplayName": "艺祥签设备识别",
        "PayloadDescription": "临时获取本设备 UDID，不启用设备管理。",
        "PayloadIdentifier": "com.yxdz.sign.profile-service",
        "PayloadUUID": str(uuid.uuid4()).upper(), "PayloadVersion": 1, "PayloadType": "Profile Service",
    }
    return Response(sign_profile(xml_plist(profile)), media_type="application/x-apple-aspen-config",
                    headers={"Content-Disposition": 'attachment; filename="Yixiang-UDID.mobileconfig"',
                             "Cache-Control": "no-store"})


@router.post("/api/v1/device/udid/profile/{session_id}")
async def receive_profile(session_id: str, token: str, request: Request):
    row = session(session_id, token)
    if row["status"] == "completed":
        raise HTTPException(409, "本次设备识别请求已使用")
    body = await request.body()
    if not body or len(body) > 2 * 1024 * 1024:
        raise HTTPException(400, "设备签名数据无效")
    try:
        attrs = plistlib.loads(verify_device_cms(body))
    except HTTPException:
        raise
    except Exception as exc:
        raise HTTPException(400, "设备属性列表无法解析") from exc
    challenge = attrs.get("CHALLENGE") if isinstance(attrs, dict) else None
    if isinstance(challenge, bytes):
        challenge = challenge.decode("utf-8", "ignore")
    if not isinstance(challenge, str) or not secrets.compare_digest(challenge, row["challenge"]):
        raise HTTPException(403, "设备挑战值不匹配")
    udid = attrs.get("UDID")
    if not isinstance(udid, str) or not 20 <= len(udid) <= 128:
        raise HTTPException(400, "设备未返回有效 UDID")
    version = attrs.get("VERSION") if isinstance(attrs.get("VERSION"), str) else None
    product = attrs.get("PRODUCT") if isinstance(attrs.get("PRODUCT"), str) else None
    with connect() as conn:
        conn.execute("UPDATE udid_sessions SET status='completed',udid=?,device_version=?,product=? WHERE session_id=? AND status='pending'",
                     (udid, version, product, session_id))
    done = {"PayloadContent": [], "PayloadDisplayName": "艺祥签设备识别完成",
            "PayloadOrganization": "艺祥签", "PayloadIdentifier": f"com.yxdz.sign.udid-result.{session_id}",
            "PayloadUUID": str(uuid.uuid4()).upper(), "PayloadVersion": 1, "PayloadType": "Configuration"}
    return Response(sign_profile(xml_plist(done)), media_type="application/x-apple-aspen-config",
                    headers={"Cache-Control": "no-store"})


@router.get("/api/v1/device/udid/sessions/{session_id}")
def get_session(session_id: str, token: str):
    row = session(session_id, token)
    return {"status": row["status"], "udid": row["udid"],
            "version": row["device_version"], "product": row["product"]}
