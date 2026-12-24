#!/usr/bin/env python3
"""Add homelab health monitors + SMTP notification to Uptime Kuma.

Idempotent: existing monitors with the same name are updated, not duplicated.
Run with Uptime Kuma stopped so the SQLite DB is not rewritten on shutdown.
"""
import json
import os
import sqlite3

DB = "/home/ubuntu/Workspace/uptime-kuma/data/kuma.db"
STATUS_PAGE_ID = 1

NOTIFICATION = {
    "type": "smtp",
    "name": "Homelab Email Alerts",
    "isDefault": True,
    "smtpHost": "mailserver",
    "smtpPort": 587,
    "smtpSecure": False,
    "smtpIgnoreTLSError": True,
    "smtpUsername": "admin@rohan.run.place",
    # Never commit the mailbox password. Export it before running:
    #   KUMA_SMTP_PASSWORD=... sudo -E python3 kuma-add-health-monitors.py
    "smtpPassword": os.environ.get("KUMA_SMTP_PASSWORD", "__REDACTED__"),
    "smtpFrom": "Uptime Kuma <uptime@rohan.run.place>",
    "smtpTo": "admin@rohan.run.place",
    "customSubject": "[{{STATUS}}] {{NAME}} - rohan.run.place",
}

MONITORS = [
    {
        "name": "Paperclip CEO Agent",
        "url": "http://172.30.0.1:17173/health/paperclip-ceo",
        "group_id": 3,  # Development & Workspaces
        "weight": 90,
        "description": "Paperclip CEO agent must be reachable, not in error, and have no errorReason.",
    },
    {
        "name": "SSSD / LLDAP Authentication",
        "url": "http://172.30.0.1:17173/health/sssd-ldap",
        "group_id": 1,  # Core APIs & Identity
        "weight": 90,
        "description": "SSSD must be online with a working LLDAP bind (catches stale bind credentials).",
    },
    {
        "name": "Linux <-> LLDAP Password Sync",
        "url": "http://172.30.0.1:17173/health/password-sync",
        "group_id": 1,  # Core APIs & Identity
        "weight": 91,
        "description": "passwd must stay disabled and no LLDAP user may have a local /etc/shadow password.",
    },
    {
        "name": "OpenCode Mobile (A1)",
        "url": "https://opencode-mobile.rohan.run.place/",
        "hostname": "opencode-mobile.rohan.run.place",
        "group_id": 3,  # Development & Workspaces
        "weight": 96,
        "description": "OpenCode mobile app endpoint on A1 (HTTPS nginx vhost -> host opencode.service :4096, OpenCode Basic auth).",
    },
]


def upsert_notification(cur):
    row = cur.execute("select id, config from notification where name=?", (NOTIFICATION["name"],)).fetchone()
    payload = json.dumps(NOTIFICATION)
    if row:
        cur.execute("update notification set active=1, is_default=1, config=? where id=?", (payload, row[0]))
        return row[0]
    cur.execute(
        "insert into notification (name, active, user_id, is_default, config) values (?,1,1,1,?)",
        (NOTIFICATION["name"], payload),
    )
    return cur.lastrowid


def upsert_monitor(cur, mon):
    hostname = mon.get("hostname", "172.30.0.1")
    row = cur.execute("select id from monitor where name=?", (mon["name"],)).fetchone()
    if row:
        cur.execute(
            "update monitor set active=1, url=?, hostname=?, interval=60, maxretries=2, retry_interval=30, "
            "type='http', method='GET', accepted_statuscodes_json='[\"200-299\"]', description=? where id=?",
            (mon["url"], hostname, mon["description"], row[0]),
        )
        return row[0]
    cur.execute(
        """insert into monitor
           (name, active, user_id, interval, url, type, weight, hostname, maxretries,
            ignore_tls, upside_down, maxredirects, accepted_statuscodes_json, retry_interval,
            method, expiry_notification, resend_interval, invert_keyword, timeout,
            gamedig_given_port_only, kafka_producer_ssl, kafka_producer_allow_auto_topic_creation,
            description)
           values (?,1,1,60,?,?,?,?,2,0,0,10,'[\"200-299\"]',30,'GET',1,0,0,0,1,0,0,?)""",
        (mon["name"], mon["url"], "http", mon["weight"], hostname, mon["description"]),
    )
    return cur.lastrowid


def main():
    if NOTIFICATION["smtpPassword"] in ("", "__REDACTED__"):
        raise SystemExit("KUMA_SMTP_PASSWORD is not set; refusing to write a placeholder secret")
    con = sqlite3.connect(DB)
    cur = con.cursor()
    notif_id = upsert_notification(cur)
    for mon in MONITORS:
        mid = upsert_monitor(cur, mon)
        cur.execute(
            "insert into monitor_group (monitor_id, group_id, weight, send_url) "
            "select ?,?,?,0 where not exists "
            "(select 1 from monitor_group where monitor_id=? and group_id=?)",
            (mid, mon["group_id"], mon["weight"], mid, mon["group_id"]),
        )
        cur.execute(
            "insert into monitor_notification (monitor_id, notification_id) "
            "select ?,? where not exists "
            "(select 1 from monitor_notification where monitor_id=? and notification_id=?)",
            (mid, notif_id, mid, notif_id),
        )
        print(f"{mon['name']}: monitor_id={mid} group={mon['group_id']}")
    con.commit()
    con.close()
    print(f"notification_id={notif_id}")


if __name__ == "__main__":
    main()
