# Hooks record the facts about every bee run, a Queen helper records her own steps, the log holds names and paths only

A flight needs one record of what happened (the waggle log), so the Beekeeper can follow it live and review it afterwards. The question was who writes it.

Three writers were possible: the Queen writes everything, each bee writes its own lines, or the plugin's hooks write what they can see. Each has a cost.

- The Queen writing everything fills her context with one call per fact and fails silently when she forgets one. She also never sees what happens inside a bee.
- Bees writing their own lines can forget, can write a wrong cell or attempt, and would need new instructions in every bee prompt for facts the harness already knows.
- Hooks see every bee start, every tool call inside a bee and every stop, cost no model tokens and cannot be forgotten. They cannot see the Queen's decisions (receipt check, sting, cap, redo, dead cell, harvest reuse, grade) or a bee's token total, because no hook receives tokens.

## Decision

- Hooks (`hive/hooks/hooks.json`, `waggle-hook.sh`) write the facts about every `beehive:bee-*` run: `sent`, `step` milestones and `reported`. They act only while a run is open for the session, and they find the bee's cell and attempt from the one `Waggle:` line the Queen puts first in every bee prompt, never from the rest of the prompt.
- The Queen writes her own steps and each bee's `usage` (token total, tool uses, duration, read from the completion notice) with one helper call per step. The helper (`waggle.sh`) is the only place that knows the line format.
- Bees write only `said`: at most three plain sentences per run, through the same helper, so the Beekeeper gets their reasoning. A bee that forgets or fails the call changes nothing: verdicts, report formats and gates are unchanged.
- The log holds names and paths only. A waggle has a fixed set of field names, so a prompt, code, command text or command output has no field to go in, and every text is cut at 200 characters. A page built from the log can be shared without leaking secrets.
- Nothing is logged outside a flight: the helper writes only for the session id of an open run, so a second Claude session in the same repo never writes into the log and a crashed flight cannot leave hooks writing forever.
- The flight analysis takes its hand-off edges from fixed rules per role and cell, never from prompt text, so a change in the Queen's wording cannot silently break the graph. Missing facts show as gaps (a dashed edge, "no report", "did not finish") and are never guessed.

## Consequences

- Logging costs the bees no tokens for facts. The Queen's context grows by one short helper call per step, which we accept.
- If hooks do not run (an older Claude Code, hooks disabled, an untrusted plugin), the flight is unaffected and the log has only the Queen's lines and the bees' sentences. The analysis still draws every bee from the Queen's `usage` lines and the page says what is missing.
- The system message for a sent bee shows only for the Queen's own hooks. Milestones inside a bee reach the Beekeeper through `waggle.sh watch` in a second terminal.
- A swarm pairs a sent bee with its pending call by role, oldest first, so two bees of the same role sent at once could swap tags. A missing or wrong tag shows as a gap, never as a failure.
- Hooks need only `sh` and `awk`, so the plugin stays stack agnostic and needs no `jq` or Python.
