# OCI Always Free Envelope & Operations

> **Owner:** IT Operations · **Last reviewed:** 2026-12-19 · **Status:** Active

All infrastructure runs in the tenancy home region (`ap-mumbai-1`, `BOM`) within
Oracle Cloud Infrastructure Always Free limits. Monthly budget guard
`Always-Free-Guard` (`1.0` monthly cap, `ACTIVE`) tracks spend (`0.0` actual and
forecast as of 2026-12-19).

## Always Free quota & current usage

| Resource | Tenancy Limit | Currently Used | Status |
|---|---|---|---|
| Ampere A1 (`VM.Standard.A1.Flex`) OCPUs | 2 OCPUs | 2 OCPUs (`a1-agent`) | 100% (at limit) |
| Ampere A1 (`VM.Standard.A1.Flex`) RAM | 12 GB | 12 GB (`a1-agent`) | 100% (at limit) |
| AMD Micro (`VM.Standard.E2.1.Micro`) | 2 instances | 2 instances (`micro-1`, `micro-2`) | 100% (at limit) |
| Boot + Block Storage combined | 200 GB | 200 GB (`a1-agent` 100 GB, `micro-1` 50 GB, `micro-2` 50 GB; 10 VPUs/GB) | 100% (at limit) |
| Block / Boot Volume Backups | 5 free | 0 | Within limit |
| Load Balancers / NLBs | 1 LB (10 Mbps) + 1 NLB | 0 | Within limit |
| Autonomous Databases | 2 free | 0 | Within limit |
| Reserved Public IPv4 | Limited free pool | 0 (3 ephemeral IPs attached to running VMs) | Within limit |
| Object Storage | Standard tier | 3 buckets (`a1-brain-secrets`, `backups`, `static-assets`; 1 object, 184 bytes total; all `NoPublicAccess`, 0 PARs) | Within limit |
| Outbound Data Transfer (30d) | 10 TB/month | ~18.4 GB | Within limit |
| Regions subscribed | Home region only | 1 (`ap-mumbai-1`) | Clean |

Do **not** launch new compute instances, attach extra block volumes, resize boot
volumes, or subscribe additional regions — compute and block storage quotas are
already at 100% of the Always Free ceiling.

## Security & hygiene baseline

- **IAM**: Single root tenancy (0 child compartments), 1 active admin user with
  MFA enabled, 0 dynamic groups, 0 auth tokens, 0 SMTP credentials, 0 customer
  secret keys.
- **API keys**: Keep only actively used API keys on the admin user. Periodically
  review `oci iam user api-key list` and revoke unused keys.
- **Storage**: All 3 Object Storage buckets enforce `NoPublicAccess` with zero
  Pre-Authenticated Requests (PARs). `a1-brain-secrets` has versioning enabled.
- **Networking**: Single VCN (`10.0.0.0/16`), single public subnet
  (`10.0.0.0/24`), single Internet Gateway, zero NAT/Service/DRG/VPN gateways.
  Attached security list `sl-web-ssh` exposes `80/tcp`, `443/tcp`, `41641/udp`
  (Tailscale direct), and ICMP Path MTU publicly, and restricts `22/9090/993/465/587`
  to `100.64.0.0/10`.
- **Paid/surprise services**: Verified zero OKE clusters, MySQL DB systems,
  NFS file systems, Functions apps, KMS vaults, Bastions, DNS zones, or email
  senders.

## Operational rules for agents

1. **Read-only by default.** Prefer `list`/`get` calls for audits and diagnostics.
2. **Never expose secrets.** Do not print `~/.oci/config` keys, `.pem` contents,
   `adb-password-1.txt`, or OCIDs into public docs, logs, or chat transcripts.
3. **Never exceed Always Free limits.** Check `Always-Free-Guard` and
   `oci limits value list` before any provisioning action.
4. **Keep scripts clean.** Note that `~/oci/a1-retry.sh` expects
   `/tmp/subnet_id` (not present by default) and `a1-agent` is already running;
   do not run it unless intentionally reprovisioning.
5. **Re-audit monthly or after any IAM/network change** using `oci iam`,
   `oci compute`, `oci bv`, `oci network`, `oci os`, `oci budgets`, and
   `oci audit event list`.
