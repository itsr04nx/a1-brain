#!/usr/bin/env bash
set -euo pipefail
GW_URL="http://100.100.224.19:4000"
SECRET_FILE="/etc/opencode-gateway-sync.secret"
[ -r "$SECRET_FILE" ] || exit 0
SEC=$(tr -d "[:space:]" < "$SECRET_FILE")

python3 - "$GW_URL" "$SEC" <<'PY'
import json, sqlite3, subprocess, sys, urllib.request

gw_url, sec = sys.argv[1], sys.argv[2]

DOMAIN_MAP = {
    "console-groq": "groq.com",
    "console-openrouter": "openrouter.ai",
    "console-cloudflare-workers-ai": "cloudflare.com",
    "console-z-ai": "z.ai",
    "console-ollama-cloud-1": "ollama.com",
    "console-ollama-cloud-2-its-r04nx": "ollama.com",
    "console-google": "ai.google.dev",
    "console-deepseek": "deepseek.com",
    "console-cerebras": "cerebras.ai",
    "opencode": "opencode.ai",
}

PAID_PROVIDERS = {
    "console-google",
    "console-deepseek",
    "console-cerebras",
    "console-ollama-cloud-1",
    "console-ollama-cloud-2-its-r04nx",
}

MIXED_PROVIDERS = {"console-openrouter", "console-z-ai", "opencode"}

PROVIDER_NOTES = {
    "console-google": "Paid / Google Gemini API (disabled by default)",
    "console-deepseek": "Paid / DeepSeek API (disabled by default)",
    "console-cerebras": "Paid / Cerebras high-speed API (disabled by default)",
    "console-ollama-cloud-1": "Paid / Credits required (402 until topped up)",
    "console-ollama-cloud-2-its-r04nx": "Paid / Credits required (402 until topped up)",
    "console-groq": "Free plan: 30 RPM / 1,000 RPD",
    "console-cloudflare-workers-ai": "Free tier: 10,000 Neurons/day",
    "console-openrouter": ":free models free; other models pay-as-you-go",
    "console-z-ai": "Flash models free; flagship models paid",
    "opencode": "OpenCode Zen (free models exhausted/gated; paid Go)",
}

EXCLUDED_FREE = {
    "@cf/deepseek-ai/deepseek-v4.1-flash-1017",
    "@cf/thinkingmachines/inkling-2-small",
    "@cf/meta/llama-3.2-11b-vision-instruct",
    "glm-5.3-flash",
    "@cf/cloudflare/clairic-flash",
}

def post(ep, obj):
    req = urllib.request.Request(
        f"{gw_url}{ep}",
        data=json.dumps(obj).encode(),
        headers={"Content-Type": "application/json", "X-Sync-Secret": sec},
    )
    with urllib.request.urlopen(req, timeout=25) as r:
        return json.loads(r.read())

dbg = subprocess.run(["sudo", "-u", "ubuntu", "bash", "-c", "cd /home/ubuntu/Workspace && opencode debug config"], capture_output=True, text=True, timeout=25)
docs = json.loads(dbg.stdout)
doc0 = docs[0]["info"]["providers"]

oc_db = sqlite3.connect("/home/ubuntu/.local/share/opencode/opencode.db", timeout=10)
cat_row = oc_db.execute("SELECT value FROM kv WHERE key='models-dev:v2:catalog'").fetchone()
cat = json.loads(json.loads(cat_row[0])["body"]) if cat_row else {}
oc_db.close()

providers = []
models = []

for pid, pinfo in doc0.items():
    if not (pid.startswith("console-") or pid == "opencode"):
        continue
    base = (pinfo.get("settings") or {}).get("baseURL") or ("https://opencode.ai/zen/v1" if pid == "opencode" else "")
    if not base:
        continue
    auth_hdr = "x-opencode-org-id" if pid == "opencode" else "x-org-id"
    is_paid_prov = pid in PAID_PROVIDERS
    is_mixed = pid in MIXED_PROVIDERS
    bmode = "paid" if is_paid_prov else ("mixed" if is_mixed else "free")
    init_enabled = 0 if (is_paid_prov or pid == "opencode") else 1

    providers.append({
        "id": pid,
        "name": pinfo.get("name") or pid,
        "base_url": base,
        "auth_header": auth_hdr,
        "enabled": init_enabled,
        "is_free": 0 if is_paid_prov else 1,
        "billing_mode": bmode,
        "domain": DOMAIN_MAP.get(pid, "rohan.run.place"),
        "notes": PROVIDER_NOTES.get(pid, pinfo.get("package") or "OpenCode Console provider"),
    })

    canon = pinfo.get("canonical") or ("opencode" if pid == "opencode" else "")
    cat_models = (cat.get(canon) or {}).get("models") or {}
    prov_models = pinfo.get("models") or {}

    for mid, minfo in prov_models.items():
        low = mid.lower()
        if mid in EXCLUDED_FREE or "prompt-guard" in low or "safeguard" in low:
            continue
        if "nemotron" in low and not any(k in low for k in ("ultra", "super", "lightning")):
            continue
        if "super-vl" in low:
            continue

        cmeta = cat_models.get(mid) or {}
        cost_text = ((cmeta.get("cost") or {}).get("text") or {})
        c_in = float((cost_text.get("input") or {}).get("price") or 0)
        c_out = float((cost_text.get("output") or {}).get("price") or 0)

        if is_paid_prov:
            model_free = False
        elif pid == "console-openrouter":
            model_free = mid.endswith(":free") or mid == "openrouter/free"
        elif pid == "console-z-ai":
            model_free = low.endswith("-flash") or "-flash-" in low
        elif pid == "opencode":
            model_free = low.endswith("-free") or mid == "big-pickle"
        else:
            model_free = True

        if not model_free:
            models.append({
                "provider_id": pid,
                "model_id": mid,
                "tier": "firm/paid",
                "priority": 90,
                "enabled": 0,
                "is_free": 0,
                "cost_input": c_in,
                "cost_output": c_out,
                "notes": f"Paid ({c_in}/{c_out} per 1M)" if (c_in or c_out) else "Paid / Subscription",
            })
            continue

        tiers = []
        if any(k in low for k in ("coder", "code", "glm-4.7")):
            tiers.append(("firm/coding", 20 if "kimi" not in low else 10))
        if any(k in low for k in ("vision", "4.6v", "-vl")):
            tiers.append(("firm/vision", 20))
        if any(k in low for k in ("ultra", "120b", "70b", "31b", "reasoning")):
            tiers.append(("firm/reasoning", 15 if "ultra" in low else 30))
        if any(k in low for k in ("flash", "lightning", "26b", "27b", "20b", "groq", "openrouter/free")):
            if mid == "glm-4.5-flash":
                fp = 80
            elif pid == "console-groq":
                fp = 10 if "qwen3.8" in low or "70b" in low else 22
            else:
                fp = 30
            tiers.append(("firm/fast", fp))
        if not tiers:
            tiers.append(("firm/auto", 50))
        if pid in ("console-groq", "console-cloudflare-workers-ai", "console-z-ai", "console-openrouter"):
            if ("firm/auto", 50) not in tiers and ("openrouter/free" in low or "qwen3.8" in low or "deepseek-v4.1-flash" in low or "glm-4.7-flash" in low):
                tiers.append(("firm/auto", 12 if "qwen3.8" in low else 30))
        for tier, prio in tiers:
            models.append({
                "provider_id": pid,
                "model_id": mid,
                "tier": tier,
                "priority": prio,
                "enabled": 0 if pid == "opencode" else 1,
                "is_free": 1,
                "cost_input": 0.0,
                "cost_output": 0.0,
                "notes": f"Synced from {pid}",
            })

print("sync-catalog:", post("/internal/sync-catalog", {"providers": providers, "models": models}))

identities = [{"id": "firm-shared", "name": "Firm Shared OpenCode Key", "owner": "firm", "role": "service", "rpm_limit": 120}]
try:
    hdrs = {
        "Host": "paperclip",
        "remote-user": "rohan",
        "remote-email": "rohan@rohan.run.place",
        "remote-name": "Rohan",
        "remote-groups": "admins",
        "Origin": "https://paperclip.rohan.run.place",
    }
    comps = json.loads(urllib.request.urlopen(urllib.request.Request("http://172.30.0.7:3100/api/companies", headers=hdrs), timeout=10).read())
    for comp in comps:
        agents = json.loads(urllib.request.urlopen(urllib.request.Request(f"http://172.30.0.7:3100/api/companies/{comp['id']}/agents", headers=hdrs), timeout=10).read())
        for a in agents:
            identities.append({
                "id": "pc-" + a["id"][:8],
                "name": f"Paperclip: {a['name']} ({a.get('title') or a.get('role')})",
                "owner": a["name"],
                "role": "agent",
                "rpm_limit": 60,
            })
except Exception as e:
    print("paperclip identity warn:", e)

try:
    lc = sqlite3.connect("/home/ubuntu/Workspace/authelia/data/lldap/users.db", timeout=10)
    rows = lc.execute("""
        SELECT DISTINCT u.user_id, COALESCE(u.display_name, u.user_id)
        FROM users u
        JOIN memberships m ON m.user_id = u.user_id
        JOIN groups g ON g.group_id = m.group_id
        WHERE g.display_name IN ('ai', 'ai-dev-core', 'admins')
        ORDER BY u.user_id
    """).fetchall()
    for uid, dname in rows:
        identities.append({"id": f"user-{uid}", "name": f"User: {dname}", "owner": uid, "role": "user", "rpm_limit": 120})
    lc.close()
except Exception as e:
    print("lldap identity warn:", e)

print("sync-identities:", post("/internal/sync-identities", {"identities": identities}))
PY
