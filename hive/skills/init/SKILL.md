---
name: init
description: Prepare a repo for Beehive flights. Creates the meadow with a flower template, ignores flight folders in git, creates the hive config, writes the hive rules (conventions only), and suggests permission rules for the Beekeeper to approve.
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
3. Hive config: if `.beehive/hive.yml` does not exist, copy `${CLAUDE_SKILL_DIR}/HIVE_TEMPLATE.yml` there unchanged. It has an empty `bees` section and an empty guard list. Never overwrite an existing one. Tell the Beekeeper that guards (build, lint, test commands) are theirs to add under `guards:`; with none, flights run with no mechanical checks and say so.
4. Hive rules: if `.beehive/hive-rules.md` does not exist, write it yourself from CLAUDE.md, README and CONTRIBUTING (whichever exist): short project conventions as a bullet list under `# Hive rules`. No build, lint or test commands: those are guards in the hive config. If there is nothing to take, write the heading and one line saying so. Show the Beekeeper the result in a few lines.
5. Permissions: suggest a `permissions.allow` list for `.claude/settings.json` so flights run without prompts. Include:
   - `Bash(git status*)`, `Bash(git diff*)`, `Bash(git log*)`, `Bash(git show*)`, `Bash(git add*)`, `Bash(git commit*)`, `Bash(git checkout -b*)`, `Bash(git stash*)`
   - one `Bash(<command>*)` entry for each guard `run` command in `.beehive/hive.yml` (none if there are no guards)
   Show the list and ask before writing it. If the Beekeeper says yes, merge it into the existing `allow` array and keep everything that is already there. Never add push, deploy or delete commands.
6. Report: what was created, what was skipped, and the next step:
   - write a flower: `cp .beehive/meadow/FLOWER_TEMPLATE.md .beehive/meadow/<ID>.md`
   - commit the Beehive setup so the working tree is clean
   - fly it: `/beehive:buzz .beehive/meadow/<ID>.md`

## Rules
- Never edit source files.
- Do not commit. The Beekeeper reviews and commits the setup.
