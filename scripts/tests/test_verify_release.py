#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026-2027 erik.xyz
# SPDX-License-Identifier: MIT

import hashlib
import importlib.util
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "verify-release.py"
spec = importlib.util.spec_from_file_location("verify_release", SCRIPT)
vr = importlib.util.module_from_spec(spec)
assert spec.loader is not None
spec.loader.exec_module(vr)


class Resp:
    def __init__(self, status=200, headers=None, body=b""):
        self.status = status
        self.headers = headers or {}
        self.body = body
        self.pos = 0

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        return False

    def read(self, n=-1):
        if n < 0:
            n = len(self.body) - self.pos
        chunk = self.body[self.pos : self.pos + n]
        self.pos += len(chunk)
        return chunk


def entry(body: bytes) -> dict:
    return {
        "url": "https://opi.erik.xyz/download/app.bin",
        "size": len(body),
        "sha256": hashlib.sha256(body).hexdigest(),
    }


class VerifyReleaseTest(unittest.TestCase):
    def check(self, body, head_headers, want_hash=False, range_headers=None, manifest_body=None):
        errors: list[str] = []

        def fake_fetch(url, method="GET", headers=None, stream=None):
            headers = headers or {}
            if method == "HEAD":
                return Resp(200, head_headers)
            if "Range" in headers:
                return Resp(206, range_headers or {})
            return Resp(200, {}, body)

        old = vr.fetch
        vr.fetch = fake_fetch
        try:
            target = entry(manifest_body if manifest_body is not None else body)
            vr.check_entry("packages.x.normal", target, "https://opi.erik.xyz", want_hash, errors)
        finally:
            vr.fetch = old
        return errors

    def test_hash_download_checks_size_and_digest(self):
        self.assertEqual(self.check(b"abc", {"Content-Length": "3"}, want_hash=True), [])
        self.assertTrue(
            self.check(b"abd", {"Content-Length": "3"}, want_hash=True, manifest_body=b"abc")
        )

    def test_missing_content_length_probes_range(self):
        self.assertEqual(
            self.check(b"abc", {}, range_headers={"Content-Range": "bytes 0-0/3"}),
            [],
        )
        errors = self.check(b"abc", {})
        self.assertTrue(any("无法获取文件大小" in e for e in errors), errors)

    def test_wrong_content_length_is_rejected(self):
        errors = self.check(b"abc", {"Content-Length": "4"})
        self.assertTrue(any("Content-Length" in e for e in errors), errors)


if __name__ == "__main__":
    unittest.main()
