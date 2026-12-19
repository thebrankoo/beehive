# Beehive handover

Date: 2026-12-19
Status: `beehive` plugin 0.6.0 (ticket #10), released as tag `v0.6.0`. Flown end to end on the tiny-calc fixture (see the release bullet below). Not yet flown on a real repo and the honeypot is untested on a real GitHub remote. Expect the prompts and flow to change after the first real flights.

## Goal

A universal (not iOS-specific) software factory that runs on a plain Claude subscription in local Claude Code, zero extra budget. One flower (ticket) goes in; the Queen splits it into cells, cheap bees do the work in separate contexts, every cell is gated by a guard and an inspector, failed work is stung back for rework, and approved work ends up as honey on a comb branch ready for a honeypot (PR).

## What exists

- Plugin `beehive` in `hive/` (`.claude-plugin/plugin.json`), marketplace in `.claude-plugin/marketplace.json` at the repo root.
- `/beehive:buzz` skill (`hive/skills/buzz/SKILL.md`): Queen instructions for the full flight: hive check, prepare, scout, cell loop, dead-cell handling, harvest, report.
- `/beehive:init` skill (`hive/skills/init/SKILL.md`): one-time repo setup: flower template, gitignore, hive rules (conventions only, written by the Queen's init session), suggested permission allow list (written only on the Beekeeper's yes).
- Five bees (`hive/agents/`), sent as `beehive:bee-<role>`:
  - `bee-scout` opus/high, read + write in flight folder only, writes comb and cells.
  - `bee-worker` haiku/medium, edits code, never commits, writes nectar.
  - `bee-guard` haiku/low, runs the guards and reports exit codes, writes only the guard log, never edits code.
  - `bee-inspector` sonnet/high, read-only, CAP or STING.
  - `bee-grader` sonnet/medium, read-only, grades the honey once at harvest.
- All bees have `Agent` in `disallowedTools`, so no nested bees.
- Hive config `.beehive/hive.yml` (ticket #2, ADR 0001): `/beehive:init` copies `HIVE_TEMPLATE.yml`; the Queen validates it in the hive check and passes `model` and `effort` on every bee call; the harvest report records them. Bee frontmatter holds the defaults. Not yet flown: verify with worker set to sonnet on tiny-calc.
- Royal jelly and attempts (ticket #3): `max_attempts` (default 3) and `royal_jelly` (`off`, or model, effort, `on_attempt`; default opus, medium, 3) in `hive.yml`. The hive check refuses `on_attempt` > `max_attempts`; `harvest.md` marks royal jelly cells and the attempt. Verified on tiny-calc: CALC-2 (fixture check fails attempts 1 and 2) showed `royal jelly: attempt 3 (sonnet, low)` in `harvest.md`. Not yet flown: `royal_jelly: off`.
- Skills (ticket #6): scout, worker and inspector have the `Skill` tool (guard does not) and each prompt says bee rules beat skill instructions. Reports and nectar carry a `Skills used` line; the Queen lists it per cell in `harvest.md`. tiny-calc has a `calc-conventions` project skill as fixture. Verified on tiny-calc: scout, worker and inspector reported `calc-conventions`, and `harvest.md` lists it per cell.
- Guards (ticket #4): `guards` in `hive.yml` (`name`, `run`, `when` cell/harvest/both, `timeout`). The hive check refuses bad guards. The worker runs the cell guards before DONE; the guard bee (verify only, no rules mode, no Skill tool) runs them in order, stops at the first failure and takes PASS/FAIL from exit codes, writing `C<n>.guard.md` / `harvest.guard.md`. With no guards the Queen skips the guard bee and `harvest.md` plus the final message warn. Hive rules hold conventions only; `/beehive:init` writes them itself. tiny-calc has two guards (`build`, `test`; `test` includes the royal jelly fixture). Flown on tiny-calc: CALC-2 gave guard stings (`test` exit 1 on attempts 1 and 2) and attempt 3 passed; `--no-guards` with CALC-1 put the no-guards warning at the top of `harvest.md`. Not yet flown: a guard that times out.
- Init proposes guards (ticket #5): `/beehive:init` detects candidate guards in the main session (manifests, CI files, CLAUDE.md, README, CONTRIBUTING; never runs them), shows them and writes only the picked ones into `hive.yml`; none picked leaves `guards: []`. It drafts hive rules, and suggests an allow list (git read and commit commands plus one entry per picked guard, never push or PR creation) written only on the Beekeeper's yes. Rerun skips what exists; init never commits. Flown with `scripts/try-example.sh --bare` and `/beehive:init`; the Beekeeper reported it passed (guard candidates from `README.md` and `.github/workflows/ci.yml`). The resulting files were not inspected afterwards.
- Briefs (ticket #7): optional `.beehive/briefs/<role>.md` for scout, worker and inspector (sections Skills to load, Read first, Rules, Focus, Ignore). The Queen passes the path when the file exists (inspector on cells and harvest) and lists briefs used in `harvest.md`. Init copies `BRIEF_INSPECTOR.md` and never overwrites. tiny-calc has an inspector brief pinning `calc-conventions` with a docstring rule. Flown: CALC-1 attempt 1 was stung for a missing docstring and `calc-conventions` shows under the inspector's `Skills used`.
- Grader (ticket #8): `bee-grader` (sonnet/medium, read-only, Skill tool, no Agent; `bees.grader`). The Queen sends it once at harvest after the harvest guard and inspection passed (also after an extra fix cell), never after a dead cell. It returns `RISK: LOW | MEDIUM | HIGH` with 3 to 5 reasons; the grade goes in `harvest.md` and the final message (HIGH called out) and never blocks. The grader brief (`.beehive/briefs/grader.md`, template `BRIEF_GRADER.md`, created by init, never overwritten) adds a `Minimum levels` section with `<area>: <level>` floors. tiny-calc has a grader brief with `calc.py: MEDIUM`. The honeypot body and a `risk:` label are not built yet (they need the honeypot step). Verified: the grader bee alone, sent on a tiny-calc comb branch with a 5 line `calc.py` change, returned `RISK: MEDIUM` and said the `calc.py: MEDIUM` minimum raised it from LOW. Flown in full flights (CALC-1, CALC-2): `harvest.md` has `RISK: MEDIUM` and the minimum level line.
- Honeypot step (ticket #9): section 4 of the Queen. After a finished flight and only on the Beekeeper's yes: push `hive/<ID>`, write `honeypot.md` (grade line, then `harvest.md`), create the `risk:` label with a fixed color if missing (low 0E8A16, medium FBCA04, high B60205) and run `gh pr create --label`. Without a GitHub remote nothing is pushed; without `gh` the label and PR are skipped; a failed label still gives a PR. Not yet flown: verify by hand on a real GitHub remote, plus the no-CLI fallback (`PATH` without `gh`).
- Release 0.6.0 (ticket #10): version bumped from 0.5.0 on the Beekeeper's say (the ticket text said 0.2.0, which would have been a downgrade). `claude plugin validate hive` and `claude plugin validate .` both pass. The Beehive Flow page (https://claude.ai/artifact/Qe2YKVZ8qwcii9rG7Nm2Wt) was checked against the Queen, `HIVE_TEMPLATE.yml` and README and matches. Fixture flights on `/tmp/beehive-tiny-calc` (`scripts/try-example.sh`, then `claude --plugin-dir <repo>/hive`):
  - CALC-1 clean flight: passed. 2 of 2 cells capped, inspector sting on a missing docstring, guards `build` and `test` green, `RISK: MEDIUM` from the `calc.py: MEDIUM` floor, briefs and skills listed.
  - CALC-2: passed. Guard failed attempts 1 and 2, `royal jelly: attempt 3 (sonnet, low)`.
  - `--no-guards` with CALC-1: passed. Warning at the top of `harvest.md`.
  - `--bare` plus `/beehive:init`: reported passed by the Beekeeper.
  - NOT flown: `royal_jelly: off`, worker set to sonnet in `hive.yml`, honeypot on a real GitHub remote, honeypot with no `gh` on the PATH.
  - Known rough edges: `harvest.md` does not always list each bee's model and effort (CALC-1 says only "frontmatter defaults"); a second flight in the same repo branches from the first flight's comb branch unless the repo is reset; untracked `.claude/nsit/` and `__pycache__/` show up as noise in reports.
- Flowers from GitHub issues (ticket #12, part of #11): `/beehive:buzz <GitHub issue URL>`. The Queen fetches with `gh issue view <url> --json number,title,body,url` (never comments), writes a snapshot flower `.beehive/flights/GH-<n>/flower.md` (template format, `Source:` line on top, gitignored) and flies it; FLOWER_ID is `GH-<n>`. No acceptance criteria in the issue: the Queen stops before any bee with "Acceptance criteria are required" and both fixes, and never drafts them. Hand-written flowers are unchanged. ADR 0002 records that trackers feed local flowers and Beehive owns no integrations. Fixture: `examples/stub-gh/` (a `gh` stub with issue 1 with criteria, issue 2 without, both with a sentinel comment); launch with `PATH=<repo>/examples/stub-gh:$PATH claude --plugin-dir <repo>/hive`. Flown on tiny-calc with the stub: issue 1 ran a full flight (C1 stung once for a missing docstring, `RISK: MEDIUM`), left `flower.md` with the `Source:` line, no comment text in it and a clean working tree; issue 2 stopped before any bee with the explicit message and both fixes, no branch or flight folder; CALC-1 local flight unchanged. Run headless only with `--allowedTools` for `Bash`, and a fixture `.gitignore` for `.claude/nsit/`. ID clashes, drift notes in `harvest.md` and `Source:` in the honeypot body are later tickets of #11. No version bump.
- Flights from any tracker (ticket #13, part of #11): `/beehive:buzz` takes a ticket URL (GitHub, Linear `linear.app/.../issue/KEY`, Atlassian `.../browse/KEY`), `<tracker>:<key>` (`gh:12`, `linear:ABC-12`, `jira:PROJ-5`) or a bare key. The Queen infers the tracker from the URL, the git remote and the tools it has; an ambiguous key (Linear or Jira) makes it ask and never guess; with no tool for the tracker it stops before any bee and names what is missing. Fetch is read only through the session's own tools, no comments. FLOWER_ID is `GH-<n>` or the key; the `Source:` line is `<tracker> <ID> <url>` and the URL and short form give the same file. No `trackers:` config. Fixture: `examples/stub-linear/linear` (ABC-12 with criteria, ABC-13 without, both with a sentinel comment). Checked: the stub script alone and `claude plugin validate`. NOT flown yet: a full flight on `linear:ABC-12`, the ask on a bare key, the missing-tool stop for `jira:PROJ-5`. No version bump.
- Stable IDs and re-flying (ticket #14, part of #11): FLOWER_ID is `GH-<n>` or the ticket key and drives the flight folder and `hive/<ID>`. Section "Stable IDs and re-flying" in the Queen: the ID clash check (a meadow flower, a snapshot with another `Source:` tracker or URL, or an earlier hand-written flight with the same ID) stops before any bee, writes nothing and never picks another ID or deletes a folder; same tracker, ID and URL is a re-fly. Every flight fetches again and overwrites `flower.md`; when the text (without the `Source:` line) differs from the old snapshot, `harvest.md` gets a `NOTE: the ticket text changed ...` line. A failed fetch or a ticket without criteria leaves the old snapshot alone. Re-flying with an existing `hive/<ID>` branch is still out of scope (the Queen stops if creating it fails). Checked: `claude plugin validate`. NOT flown: a clash, a second flight on the stub ticket, an edited stub ticket. No version bump.
- Honeypot carries the source ticket (ticket #15, part of #11): for a tracker flight `honeypot.md` is the grade line, the snapshot's `Source:` line copied unchanged, then `harvest.md`; hand-written flowers are unchanged and nothing is written to the tracker. `examples/stub-gh/gh` now also stubs `gh pr create --body-file` (copies the body to `$GH_STUB_PR_BODY`). Checked: the stub alone and `claude plugin validate`. NOT flown: a full flight through the honeypot step on the stub. No version bump.
- Swarm fixture (ticket #17, part of #16): `examples/swarm-calc` (shapes, stats, units, a one line `registry.py`, guards `build` and `test`, `royal_jelly: off`, no `swarm` key) with flowers SWARM-1 (three independent cells plus a dependent one), SWARM-2 (two cells on `stats.py`), SWARM-3 (two cells that both rewrite the `registry.py` line: forced cherry-pick conflict once cells run at once) and SWARM-4 (`cursed.py` cell that always dies through `.beehive/dead-cell.py` in the `test` guard). `scripts/try-example.sh --example swarm-calc [dest]` sets it up; its README says how to fly each scenario. Sequential flights only, as the Queen has no swarm yet. Flown: SWARM-1 sequentially on the fixture (4 cells capped on attempt 1, guards green, `RISK: LOW`, no worktrees). NOT flown: SWARM-2, SWARM-3, SWARM-4. The fixture `.gitignore` needs `.claude/nsit/` or the Queen stops on a dirty tree. No version bump.
- Swarm switch and scout contract (ticket #18, part of #16): `swarm: <n>` in `hive.yml` (1 to 8, absent or 1 means one at a time) and `--swarm [n]` on `/beehive:buzz`. The Queen splits the flag off the argument first (any position; a file or ticket reference is never the flag; a bare flag means 3; the flag beats the config); bad flag or config values stop the flight before any bee runs. The scout writes `Depends on: none | C<a>, C<b>` and `## Expected files` in every cell file; with SWARM above 1 the Queen greps for both and stops if one is missing. Parallel filling is NOT built: with SWARM above 1 the Queen says cells are still filled one at a time and notes it in `harvest.md`; with swarm off nothing changes. Checked: `claude plugin validate`. NOT flown: a flight with the flag or config, the bad values, a scout run showing the new cell lines. `swarm_guards` is a later ticket of #16. No version bump.
- Parallel flight, happy path (ticket #19, part of #16): with SWARM above 1 section 2s of the Queen fills cells in rounds. A cell starts when its `Depends on:` cells are capped, a slot is free and its `## Expected files` do not overlap a running cell (or an earlier waiting one); overlaps are serialised and listed in `harvest.md` with `swarm: <n>`. Each cell gets `git worktree add -b hive-cell/<ID>/C<n> .beehive/flights/<ID>/worktrees/C<n> hive/<ID>` (the branch cannot be `hive/<ID>/C<n>`, git refs clash with the comb branch). Worker, guard and inspector take a `Worktree` input and work in it. On CAP the Queen commits `<ID> C<n>: <title>` in the worktree, cherry-picks it onto the comb branch (one at a time, comb order), removes the worktree and cell branch. Harvest and an extra fix cell stay sequential. Dead cells and cherry-pick conflicts in a swarm are NOT handled (flight ends failed, worktrees left; later tickets of #16, scenarios SWARM-3 and SWARM-4). Checked: `claude plugin validate`, and the git commands (worktree add, commit, cherry-pick, remove, branch delete) in a scratch repo. NOT flown: SWARM-1 or SWARM-2 with `--swarm 2`. No version bump.
- `scripts/try-example.sh` + `examples/tiny-calc` for a quick test flight (Python stdlib only, flower CALC-1). Load the plugin with `--plugin-dir`.
- `docs/GLOSSARY.md`.

## How it works (short)

1. Queen checks that `/beehive:init` ran (hive rules exist, flights are gitignored), resolves the flower (a file, or a snapshot from a GitHub issue URL) and checks it, creates `.beehive/flights/<ID>/`, branches `hive/<ID>` from a clean tree.
2. Scout writes `comb.md` and `cells/C<n>.md`. Each cell file is self contained because workers never see the flower.
3. Per cell, max `max_attempts` (default 3) attempts: worker -> guard -> inspector. FAIL or STING overwrites `C<n>.sting.md` and a fresh worker retries. From `on_attempt` (default 3) the worker gets royal jelly (model and effort passed per invocation).
4. CAP = commit `<ID> C<n>: <title>`. `max_attempts` failures = dead cell, `git stash`, flight ends.
5. Harvest: full guard + inspector on the whole branch, one extra fix cell allowed, then the grader bee grades the honey, then `harvest.md` and a short report. Never pushes or opens a honeypot without the Beekeeper's yes (section 4: push, label, PR).

## Key decisions

- State lives in files, bees get paths not contents. Keeps the Queen's context small and makes flights inspectable after the fact.
- Bees report in fixed short formats (10 to 25 lines) so the Queen can parse verdicts.
- Guard before inspector: no point spending sonnet tokens reviewing code that does not build.
- Cells run sequentially unless swarm is on. Swarm uses worktrees the Queen creates itself, not `isolation: worktree`, which branches from the default branch and not the comb branch HEAD.
- One scout does research and planning. Splitting out an architect bee was considered and declined for v1.
- Bee terms used in file names, commits, verdicts and docs.
- Distributed as a plugin, not copied into repos. One source, versioned updates, easy to disable. Cost: bees cannot be edited per repo; per-repo differences belong in hive rules.
- Repo setup moved out of `/buzz` into `/beehive:init`. In v1 `/buzz` wrote `hive-rules.md` and then required a clean tree, so the first flight in a fresh repo would stop itself.

## Facts checked against Claude Code docs (Dec 2026)

- Subagent frontmatter supports `name`, `description`, `tools`, `disallowedTools`, `model` (`haiku`, `sonnet`, `opus`, `fable`, full ID, `inherit`), `permissionMode`, `maxTurns`, `skills`, `hooks`, `isolation: worktree`, `effort`, `color`, `background`.
- Model precedence: per-invocation `model` param > agent `model` field > `CLAUDE_CODE_SUBAGENT_MODEL` > parent model. Royal jelly relies on the per-invocation param.
- Subagents can nest up to 3 levels by default; blocked here via `disallowedTools: Agent`.
- Commands are merged into skills. In a plugin, `skills/<name>/SKILL.md` gives `/<plugin>:<name>`. `disable-model-invocation: true` keeps `/beehive:buzz` and `/beehive:init` manual only (the model does not see them).
- Plugin agents are namespaced `<plugin>:<agent>`. Checked with a headless session: `beehive:bee-guard`, `beehive:bee-inspector`, `beehive:bee-scout`, `beehive:bee-worker`.
- Plugin agents do not support `hooks`, `mcpServers` or `permissionMode` frontmatter. No bee uses them. Plugin-level hooks (`hooks/hooks.json`) are supported.
- `${CLAUDE_SKILL_DIR}` in a skill resolves to that skill's folder; `/beehive:init` uses it to find `FLOWER_TEMPLATE.md`.
- If the main session runs in `acceptEdits`, `auto` or `bypassPermissions`, that mode overrides a bee's `permissionMode`.

Docs: https://code.claude.com/docs/en/sub-agents, https://code.claude.com/docs/en/slash-commands, https://code.claude.com/docs/en/plugins

## Not verified yet

- Any flight on a real repo with a real stack.
- `royal_jelly: off` and a configured worker model (sonnet) on tiny-calc.
- The files `/beehive:init` writes on a bare repo (hive rules, allow list). The run was reported as passed, not inspected.
- A guard that times out (exit `timeout`).
- Install from the marketplace after the first push to GitHub.
- Whether the Queen reliably passes royal jelly's per-invocation `model` and `effort` on the right attempt.
- Whether bees stay within the report line limits.
- Haiku's success rate as worker on a real codebase (iOS/TCA in particular).
- Usage cost of one flight on the subscription.

## Next steps (suggested order)

1. Run a real flower on one of your own repos (small change) and read every file in the flight folder to note where bees drifted.
2. Verify the honeypot on a throwaway GitHub repo (see item 4) and fly the unflown fixture scenarios listed in the release bullet.
3. Flight resume: `/beehive:buzz` on a flower with an existing flight folder continues from the first uncapped cell instead of starting over.
4. Verify the honeypot step by hand on a real GitHub remote and with no `gh` on the PATH.
5. Swarm: parallel cells. Needs worktrees created from the comb branch HEAD (manual `git worktree add` by the Queen) plus a merge step, and the scout marking which cells are independent.
6. Meadow runner: process several flowers in a row (headless `claude -p` loop), for unattended runs on a dedicated machine.
7. Metrics in harvest: attempts per cell, stings by guard vs inspector, royal jelly rate. Use them to tune models and cell size.
8. Evals with `claude plugin eval` so prompt changes to the Queen and bees are measured, not guessed.
9. Add a LICENSE (needed for the public plugin directory) and an icon.

## Working on this repo

Edit files under `hive/`. Test with `claude --plugin-dir <this repo>/hive` in a scratch repo (`scripts/try-example.sh`); changes apply on the next launch. Validate with `claude plugin validate hive` and `claude plugin validate .`. Bump the version in `plugin.json` only when the Beekeeper says so.
