---
name: init
description: Prepare a repo for Beehive flights. Creates the meadow with a flower template, ignores flight folders in git, creates the hive config and warns about guards sharing ports and caches in a swarm, creates inspector and grader brief templates, offers detected guards for the Beekeeper to pick, writes the hive rules (conventions only), and suggests permission rules for the Beekeeper to approve.
disable-model-invocation: true
---

You are preparing this repo for Beehive. Run once per repo. Running again is safe: skip anything that already exists and say so.

## Steps

1. Meadow: if `.beehive/meadow/FLOWER_TEMPLATE.md` does not exist, copy `${CLAUDE_SKILL_DIR}/FLOWER_TEMPLATE.md` there unchanged.
2. Git: if this is a git repo and `.gitignore` has no `.beehive/flights/` line, append:
   ```
   # Beehive flight logs
   .beehive/flights/
   ```
3. Hive config: if `.beehive/hive.yml` does not exist, copy `${CLAUDE_SKILL_DIR}/HIVE_TEMPLATE.yml` there unchanged. It has an empty `bees` section and an empty guard list. Never overwrite an existing one.
   Guard warning: unless `.beehive/hive.yml` already sets `swarm_guards: serial`, tell the Beekeeper (whether the file was just created or already existed): "With a swarm (`swarm` above 1), guards of different cells run in parallel by default. Guards that share a port, a cache, a database or a build folder can fail each other. If yours do, set `swarm_guards: serial` in `.beehive/hive.yml` so guards run one at a time (workers still run in parallel)." Say it in the init report too. Never set `swarm_guards` yourself.
4. Guards: guards (build, lint, test commands) are the Beekeeper's to pick. Detect candidates yourself in this session, never with a bee.
   - If `guards:` in `.beehive/hive.yml` already has entries, skip detection and say so. If `.beehive/hive.yml` existed before this run and `guards:` is empty, still offer candidates.
   - Look at project manifests and CI files: `package.json` scripts, `Makefile` targets, `pyproject.toml`, `setup.cfg`, `tox.ini`, `Cargo.toml`, `go.mod`, `Package.swift`, `*.xcodeproj` / `*.xcworkspace`, `Gemfile`, `pom.xml`, `build.gradle*`, `.github/workflows/*`, `.gitlab-ci.yml`, plus the commands named in CLAUDE.md, README and CONTRIBUTING. Take commands as written there. Do not invent commands and do not run any of them.
   - Present a numbered list of candidates: `name`, `run`, suggested `when` (`cell` for fast checks, `harvest` for slow full runs, `both` otherwise), and where it was found. Skip deploy, publish, install, release and anything that writes outside the repo.
   - Ask the Beekeeper which to keep (numbers, `all` or `none`) and let them change `name`, `run`, `when` or `timeout`. Write nothing until they answer.
   - Write only the picked guards under `guards:` in `.beehive/hive.yml`, in the format of the template comments, replacing `guards: []` and keeping every comment. If none are picked or none are found, leave `guards: []` and tell the Beekeeper that flights will run with no mechanical checks and say so.
5. Hive rules: if `.beehive/hive-rules.md` does not exist, write it yourself from CLAUDE.md, README and CONTRIBUTING (whichever exist): short project conventions as a bullet list under `# Hive rules`. No build, lint or test commands: those are guards in the hive config. If there is nothing to take, write the heading and one line saying so. Show the Beekeeper the result in a few lines. If it exists, skip it and say so.
6. Briefs: if `.beehive/briefs/inspector.md` does not exist, copy `${CLAUDE_SKILL_DIR}/BRIEF_INSPECTOR.md` there unchanged (create the folder). Likewise, if `.beehive/briefs/grader.md` does not exist, copy `${CLAUDE_SKILL_DIR}/BRIEF_GRADER.md` there unchanged. Never overwrite an existing brief, and create no other brief. Tell the Beekeeper it is optional and every section can be left empty.
7. Permissions: suggest a `permissions.allow` list for `.claude/settings.json` so flights run without prompts. Include:
   - `Bash(git status*)`, `Bash(git diff*)`, `Bash(git log*)`, `Bash(git show*)`, `Bash(git add*)`, `Bash(git commit*)`, `Bash(git checkout -b*)`, `Bash(git stash*)`
   - `Bash(sh <absolute path of ${CLAUDE_SKILL_DIR}/../buzz/guard-runner.sh> *)`, because every guard run goes through the guard runner (workers and guard bees call it with `start`, `wait` and `stop`). The guard commands themselves are started by the runner, not by a bee, so they need no entries of their own. Tell the Beekeeper that the path changes when the plugin is updated or moved, and that the entry must then be updated.
   - `Bash(sh <absolute path of ${CLAUDE_SKILL_DIR}/../buzz/waggle.sh> *)`, because the Queen and the bees write the waggle log and the Beekeeper follows it with `watch` through the waggle helper. It writes only to the flight's waggle log. Same note about the path as for the runner.
   - `Bash(sh <absolute path of ${CLAUDE_SKILL_DIR}/../flight-analysis/flight-analysis.sh> *)`, because `/beehive:flight-analysis` runs that script. It reads the waggle log and writes only `flight-analysis.html` in the flight folder. Same note about the path as for the runner.
   Exclude push, PR creation (`gh pr create`), deploy and delete commands, even if a guard or the Beekeeper's wishes suggest them: tell the Beekeeper those stay prompted. Show the list and ask before writing it. Write only on a clear yes: merge it into the existing `allow` array of `.claude/settings.json` (create the file if missing), keep everything already there and add only entries not yet present. On no or no answer, write nothing.
8. Report: what was created, what was skipped, and the next step:
   - write a flower: `cp .beehive/meadow/FLOWER_TEMPLATE.md .beehive/meadow/<ID>.md`
   - commit the Beehive setup so the working tree is clean
   - fly it: `/beehive:buzz .beehive/meadow/<ID>.md`

## Rules
- Never edit source files.
- Never overwrite an existing brief.
- Write guards and the allow list only after the Beekeeper's pick or yes.
- Do not commit. The Beekeeper reviews and commits the setup.
