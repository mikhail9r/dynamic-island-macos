#!/usr/bin/env python3
import argparse
import base64
import binascii
import json
import secrets
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlsplit

TTL = 600
MAX_BODY = 32 * 1024 * 1024
sessions = {}
lock = threading.Lock()


def clean_expired():
    now = time.monotonic()
    for code in list(sessions):
        if sessions[code]["expires"] < now:
            del sessions[code]


def valid_public_key(value):
    if not isinstance(value, str) or len(value) != 44:
        return False
    try:
        return len(base64.b64decode(value, validate=True)) == 32
    except (binascii.Error, ValueError):
        return False


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, fmt, *args):
        pass

    def reply(self, status, value):
        body = json.dumps(value, separators=(",", ":")).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def read_json(self):
        try:
            length = int(self.headers.get("Content-Length", "0"))
            if length < 1 or length > MAX_BODY:
                raise ValueError("Invalid request size")
            return json.loads(self.rfile.read(length))
        except (ValueError, json.JSONDecodeError):
            return None

    def do_POST(self):
        parts = urlsplit(self.path).path.strip("/").split("/")
        payload = self.read_json()
        if not isinstance(payload, dict):
            return self.reply(400, {"error": "Invalid JSON or request size"})
        with lock:
            clean_expired()
            if parts == ["sessions"]:
                public_key = payload.get("recipientPublicKey")
                if not valid_public_key(public_key):
                    return self.reply(400, {"error": "Invalid public key"})
                code = "".join(str(secrets.randbelow(10)) for _ in range(6))
                while code in sessions:
                    code = "".join(str(secrets.randbelow(10)) for _ in range(6))
                token = secrets.token_urlsafe(32)
                sessions[code] = {
                    "recipientPublicKey": public_key,
                    "token": token,
                    "transfer": None,
                    "expires": time.monotonic() + TTL,
                }
                return self.reply(201, {"code": code, "recipientToken": token, "expiresIn": TTL})
            if len(parts) == 3 and parts[0] == "sessions" and parts[2] == "transfer":
                session = sessions.get(parts[1])
                if session is None:
                    return self.reply(404, {"error": "Code expired or not found"})
                if session["transfer"] is not None:
                    return self.reply(409, {"error": "Transfer already pending"})
                if not valid_public_key(payload.get("senderPublicKey")):
                    return self.reply(400, {"error": "Invalid public key"})
                if not isinstance(payload.get("sealedPayload"), str):
                    return self.reply(400, {"error": "Missing encrypted payload"})
                session["transfer"] = {
                    "senderPublicKey": payload["senderPublicKey"],
                    "sealedPayload": payload["sealedPayload"],
                }
                return self.reply(202, {"status": "queued"})
        self.reply(404, {"error": "Not found"})

    def do_GET(self):
        parts = urlsplit(self.path).path.strip("/").split("/")
        with lock:
            clean_expired()
            if len(parts) >= 2 and parts[0] == "sessions":
                session = sessions.get(parts[1])
                if session is None:
                    return self.reply(404, {"error": "Code expired or not found"})
                if len(parts) == 2:
                    return self.reply(200, {"recipientPublicKey": session["recipientPublicKey"]})
                if len(parts) == 3 and parts[2] == "transfer":
                    token = self.headers.get("X-Recipient-Token", "")
                    if not secrets.compare_digest(token, session["token"]):
                        return self.reply(403, {"error": "Invalid recipient token"})
                    if session["transfer"] is None:
                        return self.reply(200, {"status": "waiting"})
                    transfer = session["transfer"]
                    del sessions[parts[1]]
                    return self.reply(200, transfer)
        self.reply(404, {"error": "Not found"})


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8765)
    args = parser.parse_args()
    print(f"Island relay listening on http://{args.host}:{args.port}", flush=True)
    ThreadingHTTPServer((args.host, args.port), Handler).serve_forever()
