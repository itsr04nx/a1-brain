#!/usr/bin/env python3
"""External alert egress for the Firm (Brevo), ready-to-enable.

Behaviour
---------
- If BREVO_API_KEY + ALERT_TO are configured, alert email is sent via the
  Brevo transactional API (POST https://api.brevo.com/v3/smtp/email).
  Sender defaults to "Rohan Alerts <alerts@rohan.run.place>" (verified in
  Brevo, domain authenticated 2026-12-31); ALERT_FROM overrides it.
- If they are absent, nothing changes: the caller-supplied fallback (the
  existing local SMTP/Mailpit path in homelab-alert-ingest) is used, or the
  send is skipped when no fallback is supplied (SEV-1 paging copy).
- If Brevo errors, the fallback is used so an alert is never lost solely
  because the external provider failed.
- Rate guard (Brevo free tier is 300/day; guard stays at 90/day): a persisted token bucket
  (burst capacity, slow refill), a hard daily cap (default 90/day, UTC),
  and a per-dedupe-key cooldown (default 1h). Suppressed sends are logged
  by the caller via the returned status and are NOT rerouted to the
  fallback, otherwise the guard would be meaningless.

Configuration (environment, or KEY=VALUE lines in the env file below;
real environment wins):
  BREVO_API_KEY         secret, never commit (Brevo key "firm-alerts")
  ALERT_FROM            default "Rohan Alerts <alerts@rohan.run.place>"
  ALERT_TO              comma-separated recipients (external mailbox)
  BREVO_API_URL         override for tests/mocks (default api.brevo.com)
  BREVO_DAILY_LIMIT     default 90 (under Brevo free 300/day)
  ALERT_COOLDOWN_SEC    default 3600 (per dedupe key)
  ALERT_EGRESS_ENV_FILE default /etc/homelab-alert-ingest/alert-egress.env
  ALERT_EGRESS_STATE    default /var/lib/homelab-alert-ingest/egress-state.json
"""
from __future__ import annotations

import hashlib
import json
import os
import re
import time
import urllib.error
import urllib.request
from datetime import datetime, timezone
from typing import Any, Callable, Dict, Optional

DEFAULT_ENV_FILE = "/etc/homelab-alert-ingest/alert-egress.env"
DEFAULT_STATE = "/var/lib/homelab-alert-ingest/egress-state.json"
DEFAULT_API_URL = "https://api.brevo.com/v3/smtp/email"
DEFAULT_FROM = "Rohan Alerts <alerts@rohan.run.place>"
BUCKET_CAPACITY = 10.0  # burst allowance; refill spreads the daily cap


def _env_file_values(path: str) -> Dict[str, str]:
    values: Dict[str, str] = {}
    try:
        with open(path, "r", encoding="utf-8") as fh:
            for line in fh:
                line = line.strip()
                if not line or line.startswith("#") or "=" not in line:
                    continue
                key, _, val = line.partition("=")
                values[key.strip()] = val.strip().strip('"').strip("'")
    except OSError:
        pass
    return values


def load_config(env: Optional[Dict[str, str]] = None) -> Dict[str, str]:
    env = dict(os.environ if env is None else env)
    cfg = _env_file_values(env.get("ALERT_EGRESS_ENV_FILE", DEFAULT_ENV_FILE))
    cfg.update({k: v for k, v in env.items() if v})
    return cfg


def is_configured(cfg: Dict[str, str]) -> bool:
    # ALERT_FROM has a verified default; key + recipient enable egress.
    return bool(cfg.get("BREVO_API_KEY") and cfg.get("ALERT_TO"))


def _parse_sender(raw: str) -> Dict[str, str]:
    raw = (raw or DEFAULT_FROM).strip()
    m = re.match(r"^(.*?)\s*<([^<>@\s]+@[^<>@\s]+)>$", raw)
    if m:
        return {"name": m.group(1).strip().strip('"') or "Rohan Alerts",
                "email": m.group(2).strip()}
    if "@" in raw:
        return {"name": "Rohan Alerts", "email": raw}
    return {"name": "Rohan Alerts", "email": "alerts@rohan.run.place"}


class RateGuard:
    """Persisted token bucket + daily cap + per-key cooldown."""

    def __init__(self, state_path: str, daily_limit: int, cooldown_sec: int,
                 now: Optional[float] = None):
        self.state_path = state_path
        self.daily_limit = max(1, daily_limit)
        self.cooldown_sec = max(0, cooldown_sec)
        self.now = time.time() if now is None else now
        self.state = self._load()

    def _load(self) -> Dict[str, Any]:
        try:
            with open(self.state_path, "r", encoding="utf-8") as fh:
                state = json.load(fh)
            if isinstance(state, dict):
                return state
        except (OSError, ValueError):
            pass
        return {}

    def _save(self) -> None:
        try:
            os.makedirs(os.path.dirname(self.state_path) or ".", exist_ok=True)
            tmp = self.state_path + ".tmp"
            with open(tmp, "w", encoding="utf-8") as fh:
                json.dump(self.state, fh)
            os.replace(tmp, self.state_path)
        except OSError:
            pass  # guard is best-effort; never block alerting on state I/O

    def check_and_reserve(self, key: str) -> Optional[str]:
        """Return None if sending is allowed (and reserve), else a reason."""
        today = datetime.fromtimestamp(self.now, timezone.utc).strftime("%Y-%m-%d")
        if self.state.get("day") != today:
            self.state = {"day": today, "sent_today": 0,
                          "tokens": BUCKET_CAPACITY, "tokens_at": self.now,
                          "last_by_key": {}}
        last_by_key = self.state.setdefault("last_by_key", {})
        last = float(last_by_key.get(key, 0) or 0)
        if self.cooldown_sec and last and (self.now - last) < self.cooldown_sec:
            return "cooldown"
        if int(self.state.get("sent_today", 0)) >= self.daily_limit:
            return "daily-cap"
        refill_per_sec = self.daily_limit / 86400.0
        tokens = float(self.state.get("tokens", BUCKET_CAPACITY))
        tokens = min(BUCKET_CAPACITY,
                     tokens + max(0.0, self.now - float(self.state.get("tokens_at", self.now))) * refill_per_sec)
        if tokens < 1.0:
            self.state["tokens"] = tokens
            self.state["tokens_at"] = self.now
            self._save()
            return "rate-limit"
        self.state["tokens"] = tokens - 1.0
        self.state["tokens_at"] = self.now
        self.state["sent_today"] = int(self.state.get("sent_today", 0)) + 1
        last_by_key[key] = self.now
        # Prune stale keys so the state file stays small.
        cutoff = self.now - max(self.cooldown_sec, 86400)
        self.state["last_by_key"] = {k: v for k, v in last_by_key.items() if float(v) >= cutoff}
        self._save()
        return None


def _default_opener(req: urllib.request.Request, timeout: int = 15):
    return urllib.request.urlopen(req, timeout=timeout)


def send_via_brevo(cfg: Dict[str, str], subject: str, body: str,
                   opener: Optional[Callable] = None) -> Dict[str, Any]:
    payload = {
        "sender": _parse_sender(cfg.get("ALERT_FROM", "")),
        "to": [{"email": a.strip()}
               for a in cfg["ALERT_TO"].split(",") if a.strip()],
        "subject": subject[:200],
        "textContent": body,
    }
    req = urllib.request.Request(
        cfg.get("BREVO_API_URL") or DEFAULT_API_URL,
        data=json.dumps(payload).encode("utf-8"),
        headers={
            "api-key": cfg["BREVO_API_KEY"],
            "Accept": "application/json",
            "Content-Type": "application/json",
            "User-Agent": "firm-alert-egress/1.0",
        },
        method="POST",
    )
    with (opener or _default_opener)(req, timeout=15) as resp:
        raw = resp.read()
        return json.loads(raw) if raw else {}


def send_alert_email(subject: str, body: str, dedupe_key: Optional[str] = None,
                     fallback_fn: Optional[Callable[[str, str], None]] = None,
                     env: Optional[Dict[str, str]] = None,
                     opener: Optional[Callable] = None,
                     now: Optional[float] = None) -> Dict[str, Any]:
    """Send one alert email. Returns {"status": ..., ...}; never raises."""
    cfg = load_config(env)
    if not is_configured(cfg):
        if fallback_fn is not None:
            try:
                fallback_fn(subject, body)
                return {"status": "fallback-no-brevo-config"}
            except Exception as exc:  # noqa: BLE001
                return {"status": "fallback-failed", "error": str(exc)}
        return {"status": "skipped-no-brevo-config"}

    key = dedupe_key or hashlib.sha256(subject.encode("utf-8")).hexdigest()[:16]
    guard = RateGuard(
        cfg.get("ALERT_EGRESS_STATE", DEFAULT_STATE),
        daily_limit=int(cfg.get("BREVO_DAILY_LIMIT") or 90),
        cooldown_sec=int(cfg.get("ALERT_COOLDOWN_SEC") or 3600),
        now=now,
    )
    reason = guard.check_and_reserve(key)
    if reason:
        return {"status": f"suppressed-{reason}", "key": key}

    try:
        result = send_via_brevo(cfg, subject, body, opener=opener)
        return {"status": "brevo-sent", "id": result.get("messageId"), "key": key}
    except Exception as exc:  # noqa: BLE001 - urllib errors, HTTP errors, bad JSON
        if fallback_fn is not None:
            try:
                fallback_fn(subject, body)
                return {"status": "fallback-after-brevo-error", "error": str(exc), "key": key}
            except Exception as fb_exc:  # noqa: BLE001
                return {"status": "all-egress-failed", "error": str(exc),
                        "fallback_error": str(fb_exc), "key": key}
        return {"status": "brevo-failed", "error": str(exc), "key": key}
