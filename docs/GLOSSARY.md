# Beehive glossary

| Term | Meaning | On disk |
|---|---|---|
| Beehive | The whole system, shipped as the `beehive` plugin | `hive/` |
| Beekeeper | The human. Writes flowers, accepts honey, opens the honeypot | |
| Queen | Orchestrator, the main Claude Code session running `/beehive:buzz`. Never writes code | `hive/skills/buzz/SKILL.md` |
| Bee | Any subagent. Own context window, reports back to the Queen. Sent as `beehive:bee-<role>` | `hive/agents/bee-*.md` |
| Scout bee | Researches the codebase and maps the comb | `bee-scout.md` |
| Worker bee | Fills one cell with code and tests | `bee-worker.md` |
| Guard bee | Mechanical gate: runs the guards; the verdict comes from their exit codes, never the bee's opinion | `bee-guard.md` |
| Guard | One mechanical check: a named command (`name`, `run`, `when`, optional `timeout`) that passes on exit code 0. Runs per cell, at harvest, or both. A hive has none until the Beekeeper adds them; with none, nothing is checked mechanically and the harvest report warns | `guards` in `.beehive/hive.yml` |
| Guard log | Full output of one guard run, per cell and for the harvest. The sting carries only the failing guard's exit code and at most 15 error lines | `cells/C<n>.guard.md`, `harvest.guard.md` |
| Inspector bee | Judgement gate: reviews the diff against acceptance checks and its brief | `bee-inspector.md` |
| Grader bee | Read-only bee (Skill tool, sonnet/medium by default, `bees.grader`). Grades the honey for risk once, after the harvest guard and inspection passed (never after a dead cell). Informs, never blocks or stings | `bee-grader.md` |
| Grade | Risk of the honey: `RISK: LOW`, `MEDIUM` or `HIGH` with 3 to 5 reasons (blast radius, sensitive areas, diff size, test coverage, reversibility). Shown in the harvest report and the final message; HIGH is called out. Minimum levels from the grader brief are a floor | `harvest.md` |
| Skills used | Line in every scout, worker, inspector and grader report (and in the nectar) naming the installed skills (project, user, plugin) the bee called, or `none`. The guard bee has no Skill tool. Bee rules override skill instructions. Listed per cell in the harvest report | `Skills used` in reports, nectar and `harvest.md` |
| Brief | Optional project context for one bee (`scout`, `worker`, `inspector`, `grader`; the guard bee gets none). Sections: Skills to load (called before the bee starts; briefs are the only place to pin skills), Read first, Rules (a broken one stings the inspector's verdict like a missed acceptance check), Minimum levels (grader brief only: `<area>: <level>` floors for the grade), Focus (look harder), Ignore (never sting; for the grader, does not count toward risk). The Queen passes the path when the file exists. The inspector brief applies to cell inspections and the harvest inspection. Init creates inspector and grader templates and never overwrites a brief | `.beehive/briefs/<role>.md` |
| Hive config | The Beekeeper's settings: model and effort for the Queen and each bee, passed by the Queen as per-call overrides, plus `max_attempts`, `swarm`, `swarm_guards`, `royal_jelly` and `guards`. Missing keys fall back to each bee's defaults | `.beehive/hive.yml` |
| Flower | A ticket, the work order for a flight. Hand-written in the meadow, or a snapshot the Queen writes from a tracker ticket. Bees only get its path | `.beehive/meadow/<ID>.md`, or `flower.md` in the flight folder |
| Snapshot | A flower the Queen wrote from a tracker ticket (a ticket URL or `<tracker>:<key>`, from GitHub, Linear, Jira or any tracker the session has a tool for). Standard flower template, starts with a `Source:` line (tracker, key, URL), leaves out comments and attachments. Fetched again and overwritten on every flight; when the ticket text changed since the previous snapshot, `harvest.md` says so. One flower ID means one source: the same ID from a different source (a meadow flower, another tracker or another ticket URL) stops the flight before any bee. With no acceptance criteria in the ticket the Queen stops and never drafts them. Flower ID is `GH-<number>` for GitHub, otherwise the ticket key (`ABC-12`). When the tracker cannot be told from a key the Queen asks and never guesses; with no tool that reaches the tracker it stops before any bee and names what is missing | `.beehive/flights/<ID>/flower.md` (gitignored) |
| Meadow | Folder of flowers (backlog) | `.beehive/meadow/` |
| Flight | One run of `/beehive:buzz` on one flower | `.beehive/flights/<ID>/` |
| Comb | The plan for a flight | `comb.md` |
| Cell | One task in the comb. The file starts with a `Depends on:` line (`none` or earlier cell IDs) and lists its expected files | `cells/C<n>.md` |
| Nectar | Worker's raw output for a cell, not yet trusted. Ends with a `Skills used` section | `C<n>.nectar.md` |
| Sting | Feedback that sends a cell back for rework | `C<n>.sting.md` |
| Inspection | Inspector's report on a capped cell | `C<n>.inspection.md` |
| Royal jelly | Escalating a worker to a stronger model and effort from a chosen attempt on (default opus, medium, attempt 3) after cheaper attempts were stung. Never downgrades a worker already on a higher model. `royal_jelly: off` disables it. Cells that used it are marked in the harvest report | `royal_jelly` in `.beehive/hive.yml` |
| Capped cell | Cell that passed guard and inspector and is committed | `[x]` in `comb.md` |
| Dead cell | Cell that failed all attempts (`max_attempts`, default 3); changes stashed, flight ends (in a swarm, cells already running finish first) | `[!]` in `comb.md` |
| Hive rules | Project conventions every bee follows. Commands live in guards, not here | `.beehive/hive-rules.md` |
| Comb branch | Git branch for a flight | `hive/<ID>` |
| Honey | All capped cells after the harvest checks pass | the comb branch |
| Honeypot | Pull request. The body starts with the grade line, then (for a tracker flight) the snapshot's `Source:` line so the tracker's own pull request integration can link the ticket, then the harvest report. Beehive writes nothing back to the tracker, and carries a `risk:low`, `risk:medium` or `risk:high` label. Without the GitHub CLI or a GitHub remote the label (and the PR without the CLI) is skipped and the Queen says so | pushed and opened only on the Beekeeper's yes |
| Harvest | Final full guard + inspection, then the grade and the report | `harvest.md` |
| Swarm | The cells being filled at the same moment, each by its own worker in its own worktree. Its maximum size is set by `swarm: <n>` in the hive config; off by default. `--swarm [n]` on `/beehive:buzz` overrides the config (bare flag means 3, `--swarm 1` forces one at a time). With swarm above 1, independent cells run at once, each in a worktree under the flight folder made from the comb branch HEAD, and the Queen cherry-picks each capped cell onto the comb branch as one commit. Cells with overlapping expected files run one after the other. A cherry-pick conflict is aborted (the comb branch is never left half-merged), stung with the cell and files it conflicted with, and the cell is redone from a fresh worktree off the new comb HEAD as its next attempt; nobody resolves conflicts. When a cell dies in a swarm, no new cell starts, running cells finish and merge, the dead cell's changes are stashed and its worktree removed, its dependents are listed as not started, and no grader runs. `swarm_guards: serial` runs guards one at a time across the swarm (default `parallel`); `/beehive:init` warns that parallel guards can clash on shared ports and caches | `swarm` and `swarm_guards` in `.beehive/hive.yml` |
| `/beehive:buzz` | Command that launches a flight on a flower file, a ticket URL or `<tracker>:<key>`, with an optional `--swarm [n]` | |
| `/beehive:init` | Command that prepares a repo for flights (meadow, gitignore, hive config, guards the Beekeeper picks, hive rules, brief templates, permissions) | |

Verdicts: guard `PASS | FAIL`, inspector `CAP | STING`, worker `DONE | BLOCKED`, scout `COMB: OK | NEEDS_INPUT | TOO_BIG`, grader `RISK: LOW | MEDIUM | HIGH`.
