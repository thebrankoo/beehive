---
id: "L-0001"
status: "active"
mode: "remind"
rule: "Whenever the Beehive design changes (bees, flow, settings, terms), also update the Beehive Flow artifact at https://claude.ai/artifact/Qe2YKVZ8qwcii9rG7Nm2Wt in the same task: read it with the Artifact tool, edit, and republish to that same URL."
why: "The Beekeeper uses that page as the plain-language explainer of the whole flow and it must not drift from the real design."
source: {"by": "user", "time": "2026-12-19T12:02:58Z", "session": "dd9cac18-4434-49c9-874d-7ac07f60c084", "words": "on every design of beehive change also update artifact you generated"}
scope: {"paths": ["hive/**", "docs/GLOSSARY.md", "docs/adr/**", "README.md", "HANDOVER.md"], "commands": [], "tasks": ["design", "architecture", "bee", "flow", "glossary"]}
until: null
anchors: []
violations: 0
supersedes: null
---

# L-0001: Whenever the Beehive design changes (bees, flow, settings, terms), also update the Beehive Flow artifact at https://claude.ai/artifact/Qe2YKVZ8qwcii9rG7Nm2Wt in the same task: read it with the Artifact tool, edit, and republish to that same URL.

## Rule

Whenever the Beehive design changes (bees, flow, settings, terms), also update the Beehive Flow artifact at https://claude.ai/artifact/Qe2YKVZ8qwcii9rG7Nm2Wt in the same task: read it with the Artifact tool, edit, and republish to that same URL.

## Why

The Beekeeper uses that page as the plain-language explainer of the whole flow and it must not drift from the real design.

## Where it came from

Said by the person at 2026-12-19T12:02:58Z in session dd9cac18-4434-49c9-874d-7ac07f60c084: "on every design of beehive change also update artifact you generated"

## Where it applies

Paths: `hive/**`, `docs/GLOSSARY.md`, `docs/adr/**`, `README.md`, `HANDOVER.md`
Tasks: `design`, `architecture`, `bee`, `flow`, `glossary`

## Ends when

No end condition: it applies until it is ended or replaced.
