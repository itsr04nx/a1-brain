# OCI CLI & Tenancy Control (`a1`)

> **Owner:** IT Operations · **Last reviewed:** 2026-12-19 · **Status:** Active

The `oci` CLI is installed natively (`aarch64`) on `a1-agent` so authorized operators
and agents on `a1` can inspect, audit, and operate the Oracle Cloud Infrastructure
(OCI) Always Free tenancy directly without hopping through WSL.

> **Security notice:** This repository is **public**. Never commit credentials,
> `~/.oci/` files, OCIDs, API key fingerprints, SSH private keys, or database
> passwords. Reference local paths only.

## Local layout on `a1-agent`

| Path | Mode | Purpose |
|---|---|---|
| `/home/ubuntu/lib/oracle-cli` | `755` | Native `aarch64` Python 3.12 virtualenv (`oci-cli 3.95.1`, `oci 2.189.0`) |
| `/home/ubuntu/bin/oci` | symlink | Primary CLI entrypoint (`-> /home/ubuntu/lib/oracle-cli/bin/oci`) |
| `/home/ubuntu/.local/bin/oci` | symlink | Secondary entrypoint on default non-login `PATH` |
| `/home/ubuntu/.oci/` | `700` | Local CLI credentials & config (`600` files: `config`, API key pair, ADB password file) — **never commit** |
| `/home/ubuntu/.ssh/oci_ed25519{,.pub}` | `600`/`644` | Provisioning SSH key pair matching `id_ed25519` for `micro-1` and `micro-2` |
| `/home/ubuntu/oci/` | `700` | Helper scripts and historical launch artifacts copied from WSL (`a1-retry.sh`, `a1-retry.log`, `a1-success.json`, `adb-create.sh`) |

Shell `PATH` (`$HOME/bin`) and tab completion are configured in `/home/ubuntu/.bashrc`.

## Quick verification & read-only commands

Run as `ubuntu` on `a1-agent`:

```bash
# Confirm CLI version and active path
which oci && oci --version

# Check subscribed regions (must show only home region ap-mumbai-1)
oci iam region-subscription list --output table

# Read root tenancy OCID locally without hardcoding it
T=$(grep '^tenancy=' ~/.oci/config | cut -d= -f2-)

# List compute instances
oci compute instance list --compartment-id "$T" \
  --query 'data[].{"Name":"display-name","Shape":"shape","State":"lifecycle-state"}' \
  --output table

# List Autonomous Databases
oci db autonomous-database list --compartment-id "$T" --output table

# List active budgets
oci budgets budget budget list --compartment-id "$T" \
  --query 'data[].{"Name":"display-name","Amount":amount,"Actual":"actual-spend","Forecast":"forecasted-spend"}' \
  --output table
```

## Accessing the encrypted secrets key

The canonical `age` private key lives in OCI Object Storage (see
[`../../Infra/secrets/README.md`](../../Infra/secrets/README.md)). Because `oci`
is now configured on `a1-agent`, the restore command documented there can be run
directly on `a1` as well as from WSL.

## Documents in this folder

| File | What it covers |
|---|---|
| [always-free-and-operations.md](always-free-and-operations.md) | Always Free quota envelope, current utilization, security posture, and operational guardrails |
