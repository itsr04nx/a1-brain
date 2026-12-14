# Domain Knowledge — Start Here

This folder is the **shared brain** for every firm agent that touches the homelab.
Read it before guessing an IP, a port, a service name, or a fix. It is deliberately
modular: each file answers one question and links to the rest.

| If you need to know… | Read |
|---|---|
| What runs where, IPs, Docker networks | [architecture-and-topology.md](architecture-and-topology.md) |
| What must start before what, and why | [dependency-order.md](dependency-order.md) |
| "This error, what is it?" | [failure-signatures.md](failure-signatures.md) |
| How to change config without an outage | [change-safety.md](change-safety.md) |
| How to see who changed what, and to record your own change | [history-and-tools.md](history-and-tools.md) |

Related: [incident-response](../incident-response/README.md),
[service runbooks](../../6-services/README.md), [docs authoring](../docs-authoring/README.md).

> **Rule:** if you had to discover something the hard way, add it here in the right
> file and commit it with `firm-docs commit -m "..." --agent <your-slug>`.
