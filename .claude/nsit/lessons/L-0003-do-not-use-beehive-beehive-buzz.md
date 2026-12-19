---
id: "L-0003"
status: "active"
mode: "remind"
rule: "Do not use Beehive (/beehive:buzz flights) to implement tickets in this repo; implement them directly."
why: "Beehive is not yet safe to use; the person will say when the whole implementation is done."
source: {"by": "user", "time": "2026-12-19T12:49:38Z", "session": "60524e05-1e37-43e9-91c4-6054785c9d98", "words": "for next tickets don't use beehive for implementation...when whole implementation is done i'll let you know when beehive is safe to use"}
scope: {"paths": [], "commands": [], "tasks": []}
until: {"kind": "text", "text": "the person says Beehive is safe to use"}
anchors: []
violations: 0
supersedes: null
---

# L-0003: Do not use Beehive (/beehive:buzz flights) to implement tickets in this repo; implement them directly.

## Rule

Do not use Beehive (/beehive:buzz flights) to implement tickets in this repo; implement them directly.

## Why

Beehive is not yet safe to use; the person will say when the whole implementation is done.

## Where it came from

Said by the person at 2026-12-19T12:49:38Z in session 60524e05-1e37-43e9-91c4-6054785c9d98: "for next tickets don't use beehive for implementation...when whole implementation is done i'll let you know when beehive is safe to use"

## Where it applies

Everywhere in this project (always-on, shown at every session start and to every subagent).

## Ends when

the person says Beehive is safe to use (the plugin can't check this itself; Claude ends the lesson when it holds)
