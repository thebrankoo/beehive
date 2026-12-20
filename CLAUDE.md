# Beehive repo

This repo builds Beehive, a software factory for Claude Code. Read HANDOVER.md first for status and next steps, docs/GLOSSARY.md for terms.

- Beehive ships as a Claude Code plugin. Source of truth is `hive/` (the plugin root). Bees live in `hive/agents/bee-*.md`, the Queen in `hive/skills/buzz/SKILL.md`, repo setup in `hive/skills/init/SKILL.md`.
- Plugin agents are namespaced: skills must send bees as `beehive:bee-<role>`, never bare `bee-<role>`.
- Do not bump `version` in `hive/.claude-plugin/plugin.json` when implementing new work; bump only after the person explicitly says so. Installed copies only update when it changes.
- This repo does not install the hive into itself. Test by running `scripts/try-example.sh` and flying in `/tmp/beehive-tiny-calc` with `claude --plugin-dir <this repo>/hive`.
- Run `claude plugin validate hive` and `claude plugin validate .` after touching manifests or frontmatter.
- Run `sh tests/guard-runner-test.sh` after touching `hive/skills/buzz/guard-runner.sh`.
- Always use Beehive terms (flower, flight, comb, cell, nectar, sting, cap, honey, honeypot) in files, commits and docs.
- Keep the system stack-agnostic. Project-specific commands belong in a target repo's `.beehive/hive-rules.md`, never in bee prompts.
- When a change affects terms or flow, update docs/GLOSSARY.md, README.md and HANDOVER.md in the same commit.
- Writing style: direct and plain, no em dashes.
