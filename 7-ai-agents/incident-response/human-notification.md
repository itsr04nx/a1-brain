# Human Notification

> **Owner:** IT Operations · **Last reviewed:** 2026-12-14

**Command:** `/usr/local/bin/firm-incident-mail <eta|update|escalation|resolved>`

- **Recipients:** `it-alerts@rohan.run.place` (expands to the human admins). Default is
  already correct; do not invent a recipient list.
- **Template:** light RunUI theme, severity-striped white header, key-facts table,
  summary / impact / timeline / root cause / verification / next steps, Paperclip CTA.
- **Threading:** one thread per incident. The first mail is the root; every later mail
  is a reply (`In-Reply-To` + `References`, `Re:` subject). No manual headers.
- **Identity linking:** `ROH-…` and its `INC-…` record share one thread automatically
  from the incidents index; use `--thread-alias` for anything else.
- **Suppression:** repeated mail of the same kind is dropped — `resolved` 6 h, `eta`
  90 min, `escalation` 60 min, `update` 30 min; identical content 24 h; no `eta`/`update`
  after a `resolved`. `suppressed: …` **exits 0**: the humans already have it. Do not
  retry or work around it.
- **Overrides:** `--force` (still threads), `--cooldown-minutes N`, `--no-thread`.
- **Inspect:** `firm-incident-mail --incident ROH-xxx --thread-status`,
  `firm-incident-mail --list-threads`.

## Minimum content

Every `eta`, `escalation` or `resolved` mail needs `--title`, `--summary` (what is
broken, for whom), at least one `--impact`, at least one timestamped `--action`, plus
`--eta` or `--root-cause`. "Investigating" alone is a failed notification.

## What not to send

- an acknowledgement to another agent;
- a second ETA or a second resolution "to be safe";
- a mail that only restates the alert text.
