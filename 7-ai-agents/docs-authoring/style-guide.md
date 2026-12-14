# Documentation Style Guide

> **Owner:** IT Operations · **Last reviewed:** 2026-12-14

## Voice

- Write for a competent on-call engineer who has **not** seen this system before.
- Prefer the imperative: "Run X, expect Y", not "X can be run".
- Name the failure mode before the fix: what you see, why it happens, what to do.
- No marketing language, no filler, no emoji.

## Shape

- `# Title` once, then `##` sections. Avoid skipping levels.
- Tables for mappings (ports, IPs, signature → cause → fix).
- Fenced code blocks with the language (`bash`, `yaml`, `text`).
- UTC timestamps in logs and timelines (`2026-12-14 05:56:04 UTC`).

## Accuracy

- Distinguish **verified** (you ran it) from **inferred** (you reasoned it).
- If a number matters (timeout, threshold, retention), write the actual value.
- When a doc becomes wrong, fix it in the same run that discovered the truth.

## Size

| Lines | Verdict |
|---|---|
| < 80 | healthy module |
| 80–200 | acceptable for a component runbook |
| > 260 | split it; `firm-docs check` warns |

## Naming

- Folders: `kebab-case`
- Files: `kebab-case.md`; incident records `INC-YYYY-MM-DD-NN.md`
- Index files: `README.md`
