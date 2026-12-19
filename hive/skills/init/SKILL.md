---
name: init
description: Prepare a repo for Beehive flights. Creates the meadow with a flower template, ignores flight folders in git, creates the hive config, has a guard bee write the hive rules, and suggests permission rules for the Beekeeper to approve.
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
4. Hive rules: if `.beehive/hive-rules.md` does not exist, send a `beehive:bee-guard` bee in rules mode to write it. When it is done, read the file and show the Beekeeper the build, lint and test commands in a few lines. Ask them to check the commands once.
5. Permissions: suggest a `permissions.allow` list for `.claude/settings.json` so flights run without prompts. Include:
   - `Bash(git status*)`, `Bash(git diff*)`, `Bash(git log*)`, `Bash(git show*)`, `Bash(git add*)`, `Bash(git commit*)`, `Bash(git checkout -b*)`, `Bash(git stash*)`
   - one `Bash(<command>*)` entry for each build, lint and test command in the hive rules
   Show the list and ask before writing it. If the Beekeeper says yes, merge it into the existing `allow` array and keep everything that is already there. Never add push, deploy or delete commands.
6. Report: what was created, what was skipped, and the next step:
   - write a flower: `cp .beehive/meadow/FLOWER_TEMPLATE.md .beehive/meadow/<ID>.md`
   - commit the Beehive setup so the working tree is clean
   - fly it: `/beehive:buzz .beehive/meadow/<ID>.md`

## Rules
- Never edit source files.
- Do not commit. The Beekeeper reviews and commits the setup.
