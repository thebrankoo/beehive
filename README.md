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
   Scout bee (sonnet)      -> comb.md + cells/C1..Cn.md
        |
   for each cell:
     Worker bee (haiku, sonnet with royal jelly on 3rd try) -> code + C<n>.nectar.md
     Guard bee  (haiku)  build/lint/test          -> PASS | FAIL
     Inspector bee (sonnet) diff vs checks        -> CAP | STING
       FAIL or STING -> C<n>.sting.md -> fresh worker (max 3 attempts)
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
  skills/init/                    /beehive:init (sets up a repo, holds FLOWER_TEMPLATE.md)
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
- has a guard bee write `.beehive/hive-rules.md` (build, lint, test commands). Check it once.
- suggests a `permissions.allow` list for `.claude/settings.json` and writes it only on your yes

Commit the result. `/beehive:buzz` refuses to fly without the hive rules and the gitignore line.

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
