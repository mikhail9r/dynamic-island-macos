import importlib.util
import base64
import json
from pathlib import Path
import threading
import unittest
from urllib.error import HTTPError
from urllib.request import Request, urlopen

from http.server import ThreadingHTTPServer


RELAY_PATH = Path(__file__).resolve().parents[1] / "Scripts" / "online_relay.py"
spec = importlib.util.spec_from_file_location("online_relay", RELAY_PATH)
relay = importlib.util.module_from_spec(spec)
spec.loader.exec_module(relay)


class OnlineRelayTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server = ThreadingHTTPServer(("127.0.0.1", 0), relay.Handler)
        cls.thread = threading.Thread(target=cls.server.serve_forever, daemon=True)
        cls.thread.start()
        cls.base_url = f"http://127.0.0.1:{cls.server.server_port}"

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()
        cls.server.server_close()
        cls.thread.join(timeout=2)

    def setUp(self):
        with relay.lock:
            relay.sessions.clear()

    def request(self, method, path, body=None, token=None):
        data = json.dumps(body).encode() if body is not None else None
        headers = {"Content-Type": "application/json"} if data is not None else {}
        if token is not None:
            headers["X-Recipient-Token"] = token
        request = Request(self.base_url + path, data=data, headers=headers, method=method)
        try:
            with urlopen(request, timeout=2) as response:
                return response.status, json.load(response)
        except HTTPError as error:
            with error:
                return error.code, json.load(error)

    def test_transfer_requires_recipient_token_and_is_one_time(self):
        recipient_key = base64.b64encode(b"A" * 32).decode()
        sender_key = base64.b64encode(b"B" * 32).decode()
        status, created = self.request("POST", "/sessions", {"recipientPublicKey": recipient_key})
        self.assertEqual(status, 201)
        code = created["code"]
        token = created["recipientToken"]

        status, public = self.request("GET", f"/sessions/{code}")
        self.assertEqual((status, public["recipientPublicKey"]), (200, recipient_key))

        status, _ = self.request("POST", f"/sessions/{code}/transfer", {
            "senderPublicKey": sender_key,
            "sealedPayload": "opaque-ciphertext",
        })
        self.assertEqual(status, 202)
        self.assertEqual(self.request("GET", f"/sessions/{code}/transfer")[0], 403)

        status, transfer = self.request("GET", f"/sessions/{code}/transfer", token=token)
        self.assertEqual(status, 200)
        self.assertEqual(transfer["sealedPayload"], "opaque-ciphertext")
        self.assertEqual(self.request("GET", f"/sessions/{code}/transfer", token=token)[0], 404)

    def test_rejects_invalid_public_key(self):
        self.assertEqual(self.request("POST", "/sessions", {"recipientPublicKey": "short"})[0], 400)
        self.assertEqual(self.request("POST", "/sessions", {"recipientPublicKey": "A" * 44})[0], 400)
        recipient_key = base64.b64encode(b"A" * 32).decode()
        _, created = self.request("POST", "/sessions", {"recipientPublicKey": recipient_key})
        self.assertEqual(self.request("POST", f"/sessions/{created['code']}/transfer", {
            "senderPublicKey": "B" * 44,
            "sealedPayload": "opaque-ciphertext",
        })[0], 400)


if __name__ == "__main__":
    unittest.main()
