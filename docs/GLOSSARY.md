# Beehive glossary

| Term | Meaning | On disk |
|---|---|---|
| Beehive | The whole system, shipped as the `beehive` plugin | `hive/` |
| Beekeeper | The human. Writes flowers, accepts honey, opens the honeypot | |
| Queen | Orchestrator, the main Claude Code session running `/beehive:buzz`. Never writes code | `hive/skills/buzz/SKILL.md` |
| Bee | Any subagent. Own context window, reports back to the Queen. Sent as `beehive:bee-<role>` | `hive/agents/bee-*.md` |
| Scout bee | Researches the codebase and maps the comb | `bee-scout.md` |
| Worker bee | Fills one cell with code and tests | `bee-worker.md` |
| Guard bee | Mechanical gate: build, lint, test. Also writes hive rules | `bee-guard.md` |
| Inspector bee | Judgement gate: reviews the diff against acceptance checks | `bee-inspector.md` |
| Flower | A ticket | `.beehive/meadow/<ID>.md` |
| Meadow | Folder of flowers (backlog) | `.beehive/meadow/` |
| Flight | One run of `/beehive:buzz` on one flower | `.beehive/flights/<ID>/` |
| Comb | The plan for a flight | `comb.md` |
| Cell | One task in the comb | `cells/C<n>.md` |
| Nectar | Worker's raw output for a cell, not yet trusted | `C<n>.nectar.md` |
| Sting | Feedback that sends a cell back for rework | `C<n>.sting.md` |
| Inspection | Inspector's report on a capped cell | `C<n>.inspection.md` |
| Royal jelly | Escalating a worker to a stronger model on the last attempt | |
| Capped cell | Cell that passed guard and inspector and is committed | `[x]` in `comb.md` |
| Dead cell | Cell that failed all attempts; changes stashed, flight ends | `[!]` in `comb.md` |
| Hive rules | Build, lint, test commands and project conventions. Written by `/beehive:init` | `.beehive/hive-rules.md` |
| Comb branch | Git branch for a flight | `hive/<ID>` |
| Honey | All capped cells after the harvest checks pass | the comb branch |
| Honeypot | Pull request | opened only on the Beekeeper's yes |
| Harvest | Final full guard + inspection, then the report | `harvest.md` |
| Swarm | Parallel workers in separate worktrees (not built yet) | |
| `/beehive:buzz` | Command that launches a flight | |
| `/beehive:init` | Command that prepares a repo for flights (meadow, gitignore, hive rules, permissions) | |

Verdicts: guard `PASS | FAIL`, inspector `CAP | STING`, worker `DONE | BLOCKED`, scout `COMB: OK | NEEDS_INPUT | TOO_BIG`.
