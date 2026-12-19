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
     Guard bee  (haiku)  build/lint/test          -> PASS | FAIL
     Inspector bee (sonnet) diff vs checks        -> CAP | STING
       FAIL or STING -> C<n>.sting.md -> fresh worker (max_attempts, default 3)
       CAP -> commit on hive/ABC-12, next cell
        |
   Harvest: full guard + full inspection -> harvest.md
        |
   Beekeeper decides on the honeypot (PR)
```

Terms: see [docs/GLOSSARY.md](docs/GLOSSARY.md). Current state and next steps: [HANDOVER.md](HANDOVER.md).

## Repo layout

```
.claude-plugin/marketplace.json   marketplace: lets people install the plugin from this repo
hive/                             the beehive plugin
  .claude-plugin/plugin.json      plugin manifest (name, version)
  skills/buzz/                    /beehive:buzz (Queen instructions)
  skills/init/                    /beehive:init (sets up a repo, holds FLOWER_TEMPLATE.md and HIVE_TEMPLATE.yml)
  agents/                         bee-scout, bee-worker, bee-guard, bee-inspector
scripts/try-example.sh            set up examples/tiny-calc in /tmp for a test flight
examples/tiny-calc/               tiny Python project with one flower (CALC-1)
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
- has a guard bee write `.beehive/hive-rules.md` (build, lint, test commands). Check it once.
- suggests a `permissions.allow` list for `.claude/settings.json` and writes it only on your yes

Commit the result. `/beehive:buzz` refuses to fly without the hive rules and the gitignore line.

## Hive config

`.beehive/hive.yml` sets model and effort per bee. Every key is optional; a missing key uses the bee's own default.

| Bee | Default model | Default effort |
|---|---|---|
| scout | opus | high |
| worker | haiku | medium |
| guard | haiku | low |
| inspector | sonnet | high |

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

Models are aliases only: `haiku`, `sonnet`, `opus`, `fable`. Effort: `low`, `medium`, `high`, `xhigh`, `max`. The Queen checks the file before any bee runs and refuses unknown bee names, other models, bad effort values, a bad `max_attempts` and an `on_attempt` greater than `max_attempts`. It warns if `CLAUDE_CODE_EFFORT_LEVEL` or `CLAUDE_CODE_SUBAGENT_MODEL_FORCE` is set (they beat the config) or if the session model differs from `queen.model`. The harvest report lists the model and effort each bee ran on. Per-call effort needs Claude Code 2.1.292 or later. See [ADR 0001](docs/adr/0001-hive-config-via-per-call-overrides.md).

## Skills

Scout, worker and inspector bees have the Skill tool, so they can use skills the Beekeeper already has installed (project, user and plugin skills). The guard bee does not. Bee rules override skill instructions: a worker never commits or pushes, the inspector stays read-only, the scout writes only in the flight folder. Every bee report and nectar ends with a `Skills used` line, and `harvest.md` lists skills used per cell, so you can see which skills mattered. `examples/tiny-calc` ships a project skill (`calc-conventions`) to check this.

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
