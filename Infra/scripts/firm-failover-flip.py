#!/usr/bin/env python3
"""Manual DNS failover flip for the Firm (Phase 2 maintenance page).

Dry-run by default: prints the planned DNSExit API calls and changes
nothing. Pass --execute to apply.

Normal state:  auth/paperclip/myapps/firm  A 130.210.25.74 (TTL 300;
               auth is dnsexit-maintained at TTL 60)
Maintenance:   auth/paperclip/myapps       CNAME firm-maintenance.pages.dev
               (firm stays on A; mail/apex are never flipped)

Usage (on a1, as muse; sudo reads the API key):
  sudo python3 firm-failover-flip.py status
  sudo python3 firm-failover-flip.py lower-ttl [--execute]
  sudo python3 firm-failover-flip.py flip-maintenance [--execute]
  sudo python3 firm-failover-flip.py flip-back [--execute]

Rollback is flip-back: delete the CNAMEs, restore A 130.210.25.74 TTL 300.
DNSExit API TTL is in minutes: ttl 5 = 300 seconds.
Key: /etc/dnsexit/api.key (root-only, never printed or passed in argv).
"""
import argparse
import json
import subprocess
import sys
import urllib.request

DOMAIN = "rohan.run.place"
API_URL = "https://api.dnsexit.com/dns/"
KEY_FILE = "/etc/dnsexit/api.key"
ORIGIN_IP = "130.210.25.74"
MAINTENANCE_CNAME = "firm-maintenance.pages.dev"
TTL_MINUTES = 5  # 300 seconds
TTL_HOSTS = ["paperclip", "myapps", "firm"]       # pre-lower 28800 -> 300
FLIP_HOSTS = ["auth", "paperclip", "myapps"]      # maintenance flip set


def api(payload):
    with open(KEY_FILE) as fh:
        key = fh.read().strip()
    req = urllib.request.Request(
        API_URL,
        data=json.dumps(payload).encode(),
        headers={"apikey": key, "domain": DOMAIN,
                 "Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=30) as resp:
        return json.loads(resp.read().decode())


def add_record(rtype, name, content, execute):
    payload = {"domain": DOMAIN, "add": {
        "type": rtype, "name": name, "ttl": TTL_MINUTES,
        "content": content, "overwrite": True}}
    print(f"ADD {name}.{DOMAIN} {rtype} {content} ttl={TTL_MINUTES}m")
    if execute:
        print(" ->", api(payload))


def delete_record(rtype, name, content, execute):
    payload = {"domain": DOMAIN, "delete": {
        "type": rtype, "name": name, "content": content}}
    print(f"DELETE {name}.{DOMAIN} {rtype} {content}")
    if execute:
        print(" ->", api(payload))


def dig(host, rtype="A", server="ns10.dnsexit.com"):
    out = subprocess.run(
        ["dig", "+noall", "+answer", f"@{server}", f"{host}.{DOMAIN}", rtype],
        capture_output=True, text=True, timeout=30)
    return out.stdout.strip() or "(no answer)"


def cmd_status(_args):
    for host in ["auth", "paperclip", "myapps", "firm"]:
        print(dig(host))
        print(dig(host, "CNAME"))


def cmd_lower_ttl(args):
    for host in TTL_HOSTS:
        add_record("A", host, ORIGIN_IP, args.execute)


def cmd_flip_maintenance(args):
    for host in FLIP_HOSTS:
        delete_record("A", host, ORIGIN_IP, args.execute)
        add_record("CNAME", host, MAINTENANCE_CNAME, args.execute)


def cmd_flip_back(args):
    for host in FLIP_HOSTS:
        delete_record("CNAME", host, MAINTENANCE_CNAME, args.execute)
        add_record("A", host, ORIGIN_IP, args.execute)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=[
        "status", "lower-ttl", "flip-maintenance", "flip-back"])
    parser.add_argument("--execute", action="store_true",
                        help="apply changes (default: dry-run, print only)")
    args = parser.parse_args()
    if args.command != "status" and not args.execute:
        print("DRY-RUN (pass --execute to apply):")
    {"status": cmd_status, "lower-ttl": cmd_lower_ttl,
     "flip-maintenance": cmd_flip_maintenance,
     "flip-back": cmd_flip_back}[args.command](args)
    if args.execute and args.command != "status":
        print("Verify: for ns in ns10 ns11 ns12 ns13; do "
              "dig +noall +answer @$ns.dnsexit.com "
              "paperclip.rohan.run.place; done")
    return 0


if __name__ == "__main__":
    sys.exit(main())
