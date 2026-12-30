#!/usr/bin/env python3
"""Mock tests for firm_alert_egress. No real key, no real email.

Run: python3 -m unittest test_firm_alert_egress -v
"""
import io
import json
import os
import tempfile
import unittest
import urllib.error

import firm_alert_egress as egress


class FakeResponse(io.BytesIO):
    def __enter__(self):
        return self

    def __exit__(self, *exc):
        return False


class EgressTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.state = os.path.join(self.tmp.name, "state.json")
        self.env = {
            "RESEND_API_KEY": "re_test_mock_key",
            "ALERT_FROM": "Firm Alerts <alerts@example.invalid>",
            "ALERT_TO": "owner@example.invalid, second@example.invalid",
            "ALERT_EGRESS_STATE": self.state,
            "ALERT_EGRESS_ENV_FILE": os.path.join(self.tmp.name, "absent.env"),
        }
        self.calls = []
        self.fallbacks = []

    def tearDown(self):
        self.tmp.cleanup()

    def opener_ok(self, req, timeout=15):
        self.calls.append(req)
        return FakeResponse(json.dumps({"id": "mock-id-1"}).encode())

    def fallback(self, subject, body):
        self.fallbacks.append((subject, body))

    def test_resend_send_shape(self):
        r = egress.send_alert_email("[ALERT] SEV-1 x DOWN", "body",
                                    dedupe_key="kuma:x", env=self.env,
                                    opener=self.opener_ok, now=1_800_000_000)
        self.assertEqual(r["status"], "resend-sent")
        self.assertEqual(r["id"], "mock-id-1")
        req = self.calls[0]
        self.assertEqual(req.full_url, "https://api.resend.com/emails")
        self.assertEqual(req.get_header("Authorization"), "Bearer re_test_mock_key")
        payload = json.loads(req.data.decode())
        self.assertEqual(payload["to"], ["owner@example.invalid", "second@example.invalid"])
        self.assertEqual(payload["from"], "Firm Alerts <alerts@example.invalid>")
        self.assertEqual(self.fallbacks, [])

    def test_no_key_falls_back(self):
        env = {k: v for k, v in self.env.items() if k != "RESEND_API_KEY"}
        r = egress.send_alert_email("s", "b", env=env, fallback_fn=self.fallback)
        self.assertEqual(r["status"], "fallback-no-resend-config")
        self.assertEqual(self.fallbacks, [("s", "b")])

    def test_no_key_no_fallback_skips(self):
        env = {k: v for k, v in self.env.items() if k != "RESEND_API_KEY"}
        r = egress.send_alert_email("s", "b", env=env)
        self.assertEqual(r["status"], "skipped-no-resend-config")

    def test_cooldown_suppresses_repeat_key(self):
        t0 = 1_800_000_000
        r1 = egress.send_alert_email("s", "b", dedupe_key="k1", env=self.env,
                                     opener=self.opener_ok, now=t0)
        r2 = egress.send_alert_email("s", "b", dedupe_key="k1", env=self.env,
                                     opener=self.opener_ok, now=t0 + 60)
        r3 = egress.send_alert_email("s", "b", dedupe_key="k2", env=self.env,
                                     opener=self.opener_ok, now=t0 + 60)
        self.assertEqual(r1["status"], "resend-sent")
        self.assertEqual(r2["status"], "suppressed-cooldown")
        self.assertEqual(r3["status"], "resend-sent")
        self.assertEqual(len(self.calls), 2)

    def test_daily_cap(self):
        env = dict(self.env, RESEND_DAILY_LIMIT="2", ALERT_COOLDOWN_SEC="0")
        t0 = 1_800_000_000
        statuses = [
            egress.send_alert_email("s", "b", dedupe_key=f"k{i}", env=env,
                                    opener=self.opener_ok, now=t0 + i * 100000)["status"]
            for i in range(3)
        ]
        # third call is next UTC day window offset; cap applies per UTC day,
        # so assert at most the first two same-day sends went out
        self.assertEqual(statuses[:2], ["resend-sent", "resend-sent"])
        state = json.load(open(self.state))
        self.assertLessEqual(state["sent_today"], 2)

    def test_daily_cap_same_day(self):
        env = dict(self.env, RESEND_DAILY_LIMIT="2", ALERT_COOLDOWN_SEC="0")
        t0 = 1_800_000_000  # fixed instant; +60s stays same UTC day here
        statuses = [
            egress.send_alert_email("s", "b", dedupe_key=f"k{i}", env=env,
                                    opener=self.opener_ok, now=t0 + i * 60)["status"]
            for i in range(3)
        ]
        self.assertEqual(statuses, ["resend-sent", "resend-sent", "suppressed-daily-cap"])

    def test_burst_token_bucket(self):
        env = dict(self.env, RESEND_DAILY_LIMIT="90", ALERT_COOLDOWN_SEC="0")
        t0 = 1_800_000_000
        statuses = [
            egress.send_alert_email("s", "b", dedupe_key=f"k{i}", env=env,
                                    opener=self.opener_ok, now=t0)["status"]
            for i in range(12)
        ]
        self.assertEqual(statuses.count("resend-sent"), 10)  # bucket capacity
        self.assertEqual(statuses.count("suppressed-rate-limit"), 2)

    def test_resend_error_falls_back(self):
        def opener_boom(req, timeout=15):
            raise urllib.error.URLError("mock down")
        r = egress.send_alert_email("s", "b", dedupe_key="k1", env=self.env,
                                    opener=opener_boom, fallback_fn=self.fallback,
                                    now=1_800_000_000)
        self.assertEqual(r["status"], "fallback-after-resend-error")
        self.assertEqual(self.fallbacks, [("s", "b")])


if __name__ == "__main__":
    unittest.main()
