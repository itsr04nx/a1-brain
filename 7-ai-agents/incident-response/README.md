# Incident Response — Index

> **Owner:** IT Operations · **Last reviewed:** 2026-12-14

The responder is the **IT Admin Agent**. This folder replaces the single long
`alerting-and-incident-response.md` file with focused modules.

| Topic | File |
|---|---|
| Alert pipeline, endpoints, severity | [pipeline.md](pipeline.md) |
| What an agent may do alone | [authority-matrix.md](authority-matrix.md) |
| Human emails, threading, cooldowns | [human-notification.md](human-notification.md) |
| Writing the `INC-…` record | [incident-record.md](incident-record.md) |
| Lessons the homelab paid for | [lessons-learned.md](lessons-learned.md) |

## The first five minutes

1. Read the alert payload; identify source and target.
2. Verify with **two** independent signals — never trust the alert alone.
3. Search for an existing open issue for the same target before creating one.
4. Rename the task `INCIDENT (SEV-x): <short title>`, set priority.
5. Send one `firm-incident-mail eta` with an ETA inside 5 minutes.
6. Investigate with the failure-signature table, fix the **smallest** thing, verify,
   record, then send one `resolved` mail.
