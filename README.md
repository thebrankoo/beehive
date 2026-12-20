<p align="center">
  <img src="docs/assets/logo.jpeg" alt="Beehive logo: a bee over a half-filled honeycomb cell" width="220">
</p>

# Beehive

A software factory for Claude Code. One flower (ticket) in, honey (a reviewed, tested comb branch) out, ready for the honeypot (PR).

```
/beehive:buzz .beehive/meadow/ABC-12.md
        |
   Queen (main session)
        |
   Scout bee (opus)        -> comb.md + cells/C1..Cn.md
        |
   for each cell:
     Worker bee (haiku; royal jelly from `on_attempt`, default opus on the 3rd try) -> code + C<n>.nectar.md
     Guards: the worker's own guard run counts when its receipt matches the tree;
     otherwise Guard bee (haiku) runs them -> PASS | FAIL (exit codes)
     Inspector bee (sonnet) diff vs checks        -> CAP | STING
       FAIL or STING -> C<n>.sting.md -> fresh worker (max_attempts, default 3)
       CAP -> commit on hive/ABC-12, next cell
        |
   Harvest: full guard + full inspection (a sequential flight reuses `both` guards that
   already passed on the identical tree, per the last cell's receipt)
     Grader bee (sonnet) once, after both passed  -> RISK: LOW | MEDIUM | HIGH (informs, never blocks)
     -> harvest.md
        |
   Beekeeper decides on the honeypot (PR): on yes, push + gh pr create + risk label
```

Terms: see [docs/GLOSSARY.md](docs/GLOSSARY.md). Current state and next steps: [HANDOVER.md](HANDOVER.md).

## Quick start

1. Install the plugin (once, inside Claude Code):
   ```
   /plugin marketplace add thebrankoo/beehive
   /plugin install beehive@beehive
   ```
2. Set up your repo (once). Start `claude` in the target repo and run `/beehive:init`. Pick your guards (build, lint, test), check `.beehive/hive-rules.md`, then commit the result.
3. Write a flower: `cp .beehive/meadow/FLOWER_TEMPLATE.md .beehive/meadow/ABC-12.md` and fill it in. Acceptance criteria matter most. Commit it so the working tree is clean.
4. Fly: `claude --permission-mode acceptEdits`, then `/beehive:buzz .beehive/meadow/ABC-12.md`.
5. Read `.beehive/flights/ABC-12/harvest.md` (cells, attempts, guards, grade) and the branch `hive/ABC-12`. Nothing is pushed until you say yes to the honeypot.

To try it without touching your own repo, use the example: `scripts/try-example.sh`, then `cd /tmp/beehive-tiny-calc && claude --plugin-dir <this repo>/hive --permission-mode acceptEdits` and `/beehive:buzz .beehive/meadow/CALC-1.md`. CALC-2 shows royal jelly after two failed attempts.

For the parallel-cells work (swarm, #16) there is a second example: `scripts/try-example.sh --example swarm-calc` sets up `/tmp/beehive-swarm-calc` with four flowers (`SWARM-1` parallel and dependent cells, `SWARM-2` overlapping files, `SWARM-3` a forced cherry-pick conflict, `SWARM-4` a cell that always dies). With `--swarm 2` or more they fly in parallel; `examples/swarm-calc/README.md` says how to fly each scenario and what to expect.

To fly from a GitHub issue instead of a flower file: `/beehive:buzz https://github.com/<owner>/<repo>/issues/<n>`. The Queen reads the issue with your `gh`, writes a snapshot flower to `.beehive/flights/GH-<n>/flower.md` (gitignored, `Source:` line on top, no comments or attachments) and flies it. The issue needs acceptance criteria (a checklist or an "Acceptance criteria" section); without them the Queen stops and the Beekeeper adds them or hand-writes a flower. Try it offline with the stub: `PATH=<this repo>/examples/stub-gh:$PATH claude ...`, then `/beehive:buzz https://github.com/beehive-fixtures/tiny-calc/issues/1` (issue 2 has no criteria).

Any tracker works, not only GitHub: `/beehive:buzz` also takes a Linear or Jira URL, or the short form `<tracker>:<key>` (`linear:ABC-12`, `jira:PROJ-5`, `gh:12`), and a bare key like `ABC-12`. The Queen fetches through the tools the session already has (`gh`, a Linear or Atlassian MCP server, a CLI) and Beehive ships no tracker code and has no tracker settings. The URL and the short form of one ticket give the same flight and snapshot. Every flight fetches the ticket again and overwrites the snapshot, so an edited ticket is picked up, and `harvest.md` notes when the ticket text changed since the previous flight. The ID names the folder and the `hive/<ID>` branch; if the same ID already belongs to a different source (a meadow flower, another tracker, another repo's issue) the Queen stops and says so. Re-flying when the `hive/<ID>` branch already exists is a known gap. If a key fits more than one tracker (`ABC-12` is Linear or Jira) the Queen asks which; if no tool can reach the tracker it stops before any bee and names what is missing. Try it offline with the stub: `PATH=<this repo>/examples/stub-linear:$PATH claude ...`, then `/beehive:buzz linear:ABC-12` (`linear:ABC-13` has no criteria).

Status: flown end to end on the tiny-calc fixture only. The honeypot has not run against a real GitHub remote yet. See [HANDOVER.md](HANDOVER.md).

## Repo layout

```
.claude-plugin/marketplace.json   marketplace: lets people install the plugin from this repo
hive/                             the beehive plugin
  .claude-plugin/plugin.json      plugin manifest (name, version)
  skills/buzz/                    /beehive:buzz (Queen instructions), guard-runner.sh (the guard runner) and waggle.sh (the waggle helper)
  hooks/                          hooks.json and waggle-hook.sh (record every bee run in the waggle log)
  skills/flight-analysis/         /beehive:flight-analysis (builds the flight analysis page with flight-analysis.sh and TEMPLATE.html)
  skills/init/                    /beehive:init (sets up a repo, holds FLOWER_TEMPLATE.md, HIVE_TEMPLATE.yml and BRIEF_INSPECTOR.md and BRIEF_GRADER.md)
  agents/                         bee-scout, bee-worker, bee-guard, bee-inspector, bee-grader
tests/guard-runner-test.sh        automated test of the guard runner
tests/waggle-test.sh              automated test of the waggle helper
tests/waggle-hook-test.sh         automated test of the waggle hook
tests/flight-analysis-test.sh     automated test of the flight analysis
scripts/try-example.sh            set up an example (tiny-calc, or --example swarm-calc) in /tmp for a test flight
examples/tiny-calc/               tiny Python project with flowers CALC-1 and CALC-2 and two guards
examples/swarm-calc/              small Python project with flowers SWARM-1 to SWARM-4 for the parallel, overlap, conflict and dead-cell scenarios
examples/stub-gh/                 stub `gh` with canned issues for GitHub issue flights (put first on the PATH)
examples/stub-linear/             stub `linear` CLI with canned tickets for non-GitHub tracker flights
docs/GLOSSARY.md                  Beehive terminology
HANDOVER.md                       status, decisions, open work
```

## Install

```
/plugin marketplace add thebrankoo/beehive
/plugin install beehive@beehive
```

Update later with `/plugin marketplace update beehive`. Bump `version` in `hive/.claude-plugin/plugin.json` on every release, or installed copies will not see the change.

## Set up a repo

In the target repo, run `/beehive:init` once. It:
- copies the flower template to `.beehive/meadow/FLOWER_TEMPLATE.md`
- adds `.beehive/flights/` to `.gitignore`
- creates `.beehive/hive.yml`, the hive config (skipped if it exists)
- writes `.beehive/hive-rules.md` (project conventions only, no commands), drafted from CLAUDE.md, README and CONTRIBUTING. Check it once.
- creates `.beehive/briefs/inspector.md` and `.beehive/briefs/grader.md`, templates for the inspector and grader briefs (see Briefs). Never overwritten.
- detects guard candidates (build, lint, test commands) from manifests, CI files, CLAUDE.md, README and CONTRIBUTING, shows them, and writes only the ones you pick. Pick none and `guards:` stays empty (see Guards). Init never runs the commands.
- suggests a `permissions.allow` list for `.claude/settings.json`: git read and commit commands plus one entry per picked guard. Push and PR creation are never included. Written only on your yes.

Running init again skips what exists and says so. Init never commits: review and commit the result. `/beehive:buzz` refuses to fly without the hive rules and the gitignore line.

## Hive config

`.beehive/hive.yml` sets model and effort per bee. Every key is optional; a missing key uses the bee's own default.

| Bee | Default model | Default effort |
|---|---|---|
| scout | opus | high |
| worker | haiku | medium |
| guard | haiku | low |
| inspector | sonnet | high |
| grader | sonnet | medium |

```yaml
bees:
  worker:
    model: sonnet
    effort: medium
```

Attempts and royal jelly are in the same file:

```yaml
max_attempts: 3          # a cell is dead after this many failed tries
royal_jelly:             # or `royal_jelly: off`
  model: opus
  effort: medium
  on_attempt: 3          # must not be greater than max_attempts
```

Defaults are as shown. From `on_attempt` on, the worker runs on royal jelly's model and effort; it is never downgraded below the worker's own model. With `royal_jelly: off`, every attempt uses the worker's configured model. `harvest.md` marks each cell that used royal jelly and on which attempt.

Swarm (parallel cells):

```yaml
swarm: 3                 # 1 to 8 cells at once; absent or 1 means one at a time
swarm_guards: serial     # parallel (default) or serial
```

`/beehive:buzz <flower> --swarm [n]` overrides it (flag in any position, bare flag means 3, `--swarm 1` forces one at a time). A bad value in the flag or the config stops the flight before any bee runs. The scout writes a `Depends on:` line and an `## Expected files` list in every cell file; with a swarm above 1 the Queen fills independent cells at the same time. Each cell gets its own worktree (`.beehive/flights/<ID>/worktrees/C<n>`, branch `hive-cell/<ID>/C<n>`) made from the comb branch HEAD, starts when a slot is free and its `Depends on:` cells are capped, and never runs next to a cell with overlapping expected files. A capped cell is cherry-picked onto the comb branch as one `<ID> C<n>: <title>` commit, then its worktree and branch are removed. Harvest stays sequential, and `harvest.md` records the swarm size and the serialised cells. A cherry-pick conflict is aborted, so the comb branch is never left half-merged; the cell gets a sting naming the cell and files it conflicted with and is redone from a fresh worktree off the new comb HEAD as its next attempt (`harvest.md` notes the redo). Nobody resolves conflicts. When a cell dies in a swarm, nothing new starts, cells already running finish and are merged, the dead cell's changes are stashed and its worktree removed, cells that depend on it (and any other cell that never started) are listed as not started in `harvest.md`, and no grader runs; the flight is marked failed.

`swarm_guards: serial` makes guards run one at a time across the swarm (workers and inspectors still run in parallel; a cell that is ready for its guard waits its turn, lowest comb order first, and workers do not run guards themselves). The default `parallel` lets guards of different cells run at once, which breaks when guards share a port, a cache, a database or a build folder; `/beehive:init` warns about this. A value other than `parallel` or `serial` stops the flight before any bee runs, and `harvest.md` records `swarm_guards`.

Leftover worktrees: every flight in a git repo ends by checking `git worktree list` and the `hive-cell/<ID>/*` branches. A clean flight says nothing; leftovers are listed by name (in `harvest.md` and to the Beekeeper) with the command that removes them. A later flight on the same flower stops before any bee while one of its worktrees or cell branches exists, names what to remove and deletes nothing itself. Flight resume is not built.

Models are aliases only: `haiku`, `sonnet`, `opus`, `fable`. Effort: `low`, `medium`, `high`, `xhigh`, `max`. The Queen checks the file before any bee runs and refuses unknown bee names, other models, bad effort values, a bad `max_attempts`, a bad `swarm`, a bad `swarm_guards` and an `on_attempt` greater than `max_attempts`. It warns if `CLAUDE_CODE_EFFORT_LEVEL` or `CLAUDE_CODE_SUBAGENT_MODEL_FORCE` is set (they beat the config) or if the session model differs from `queen.model`. The harvest report lists the model and effort each bee ran on. Per-call effort needs Claude Code 2.1.292 or later. See [ADR 0001](docs/adr/0001-hive-config-via-per-call-overrides.md).

## Guards

Guards are the mechanical checks you define in `.beehive/hive.yml`. The verdict comes from exit codes, never from a bee's opinion.

```yaml
guards:
  - name: build
    run: npm run build
    when: both          # cell, harvest or both (default both)
  - name: unit tests
    run: npm test
    when: cell
    timeout: 120        # seconds, 1 to 600 (default 300)
```

- `name` and `run` are required, names are unique. The Queen refuses to fly on a bad guard before any bee runs.
- `name` and `run` are one line each (several commands: put them in a script and run the script).
- Every guard run goes through the guard runner (`hive/skills/buzz/guard-runner.sh`). The Queen writes the cell and harvest guards once per flight to `guards.cell.txt` and `guards.harvest.txt` in the flight folder and gives bees the runner path and that file, never the commands. The runner runs the guards in order in the background, stops at the first failure, stops a guard that runs past its `timeout` (exit `timeout`), and writes the log and a receipt. Bees call `wait` until the run is done; `wait` always returns before the 180 second cap Claude Code puts on bee commands, so a guard may run for minutes without a bee looking stuck. A bee only ever waits on or stops its own run, and never looks up or kills processes by name.
- While it iterates, the worker runs the narrowest tests or checks it finds in the repo, the hive rules or its brief (Beehive names none). When the change is done it runs every cell guard once through the runner, and again only after a fix. Its last guard run must come after its last edit, and the nectar names the receipt of that run.
- After DONE the Queen runs the runner's `check` on that receipt, in the repo root or the cell's worktree, with the current guard list. `MATCH PASS` is the cell's guard verdict (no guard bee, straight to the inspector). `MATCH FAIL` stings the cell from the receipt, same content as a guard bee sting (failing guard, exit code, at most 15 error lines, log path). `STALE` (the worker edited after its last run, the guard list changed, no receipt, no git, or `swarm_guards: serial`, where workers run no guards) sends the guard bee. A receipt belongs to one cell and one attempt, so an earlier attempt's receipt never counts. Stings, attempts and royal jelly count as before, and `harvest.md` shows `guard: receipt` or `guard: guard bee` per cell. See [ADR 0004](docs/adr/0004-worker-guard-receipt-replaces-guard-bee.md).
- The guard bee runs the harvest guards that need a run, and the cell guards when the receipt does not match, through the runner. It reports the runner's summary unchanged and passes only if every guard exited 0. It edits and writes nothing and has no Skill tool.
- At harvest a sequential flight does not run again a guard that already passed on the identical code. The Queen runs `check` on the last capped cell's worker receipt (repo root, the cell guard list). On `MATCH PASS`, every guard with `when: both` is reused, `when: harvest` guards still run, and with none left no guard bee is sent. `harvest.md` gets `harvest guards reused: <names> (tree of C<n>)` when any were reused, and nothing when all ran. Every harvest guard runs in a swarm flight (the cells were guarded in worktrees, so the trees differ), when the last cell was guarded by the guard bee, and on any `STALE`. The harvest inspection always runs. When something is reused the guard bee gets a list of the remaining guards (`guards.harvest.run.txt` in the flight folder), and when nothing is left `harvest.guard.md` is not written. To fly it, use `scripts/try-example.sh --harvest-guard` (adds a harvest only guard `lint`).
- Full output goes to `cells/C<n>.guard.md` (harvest: `harvest.guard.md`) in the flight folder, written by the runner. A failing guard becomes the sting: guard name, exit code and at most 15 error lines.
- No guards is valid, but then nothing is built, linted or tested mechanically. The Queen skips the guard bee, and `harvest.md` and the final message carry a warning.
- Before 0.5.0 the guard bee detected build, lint and test commands into the hive rules. Move those commands into `guards:` and remove the command sections from `hive-rules.md`.
- To fly the waiting path on purpose, use `scripts/try-example.sh --slow-guard`: it adds a cell guard `slow` (`sleep 200`) to the copy.
- To fly the stale receipt on purpose, use `scripts/try-example.sh --late-edit` (tiny-calc): a worker brief makes a worker edit `calc.py` after its last guard run, so `check` says `STALE` on attempt 1 and the guard bee runs.

## Skills

Scout, worker, inspector and grader bees have the Skill tool, so they can use skills the Beekeeper already has installed (project, user and plugin skills). The guard bee does not. Bee rules override skill instructions: a worker never commits or pushes, the inspector and grader stay read-only, the scout writes only in the flight folder. Every bee report and nectar ends with a `Skills used` line, and `harvest.md` lists skills used per cell, so you can see which skills mattered. `examples/tiny-calc` ships a project skill (`calc-conventions`) to check this.

## Briefs

A brief is optional project context for one bee, in `.beehive/briefs/<role>.md` (`scout`, `worker`, `inspector` or `grader`). The Queen passes the path when the file exists and never creates one. Sections:

- `## Skills to load`: skills the bee calls before it starts. Briefs are the only place to pin skills; the bee's `Skills used` line shows them.
- `## Read first`: files to read before the work.
- `## Rules`: project rules. For the inspector, a broken rule stings like a missed acceptance check.
- `## Focus`: areas to look at harder.
- `## Ignore`: things the inspector never stings on.
- `## Minimum levels` (grader brief only, in place of Rules): lines like `- src/payments/**: HIGH`.

The inspector brief is the main one and applies to cell inspections and the harvest inspection. `examples/tiny-calc` ships one that pins `calc-conventions` and has a docstring rule. `harvest.md` lists the briefs used.

## Grade

Once per flight, after the harvest guard and inspection passed (including any extra fix cell), the Queen sends the grader bee. It never runs after a dead cell. It reads the flower, comb, full comb branch diff, inspections, guard logs and the grader brief, and returns `RISK: LOW | MEDIUM | HIGH` with 3 to 5 reasons, weighing blast radius, sensitive areas, diff size, test coverage and reversibility. It is read-only, has the Skill tool, and configurable through `bees.grader`.

The grade informs you and never blocks, stings or retries anything. It goes into `harvest.md` and the final message; HIGH is called out on its own line. Minimum levels in `.beehive/briefs/grader.md` are a floor: a change that touches the area is graded at least that level.

```
## Minimum levels
- src/payments/**: HIGH
- database migrations: HIGH
- docs/**: LOW
```

`examples/tiny-calc` ships a grader brief with `calc.py: MEDIUM`.

## Honeypot

The Queen asks before anything leaves the machine. On a no, everything stays on the local comb branch. On a yes she pushes `hive/<ID>`, applies a `risk:low`, `risk:medium` or `risk:high` label (creating it with a fixed color if missing: green, yellow, red) and opens the PR with the GitHub CLI. The PR body starts with the grade line (`RISK: <level>`), followed by `harvest.md`. For a flight from a tracker ticket the body also carries the snapshot's `Source:` line (tracker, key, URL) right after the grade line, so the tracker's own pull request integration can link the ticket. Beehive stays read-only toward trackers: no comments, no status changes. Hand-written flowers get no `Source:` line.

Without a GitHub remote nothing is pushed; without the GitHub CLI (or a login) the branch is pushed, the label and the PR are skipped, and the Queen says so. If only the label fails, the PR is still opened.

## Fly

1. `cp .beehive/meadow/FLOWER_TEMPLATE.md .beehive/meadow/<ID>.md` and fill it in. Acceptance criteria matter most.
2. Clean working tree.
3. `claude --permission-mode acceptEdits`, then `/beehive:buzz .beehive/meadow/<ID>.md`.

## Develop

Edit files under `hive/`. Load the plugin straight from source, no install needed:

```
scripts/try-example.sh
cd /tmp/beehive-tiny-calc && claude --plugin-dir ~/Projects/beehive/hive --permission-mode acceptEdits
/beehive:buzz .beehive/meadow/CALC-1.md
```

Changes in `hive/` apply on the next launch. Check the manifests with `claude plugin validate hive` and `claude plugin validate .`.

The guard runner (`hive/skills/buzz/guard-runner.sh`) has an automated test. Run it with one command; it builds scratch git repos in a temp folder, takes about 20 seconds and exits non-zero when a case fails:

```
sh tests/guard-runner-test.sh
```

The waggle helper (`hive/skills/buzz/waggle.sh`) has its own test, which takes a few seconds:

```
sh tests/waggle-test.sh
```

The helper writes the waggle log of a flight (`.beehive/flights/<ID>/waggle.jsonl`, one line per event, text cut at 200 characters, never prompts, code, commands or output) and only while a run is open for the session id it was given. `waggle.sh watch [flower]` prints the newest run of a flight as readable lines, also after the flight ended; run it in a second terminal to follow a flight. `waggle.sh start|end|say|event` write the lines. Hooks and the Queen call it. Each bee prompt carries a `Say:` line with a ready `say` command, and every bee says what it is about to do in plain words, at most three sentences per run, never code, commands or output (`watch` shows them as `said` lines).

The Queen opens and closes the run, starts every bee prompt with a `Waggle:` line, logs her own steps and each bee's usage, and prints one plain line per bee return and step in the main terminal, for example `C2 a1 | worker DONE | 42s | 18k tokens` or `C2 a1 | stung by inspector: missing docstring, retry as attempt 2`. In a second terminal, `waggle.sh watch` shows the same flight from its log.

Plugin hooks (`hive/hooks/`, one script `waggle-hook.sh`, POSIX sh and awk only) record every `beehive:bee-*` run while a run is open for the session: `sent` (role, cell, attempt, model), `step` (edited or wrote with the path, reads collapsed into one `read` with a count, a guard run started or finished, otherwise "ran a command") and `reported` (verdict, effort, duration), tagged from the `Waggle:` line (a missing line gives an untagged run). They find the project through `CLAUDE_PROJECT_DIR`, do nothing for other sessions, other agents or outside a run, and never log a prompt, command text or output. A hook on the Queen's own `Agent` call prints `waggle sent: C2 a1 worker (haiku)` in the main terminal. Test: `sh tests/waggle-hook-test.sh`. Bees still do not write their own sentences (ticket #35).

`/beehive:flight-analysis [flower] [--run <n>]` turns one run of the waggle log into `.beehive/flights/<ID>/flight-analysis.html` and prints the path. A shell script fills one self-contained page (no model call, no external script, font or network, light and dark): a header (flower, run, outcome, start, wall time, tokens), a top lane for the flight (scout, harvest bees, reuse, grader) and one lane per cell with time running left to right, a node per bee run and Queen step (receipt check, cap, harvest reuse), and edges from fixed rules per role and cell, named by the file handed on (`C1.md`, `C1.a1.worker.receipt`, `C1.guard.md`, `C1.inspection.md`, `C1.sting.md`). A sting is drawn as an edge to the next attempt's worker with its reason. A node with no known link gets a dashed edge and a banner counts it. Click a node for its milestones and sentences. With no flower it takes the newest flight, with no `--run` the newest run. Its test: `sh tests/flight-analysis-test.sh`. A retry is a loop back to the next attempt's worker labelled with its reason (a guard name and exit code, or the inspector's reason), a cherry-pick conflict is a loop naming the clashing cell and files, and a worker on royal jelly is marked. A dead cell ends in a dead node and a cell with a cell file but no waggle in the newest run is marked never started. The header adds totals: attempts, stings by guard and inspector, royal jelly count, conflict redos, dead and never-started cells and the swarm size. Missing data never fails the command and nothing is guessed: a banner counts missing events, a bee with no end says "no report" and a run with no end says "did not finish".
