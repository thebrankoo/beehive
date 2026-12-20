---
name: flight-analysis
description: Build the flight analysis page of one flight run from its waggle log, a self-contained HTML graph with a lane per cell. Usage /beehive:flight-analysis [flower] [--run <n>]. With no flower it takes the newest flight.
disable-model-invocation: true
---

Build the flight analysis. Do not read the waggle log yourself and do not draw or summarise anything: a script does all of it, with no model call.

1. Run exactly: `sh ${CLAUDE_SKILL_DIR}/flight-analysis.sh $ARGUMENTS` (the arguments are the Beekeeper's flower and `--run <n>`, both optional).
2. On exit 0 the script prints the path of the page it wrote (`.beehive/flights/<ID>/flight-analysis.html`). Tell the Beekeeper that path and nothing more.
3. On any other exit, show the script's message unchanged. Do not retry with other arguments and do not write the page by hand.
