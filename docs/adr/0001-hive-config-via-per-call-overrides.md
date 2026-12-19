# Hive config reaches bees as per-call overrides

The Beekeeper sets model and effort for each bee and for royal jelly in `.beehive/hive.yml`, a file committed in the target repo. The Queen reads it and passes `model` and `effort` on every Agent call. Each bee's frontmatter holds only its defaults. We chose this because plugin agent frontmatter cannot be edited per repo, and plugin `userConfig` values are substituted only into body text (never frontmatter), are stored per machine rather than per repo, and are not committed with the project.

## Consequences

- Overrides accept model aliases only (`haiku`, `sonnet`, `opus`, `fable`), because the per-call `model` parameter does. Only the plugin's own frontmatter defaults can name a full model ID.
- Per-call `effort` needs Claude Code v2.1.292 or later.
- `CLAUDE_CODE_EFFORT_LEVEL` and `CLAUDE_CODE_SUBAGENT_MODEL_FORCE` beat these overrides, so the Queen warns when either is set.
- The Queen's own model and effort cannot be set this way. A running session cannot change its own model. `queen:` in `hive.yml` is used only where Beehive launches Claude itself (the meadow runner), and an interactive `/beehive:buzz` warns when the session model differs from it.
- Royal jelly settings in `hive.yml` are deferred. For now the Queen escalates a haiku worker to sonnet on the last attempt and never downgrades a configured model.
