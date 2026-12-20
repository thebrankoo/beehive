#!/bin/sh
# Test for the flight analysis (hive/skills/flight-analysis/flight-analysis.sh).
# Builds waggle logs in a temp folder, runs the script and checks the page it writes.
# Usage: sh tests/flight-analysis-test.sh   (exits non-zero when any case fails)
# Set ANALYSIS=<path> to test another copy of the script.

ROOT=$(cd "$(dirname "$0")/.." && pwd)
ANALYSIS=${ANALYSIS:-"$ROOT/hive/skills/flight-analysis/flight-analysis.sh"}
SH=${SH:-sh}
T=$(mktemp -d "${TMPDIR:-/tmp}/flight-analysis-test.XXXXXX")
T=$(cd "$T" && pwd -P)
FAILS=0
CASES=0

cleanup() { rm -rf "$T"; }
trap cleanup EXIT INT TERM

fail() { echo "  FAIL: $*"; FAILS=$((FAILS + 1)); }
begin() { CASES=$((CASES + 1)); echo "case: $*"; }

expect_has() {
  case "$1" in
    *"$2"*) ;;
    *) fail "$3: expected to find [$2]" ;;
  esac
}
expect_lacks() {
  case "$1" in
    *"$2"*) fail "$3: did not expect [$2]" ;;
    *) ;;
  esac
}
expect_eq() { [ "$1" = "$2" ] || fail "$3: expected [$2], got [$1]"; }

# analyse <project dir> [args]: runs the script against a project folder.
analyse() { _p=$1; shift; CLAUDE_PROJECT_DIR=$_p "$SH" "$ANALYSIS" "$@"; }

# node <page> <role> <cell> <attempt>: the node id of a node (cell and attempt may be empty).
node() {
  grep -F "data-role=\"$2\"" "$1" | grep -F "data-cell=\"$3\" data-attempt=\"$4\"" | grep '^<a href' |
    sed -n 's/.*data-node="\(n[0-9]*\)".*/\1/p' | head -n 1
}
# kindnode <page> <kind> <cell> <attempt>
kindnode() {
  grep -F "data-kind=\"$2\"" "$1" | grep -F "data-cell=\"$3\" data-attempt=\"$4\"" | grep '^<a href' |
    sed -n 's/.*data-node="\(n[0-9]*\)".*/\1/p' | head -n 1
}
# edge_file <page> <from id> <to id>: the file an edge is named by ("" when no such edge).
edge_file() {
  grep -F "data-from=\"$2\" data-to=\"$3\"" "$1" | sed -n 's/.*data-file="\([^"]*\)".*/\1/p' | head -n 1
}
has_edge() { grep -q -F "data-from=\"$2\" data-to=\"$3\"" "$1"; }
attr_of() { grep -F "data-node=\"$2\"" "$1" | grep '^<a href' | sed -n "s/.*$3=\"\\([^\"]*\\)\".*/\\1/p" | head -n 1; }

# line <writer-less waggle line>: appends one waggle to a log.
w() { printf '%s\n' "$2" >> "$1"; }

new_flight() { mkdir -p "$T/$1/.beehive/flights/$2"; echo "$T/$1/.beehive/flights/$2"; }

# golden_run <log> <run>: a clean flight of CALC-1, two cells, receipts matched, harvest guards reused.
golden_run() {
  L=$1 R=$2
  w "$L" "{\"run\":$R,\"t\":\"2026-12-20T10:00:00Z\",\"kind\":\"flight\",\"writer\":\"queen\",\"flower\":\"CALC-1\",\"phase\":\"start\",\"swarm\":1,\"guards\":\"yes\"}"
  w "$L" "{\"run\":$R,\"t\":\"2026-12-20T10:01:30Z\",\"kind\":\"usage\",\"writer\":\"queen\",\"role\":\"scout\",\"bee\":\"a01\",\"tokens\":40000,\"tool_uses\":20,\"duration\":88}"
  w "$L" "{\"run\":$R,\"t\":\"2026-12-20T10:03:00Z\",\"kind\":\"usage\",\"writer\":\"queen\",\"role\":\"worker\",\"bee\":\"a02\",\"cell\":\"C1\",\"attempt\":1,\"tokens\":18000,\"tool_uses\":12,\"duration\":80}"
  w "$L" "{\"run\":$R,\"t\":\"2026-12-20T10:03:01Z\",\"kind\":\"receipt\",\"writer\":\"queen\",\"cell\":\"C1\",\"attempt\":1,\"verdict\":\"MATCH PASS\"}"
  w "$L" "{\"run\":$R,\"t\":\"2026-12-20T10:03:50Z\",\"kind\":\"usage\",\"writer\":\"queen\",\"role\":\"inspector\",\"bee\":\"a03\",\"cell\":\"C1\",\"attempt\":1,\"tokens\":9000,\"tool_uses\":5,\"duration\":48}"
  w "$L" "{\"run\":$R,\"t\":\"2026-12-20T10:03:52Z\",\"kind\":\"capped\",\"writer\":\"queen\",\"cell\":\"C1\",\"attempt\":1,\"commit\":\"abc1234\"}"
  w "$L" "{\"run\":$R,\"t\":\"2026-12-20T10:05:00Z\",\"kind\":\"usage\",\"writer\":\"queen\",\"role\":\"worker\",\"bee\":\"a04\",\"cell\":\"C2\",\"attempt\":1,\"tokens\":15000,\"tool_uses\":9,\"duration\":60}"
  w "$L" "{\"run\":$R,\"t\":\"2026-12-20T10:05:01Z\",\"kind\":\"receipt\",\"writer\":\"queen\",\"cell\":\"C2\",\"attempt\":1,\"verdict\":\"MATCH PASS\"}"
  w "$L" "{\"run\":$R,\"t\":\"2026-12-20T10:05:50Z\",\"kind\":\"usage\",\"writer\":\"queen\",\"role\":\"inspector\",\"bee\":\"a05\",\"cell\":\"C2\",\"attempt\":1,\"tokens\":8000,\"tool_uses\":4,\"duration\":45}"
  w "$L" "{\"run\":$R,\"t\":\"2026-12-20T10:05:52Z\",\"kind\":\"capped\",\"writer\":\"queen\",\"cell\":\"C2\",\"attempt\":1,\"commit\":\"def5678\"}"
  w "$L" "{\"run\":$R,\"t\":\"2026-12-20T10:05:53Z\",\"kind\":\"reused\",\"writer\":\"queen\",\"names\":\"build,test\",\"from\":\"C2\"}"
  w "$L" "{\"run\":$R,\"t\":\"2026-12-20T10:06:40Z\",\"kind\":\"usage\",\"writer\":\"queen\",\"role\":\"inspector\",\"bee\":\"a06\",\"tokens\":12000,\"tool_uses\":6,\"duration\":45}"
  w "$L" "{\"run\":$R,\"t\":\"2026-12-20T10:07:20Z\",\"kind\":\"usage\",\"writer\":\"queen\",\"role\":\"grader\",\"bee\":\"a07\",\"tokens\":7000,\"tool_uses\":3,\"duration\":38}"
  w "$L" "{\"run\":$R,\"t\":\"2026-12-20T10:07:21Z\",\"kind\":\"graded\",\"writer\":\"queen\",\"risk\":\"LOW\",\"reason\":\"small change\"}"
  w "$L" "{\"run\":$R,\"t\":\"2026-12-20T10:07:25Z\",\"kind\":\"flight\",\"writer\":\"queen\",\"phase\":\"end\",\"result\":\"finished\"}"
}

# ---------------------------------------------------------------------------
begin "a golden clean run: header, lanes, nodes, edges"
F=$(new_flight p1 CALC-1)
golden_run "$F/waggle.jsonl" 1
OUT=$(analyse "$T/p1" CALC-1); RC=$?
expect_eq "$RC" 0 "exit status"
expect_eq "$OUT" "$F/flight-analysis.html" "the command prints the page path"
P=$F/flight-analysis.html
[ -f "$P" ] || fail "page was not written"
PAGE=$(cat "$P")
expect_has "$PAGE" 'data-fact="flower">CALC-1<' "header flower"
expect_has "$PAGE" 'data-fact="run">1<' "header run"
expect_has "$PAGE" '>finished<' "header outcome"
expect_has "$PAGE" 'data-fact="started">2026-12-20 10:00:00Z<' "header start"
expect_has "$PAGE" 'data-fact="time">7m 25s<' "header wall time"
expect_has "$PAGE" 'data-fact="tokens">109000<' "header tokens"
expect_lacks "$PAGE" 'data-banner' "a clean run has no banner"
for lane in Flight C1 C2; do
  expect_has "$PAGE" "data-lane=\"$lane\"><rect" "lane $lane"
done
expect_eq "$(grep -c 'class="lane"' "$P")" 3 "lane count"
expect_eq "$(grep -c '^<a href' "$P")" 12 "node count"
expect_eq "$(grep -c 'data-edge=' "$P")" 11 "edge count"
S=$(node "$P" scout "" ""); W1=$(node "$P" worker C1 1); W2=$(node "$P" worker C2 1)
R1=$(kindnode "$P" receipt C1 1); R2=$(kindnode "$P" receipt C2 1)
I1=$(node "$P" inspector C1 1); I2=$(node "$P" inspector C2 1)
P1=$(kindnode "$P" cap C1 1); P2=$(kindnode "$P" cap C2 1)
U=$(kindnode "$P" reuse "" ""); HI=$(node "$P" inspector "" ""); GR=$(node "$P" grader "" "")
for id in "$S" "$W1" "$W2" "$R1" "$R2" "$I1" "$I2" "$P1" "$P2" "$U" "$HI" "$GR"; do
  [ -n "$id" ] || fail "a node was not found"
done
expect_eq "$(edge_file "$P" "$S" "$W1")" "C1.md" "scout to C1 worker"
expect_eq "$(edge_file "$P" "$S" "$W2")" "C2.md" "scout to C2 worker"
expect_eq "$(edge_file "$P" "$W1" "$R1")" "C1.a1.worker.receipt" "worker to receipt check"
expect_eq "$(edge_file "$P" "$R1" "$I1")" "C1.guard.md" "receipt check to inspector"
expect_eq "$(edge_file "$P" "$I1" "$P1")" "C1.inspection.md" "inspector to cap"
expect_eq "$(edge_file "$P" "$W2" "$R2")" "C2.a1.worker.receipt" "C2 worker to receipt check"
expect_eq "$(edge_file "$P" "$I2" "$P2")" "C2.inspection.md" "C2 inspector to cap"
expect_eq "$(edge_file "$P" "$P2" "$U")" "C2.a1.worker.receipt" "last cap to harvest reuse"
expect_eq "$(edge_file "$P" "$U" "$HI")" "C2.a1.worker.receipt" "harvest reuse to harvest inspector"
expect_eq "$(edge_file "$P" "$HI" "$GR")" "comb.md" "harvest inspector to grader"
expect_lacks "$PAGE" 'class="edge unknown"' "no unknown links"
expect_lacks "$PAGE" 'class="edge loop"' "no loops"
# lanes of nodes
expect_eq "$(attr_of "$P" "$W1" data-lane)" C1 "C1 worker lane"
expect_eq "$(attr_of "$P" "$P2" data-lane)" C2 "C2 cap lane"
expect_eq "$(attr_of "$P" "$S" data-lane)" Flight "scout lane"
expect_eq "$(attr_of "$P" "$GR" data-lane)" Flight "grader lane"
# time runs left to right: C2 starts after C1 is capped, columns grow along the flow
[ "$(attr_of "$P" "$W2" data-col)" -gt "$(attr_of "$P" "$P1" data-col)" ] || fail "C2 worker is not right of the C1 cap"
[ "$(attr_of "$P" "$GR" data-col)" -gt "$(attr_of "$P" "$HI" data-col)" ] || fail "grader is not right of the harvest inspector"
# every node has at least one edge
for id in "$S" "$W1" "$W2" "$R1" "$R2" "$I1" "$I2" "$P1" "$P2" "$U" "$HI" "$GR"; do
  grep -q -F -e "data-from=\"$id\"" -e "data-to=\"$id\"" "$P" || fail "node $id has no edge"
done
# click details and the grade
expect_has "$PAGE" 'id="d-'"$W1"'"' "details for a node"
expect_has "$PAGE" 'RISK: LOW' "grade shown on the grader"
expect_has "$PAGE" 'abc1234' "cap commit in its details"
expect_has "$PAGE" 'build,test' "reused guards in their details"

# ---------------------------------------------------------------------------
begin "the page has no external script, font, stylesheet or network call"
for needle in '<script' '<link' '@import' 'src=' 'fetch(' 'XMLHttpRequest' 'url(http'; do
  expect_lacks "$PAGE" "$needle" "page must not hold $needle"
done
URLS=$(grep -o 'https\?://[^"'"'"' )<]*' "$P" | sort -u)
expect_eq "$URLS" "http://www.w3.org/2000/svg" "the only URL is the SVG namespace"
expect_has "$PAGE" 'prefers-color-scheme: dark' "dark theme"
expect_has "$PAGE" '--bg:' "light theme tokens"

# ---------------------------------------------------------------------------
begin "--run picks a run, the newest run is the default, an unknown run fails"
F=$(new_flight p2 CALC-1)
golden_run "$F/waggle.jsonl" 1
w "$F/waggle.jsonl" '{"run":2,"t":"2026-12-21T09:00:00Z","kind":"flight","writer":"queen","flower":"CALC-1","phase":"start","swarm":1,"guards":"yes"}'
w "$F/waggle.jsonl" '{"run":2,"t":"2026-12-21T09:00:30Z","kind":"usage","writer":"queen","role":"scout","bee":"b01","tokens":1000,"duration":30}'
analyse "$T/p2" CALC-1 > /dev/null
expect_has "$(cat "$F/flight-analysis.html")" 'data-fact="run">2<' "newest run by default"
expect_has "$(cat "$F/flight-analysis.html")" 'did not finish' "run 2 never ended"
expect_eq "$(grep -c '^<a href' "$F/flight-analysis.html")" 1 "run 2 holds only its own bee runs"
analyse "$T/p2" CALC-1 --run 1 > /dev/null
expect_has "$(cat "$F/flight-analysis.html")" 'data-fact="run">1<' "--run 1"
expect_has "$(cat "$F/flight-analysis.html")" '>finished<' "run 1 finished"
expect_eq "$(grep -c '^<a href' "$F/flight-analysis.html")" 12 "run 1 holds its own bee runs"
ERR=$(analyse "$T/p2" CALC-1 --run 9 2>&1); RC=$?
expect_eq "$RC" 2 "unknown run exit"
expect_has "$ERR" "run 9 is not in" "unknown run message"
ERR=$(analyse "$T/p2" CALC-1 --run x 2>&1); RC=$?
expect_eq "$RC" 2 "bad run exit"
ERR=$(analyse "$T/p2" NOPE 2>&1); RC=$?
expect_eq "$RC" 2 "unknown flower exit"
expect_has "$ERR" "no flight folder for 'NOPE'" "unknown flower message"

# ---------------------------------------------------------------------------
begin "with no flower the newest flight is used"
mkdir -p "$T/p3"
FA=$(new_flight p3 OLD-1); FB=$(new_flight p3 NEW-2)
golden_run "$FA/waggle.jsonl" 1
golden_run "$FB/waggle.jsonl" 1
touch -t 202612010000 "$FA/waggle.jsonl"
touch -t 202612150000 "$FB/waggle.jsonl"
OUT=$(analyse "$T/p3")
expect_eq "$OUT" "$FB/flight-analysis.html" "newest flight by log time"
touch -t 202612200000 "$FA/waggle.jsonl"
OUT=$(analyse "$T/p3")
expect_eq "$OUT" "$FA/flight-analysis.html" "the newest flight changes with the log"
mkdir -p "$T/p4/.beehive/flights/EMPTY-1"
ERR=$(analyse "$T/p4" 2>&1); RC=$?
expect_eq "$RC" 2 "no flight with a log"
expect_has "$ERR" "no flight with a waggle log" "no flight message"

# ---------------------------------------------------------------------------
begin "hook facts join the bee run: model, effort, milestones, sentences, no report"
F=$(new_flight p5 HOOK-1)
L=$F/waggle.jsonl
w "$L" '{"run":1,"t":"2026-12-20T10:00:00Z","kind":"flight","writer":"queen","flower":"HOOK-1","phase":"start"}'
w "$L" '{"run":1,"t":"2026-12-20T10:00:05Z","kind":"sent","writer":"hook","role":"scout","bee":"s1","model":"opus","effort":"high"}'
w "$L" '{"run":1,"t":"2026-12-20T10:00:20Z","kind":"said","writer":"bee","bee":"s1","text":"I will read <b>the</b> code & plan"}'
w "$L" '{"run":1,"t":"2026-12-20T10:00:30Z","kind":"step","writer":"hook","bee":"s1","what":"read","count":4}'
w "$L" '{"run":1,"t":"2026-12-20T10:01:00Z","kind":"reported","writer":"hook","bee":"s1","role":"scout","verdict":"COMB: OK","summary":"2 cells","duration":55}'
w "$L" '{"run":1,"t":"2026-12-20T10:01:02Z","kind":"usage","writer":"queen","role":"scout","bee":"s1","tokens":5000,"tool_uses":7,"duration":57}'
w "$L" '{"run":1,"t":"2026-12-20T10:01:10Z","kind":"sent","writer":"hook","role":"worker","cell":"C1","attempt":1,"bee":"w1","model":"haiku","effort":"medium","royal_jelly":"false"}'
analyse "$T/p5" HOOK-1 > /dev/null
P=$F/flight-analysis.html; PAGE=$(cat "$P")
expect_eq "$(grep -c '^<a href' "$P")" 2 "two bee runs, each once"
S=$(node "$P" scout "" ""); W=$(node "$P" worker C1 1)
SDET=$(sed -n "/id=\"d-$S\"/,/<\/section>/p" "$P")
expect_has "$SDET" "opus" "scout model"
expect_has "$SDET" "high" "scout effort"
expect_has "$SDET" "COMB: OK" "scout verdict"
expect_has "$SDET" "read 4" "milestone"
expect_has "$SDET" "I will read &lt;b&gt;the&lt;/b&gt; code &amp; plan" "sentence is escaped"
expect_lacks "$PAGE" "<b>the</b>" "no raw markup from the log"
expect_has "$PAGE" 'no report' "a bee that never reported"
expect_has "$PAGE" 'data-banner="missing"' "banner for missing events"
has_edge "$P" "$S" "$W" || fail "scout to worker edge"

# ---------------------------------------------------------------------------
begin "a sting is an edge to the next attempt's worker, named by the sting file"
F=$(new_flight p6 RETRY-1)
L=$F/waggle.jsonl
w "$L" '{"run":1,"t":"2026-12-20T10:00:00Z","kind":"flight","writer":"queen","flower":"RETRY-1","phase":"start"}'
w "$L" '{"run":1,"t":"2026-12-20T10:00:30Z","kind":"usage","writer":"queen","role":"scout","bee":"s1","duration":30}'
w "$L" '{"run":1,"t":"2026-12-20T10:02:00Z","kind":"usage","writer":"queen","role":"worker","bee":"w1","cell":"C1","attempt":1,"duration":60}'
w "$L" '{"run":1,"t":"2026-12-20T10:02:01Z","kind":"receipt","writer":"queen","cell":"C1","attempt":1,"verdict":"MATCH PASS"}'
w "$L" '{"run":1,"t":"2026-12-20T10:02:40Z","kind":"usage","writer":"queen","role":"inspector","bee":"i1","cell":"C1","attempt":1,"duration":38}'
w "$L" '{"run":1,"t":"2026-12-20T10:02:41Z","kind":"stung","writer":"queen","cell":"C1","attempt":1,"by":"inspector","reason":"missing docstring","next":2}'
w "$L" '{"run":1,"t":"2026-12-20T10:03:50Z","kind":"usage","writer":"queen","role":"worker","bee":"w2","cell":"C1","attempt":2,"duration":65}'
w "$L" '{"run":1,"t":"2026-12-20T10:03:51Z","kind":"receipt","writer":"queen","cell":"C1","attempt":2,"verdict":"MATCH FAIL"}'
w "$L" '{"run":1,"t":"2026-12-20T10:03:52Z","kind":"stung","writer":"queen","cell":"C1","attempt":2,"by":"guard","guard":"test","exit":1,"reason":"1 test failed","next":3}'
w "$L" '{"run":1,"t":"2026-12-20T10:05:00Z","kind":"usage","writer":"queen","role":"worker","bee":"w3","cell":"C1","attempt":3,"duration":60}'
analyse "$T/p6" RETRY-1 > /dev/null
P=$F/flight-analysis.html; PAGE=$(cat "$P")
W1=$(node "$P" worker C1 1); W2=$(node "$P" worker C1 2); W3=$(node "$P" worker C1 3)
I1=$(node "$P" inspector C1 1); R2=$(kindnode "$P" receipt C1 2)
expect_eq "$(edge_file "$P" "$I1" "$W2")" "C1.sting.md" "inspector sting to attempt 2"
expect_eq "$(edge_file "$P" "$R2" "$W3")" "C1.sting.md" "failed receipt sting to attempt 3"
expect_has "$PAGE" 'sting by inspector: missing docstring' "inspector reason on the loop"
expect_has "$PAGE" 'sting by guard: test exit 1: 1 test failed' "guard and exit code on the loop"
expect_eq "$(grep -c 'class="edge loop"' "$P")" 2 "two loops"
expect_lacks "$PAGE" 'class="edge unknown"' "no unknown links"
expect_has "$(sed -n "s/.*data-node=\"$I1\".*/&/p" "$P")" 'data-role="inspector"' "inspector node"
expect_has "$PAGE" '>STING<' "inspector sting verdict"
[ "$(attr_of "$P" "$W3" data-col)" -gt "$(attr_of "$P" "$W2" data-col)" ] || fail "attempts run left to right"

# ---------------------------------------------------------------------------
begin "a node with no known link is joined by a dashed edge and counted in a banner"
F=$(new_flight p7 GAP-1)
L=$F/waggle.jsonl
w "$L" '{"run":1,"t":"2026-12-20T10:00:00Z","kind":"flight","writer":"queen","flower":"GAP-1","phase":"start"}'
w "$L" '{"run":1,"t":"2026-12-20T10:00:30Z","kind":"usage","writer":"queen","role":"scout","bee":"s1","duration":30}'
w "$L" '{"run":1,"t":"2026-12-20T10:02:00Z","kind":"usage","writer":"queen","role":"worker","bee":"w1","cell":"C1","attempt":1,"duration":60}'
w "$L" '{"run":1,"t":"2026-12-20T10:03:30Z","kind":"usage","writer":"queen","role":"worker","bee":"w2","cell":"C1","attempt":2,"duration":60}'
analyse "$T/p7" GAP-1 > /dev/null
P=$F/flight-analysis.html; PAGE=$(cat "$P")
expect_eq "$(grep -c 'class="edge unknown"' "$P")" 1 "one dashed edge"
expect_has "$PAGE" 'unknown link' "dashed edge label"
expect_has "$PAGE" '1 event missing or unknown' "banner counts it"
expect_has "$PAGE" 'did not finish' "no end waggle reads as did not finish"
W1=$(node "$P" worker C1 1); W2=$(node "$P" worker C1 2)
has_edge "$P" "$W1" "$W2" || fail "dashed edge joins attempt 1 and 2"

# ---------------------------------------------------------------------------
begin "a swarm draws cells that ran at once in parallel lanes"
F=$(new_flight p8 SWARM-1)
L=$F/waggle.jsonl
w "$L" '{"run":1,"t":"2026-12-20T10:00:00Z","kind":"flight","writer":"queen","flower":"SWARM-1","phase":"start","swarm":2}'
w "$L" '{"run":1,"t":"2026-12-20T10:00:30Z","kind":"usage","writer":"queen","role":"scout","bee":"s1","duration":30}'
w "$L" '{"run":1,"t":"2026-12-20T10:02:00Z","kind":"usage","writer":"queen","role":"worker","bee":"w1","cell":"C1","attempt":1,"duration":80}'
w "$L" '{"run":1,"t":"2026-12-20T10:02:05Z","kind":"usage","writer":"queen","role":"worker","bee":"w2","cell":"C2","attempt":1,"duration":85}'
analyse "$T/p8" SWARM-1 > /dev/null
P=$F/flight-analysis.html
W1=$(node "$P" worker C1 1); W2=$(node "$P" worker C2 1)
expect_eq "$(attr_of "$P" "$W1" data-col)" "$(attr_of "$P" "$W2" data-col)" "parallel cells share a column"
[ "$(attr_of "$P" "$W1" data-lane)" != "$(attr_of "$P" "$W2" data-lane)" ] || fail "parallel cells need their own lanes"

# ---------------------------------------------------------------------------
begin "retries with royal jelly: loops with reasons, royal jelly marked, totals match the log"
F=$(new_flight p9 JELLY-1)
L=$F/waggle.jsonl
w "$L" '{"run":1,"t":"2026-12-20T10:00:00Z","kind":"flight","writer":"queen","flower":"JELLY-1","phase":"start","swarm":1}'
w "$L" '{"run":1,"t":"2026-12-20T10:00:30Z","kind":"usage","writer":"queen","role":"scout","bee":"s1","tokens":1000,"duration":30}'
w "$L" '{"run":1,"t":"2026-12-20T10:02:00Z","kind":"usage","writer":"queen","role":"worker","bee":"w1","cell":"C1","attempt":1,"tokens":2000,"duration":60}'
w "$L" '{"run":1,"t":"2026-12-20T10:02:01Z","kind":"receipt","writer":"queen","cell":"C1","attempt":1,"verdict":"MATCH FAIL"}'
w "$L" '{"run":1,"t":"2026-12-20T10:02:02Z","kind":"stung","writer":"queen","cell":"C1","attempt":1,"by":"guard","guard":"test","exit":1,"reason":"1 test failed","next":2}'
w "$L" '{"run":1,"t":"2026-12-20T10:03:00Z","kind":"usage","writer":"queen","role":"worker","bee":"w2","cell":"C1","attempt":2,"tokens":3000,"duration":55}'
w "$L" '{"run":1,"t":"2026-12-20T10:03:01Z","kind":"receipt","writer":"queen","cell":"C1","attempt":2,"verdict":"MATCH PASS"}'
w "$L" '{"run":1,"t":"2026-12-20T10:03:40Z","kind":"usage","writer":"queen","role":"inspector","bee":"i2","cell":"C1","attempt":2,"tokens":500,"duration":35}'
w "$L" '{"run":1,"t":"2026-12-20T10:03:41Z","kind":"stung","writer":"queen","cell":"C1","attempt":2,"by":"inspector","reason":"no test for the error path","next":3}'
w "$L" '{"run":1,"t":"2026-12-20T10:05:00Z","kind":"usage","writer":"queen","role":"worker","bee":"w3","cell":"C1","attempt":3,"tokens":4000,"duration":70,"royal_jelly":"yes"}'
w "$L" '{"run":1,"t":"2026-12-20T10:05:01Z","kind":"receipt","writer":"queen","cell":"C1","attempt":3,"verdict":"MATCH PASS"}'
w "$L" '{"run":1,"t":"2026-12-20T10:05:40Z","kind":"usage","writer":"queen","role":"inspector","bee":"i3","cell":"C1","attempt":3,"tokens":600,"duration":35}'
w "$L" '{"run":1,"t":"2026-12-20T10:05:41Z","kind":"capped","writer":"queen","cell":"C1","attempt":3,"commit":"aaa1111"}'
w "$L" '{"run":1,"t":"2026-12-20T10:06:00Z","kind":"flight","writer":"queen","phase":"end","result":"finished"}'
analyse "$T/p9" JELLY-1 > /dev/null
P=$F/flight-analysis.html; PAGE=$(cat "$P")
W1=$(node "$P" worker C1 1); W2=$(node "$P" worker C1 2); W3=$(node "$P" worker C1 3)
R1=$(kindnode "$P" receipt C1 1); I2=$(node "$P" inspector C1 2); I3=$(node "$P" inspector C1 3); P3=$(kindnode "$P" cap C1 3)
expect_eq "$(edge_file "$P" "$R1" "$W2")" "C1.sting.md" "guard sting loop to attempt 2"
expect_eq "$(edge_file "$P" "$I2" "$W3")" "C1.sting.md" "inspector sting loop to attempt 3"
expect_has "$PAGE" 'sting by guard: test exit 1: 1 test failed' "guard name and exit code on the loop"
expect_has "$PAGE" 'sting by inspector: no test for the error path' "inspector reason on the loop"
expect_has "$PAGE" '(royal jelly)' "royal jelly attempt marked"
expect_eq "$(grep -c 'node bee worker royal' "$P")" 1 "only attempt 3 is royal jelly"
expect_has "$(grep -F "data-node=\"$W3\"" "$P" | grep '^<a href')" ' royal' "attempt 3 carries the royal class"
expect_lacks "$(grep -F "data-node=\"$W2\"" "$P" | grep '^<a href')" ' royal' "attempt 2 is not royal jelly"
expect_has "$PAGE" 'data-fact="attempts">3<' "attempt total"
expect_has "$PAGE" 'data-fact="stings">2: guard test 1, inspector 1<' "stings by guard and inspector"
expect_has "$PAGE" 'data-fact="royal">1<' "royal jelly count"
expect_has "$PAGE" 'data-fact="tokens">11100<' "token total matches the log"
expect_has "$PAGE" 'data-fact="time">6m 00s<' "wall time matches the log"
expect_lacks "$PAGE" 'data-banner' "a complete retry run has no banner"
expect_has "$(sed -n "/id=\"d-$W3\"/,/<\/section>/p" "$P")" 'Royal jelly' "royal jelly in the node details"

# ---------------------------------------------------------------------------
begin "a cherry-pick conflict redo loops back to the next attempt, naming the clashing cell and files"
F=$(new_flight p10 CONF-1)
L=$F/waggle.jsonl
w "$L" '{"run":1,"t":"2026-12-20T10:00:00Z","kind":"flight","writer":"queen","flower":"CONF-1","phase":"start","swarm":2}'
w "$L" '{"run":1,"t":"2026-12-20T10:00:30Z","kind":"usage","writer":"queen","role":"scout","bee":"s1","duration":30}'
w "$L" '{"run":1,"t":"2026-12-20T10:02:00Z","kind":"usage","writer":"queen","role":"worker","bee":"w1","cell":"C1","attempt":1,"duration":80}'
w "$L" '{"run":1,"t":"2026-12-20T10:02:05Z","kind":"usage","writer":"queen","role":"worker","bee":"w2","cell":"C2","attempt":1,"duration":85}'
w "$L" '{"run":1,"t":"2026-12-20T10:03:00Z","kind":"usage","writer":"queen","role":"inspector","bee":"i1","cell":"C1","attempt":1,"duration":50}'
w "$L" '{"run":1,"t":"2026-12-20T10:03:01Z","kind":"capped","writer":"queen","cell":"C1","attempt":1,"commit":"c1c1c1c"}'
w "$L" '{"run":1,"t":"2026-12-20T10:03:05Z","kind":"usage","writer":"queen","role":"inspector","bee":"i2","cell":"C2","attempt":1,"duration":50}'
w "$L" '{"run":1,"t":"2026-12-20T10:03:06Z","kind":"capped","writer":"queen","cell":"C2","attempt":1,"commit":"c2c2c2c"}'
w "$L" '{"run":1,"t":"2026-12-20T10:03:07Z","kind":"redone","writer":"queen","cell":"C2","attempt":1,"with":"C1","files":"calc.py,test_calc.py"}'
w "$L" '{"run":1,"t":"2026-12-20T10:05:00Z","kind":"usage","writer":"queen","role":"worker","bee":"w3","cell":"C2","attempt":2,"duration":70}'
analyse "$T/p10" CONF-1 > /dev/null
P=$F/flight-analysis.html; PAGE=$(cat "$P")
P21=$(kindnode "$P" cap C2 1); W22=$(node "$P" worker C2 2)
expect_eq "$(edge_file "$P" "$P21" "$W22")" "C2.sting.md" "conflict loop from the clashing cap to the redo worker"
expect_has "$PAGE" 'cherry-pick conflict with C1: calc.py,test_calc.py' "conflict loop names the cell and files"
expect_has "$(grep -F "data-from=\"$P21\" data-to=\"$W22\"" "$P")" 'class="edge loop' "conflict redo is a loop"
expect_has "$PAGE" 'data-fact="redone">1<' "conflict count in the totals"
expect_has "$PAGE" 'data-fact="swarm">2<' "swarm size in the header"
expect_lacks "$PAGE" 'class="edge unknown"' "no unknown links"

# ---------------------------------------------------------------------------
begin "a dead cell and a cell that never started are marked, the run reads as failed"
F=$(new_flight p11 DEAD-1)
L=$F/waggle.jsonl
mkdir -p "$F/cells"; : > "$F/cells/C1.md"; : > "$F/cells/C2.md"; : > "$F/cells/C1.guard.md"; : > "$F/cells/C1.sting.md"
w "$L" '{"run":1,"t":"2026-12-20T10:00:00Z","kind":"flight","writer":"queen","flower":"DEAD-1","phase":"start"}'
w "$L" '{"run":1,"t":"2026-12-20T10:00:30Z","kind":"usage","writer":"queen","role":"scout","bee":"s1","duration":30}'
w "$L" '{"run":1,"t":"2026-12-20T10:02:00Z","kind":"usage","writer":"queen","role":"worker","bee":"w1","cell":"C1","attempt":1,"duration":60}'
w "$L" '{"run":1,"t":"2026-12-20T10:02:01Z","kind":"receipt","writer":"queen","cell":"C1","attempt":1,"verdict":"MATCH FAIL"}'
w "$L" '{"run":1,"t":"2026-12-20T10:02:02Z","kind":"stung","writer":"queen","cell":"C1","attempt":1,"by":"guard","guard":"test","exit":1,"reason":"fail","next":2}'
w "$L" '{"run":1,"t":"2026-12-20T10:03:00Z","kind":"usage","writer":"queen","role":"worker","bee":"w2","cell":"C1","attempt":2,"duration":60}'
w "$L" '{"run":1,"t":"2026-12-20T10:03:01Z","kind":"receipt","writer":"queen","cell":"C1","attempt":2,"verdict":"MATCH FAIL"}'
w "$L" '{"run":1,"t":"2026-12-20T10:03:02Z","kind":"stung","writer":"queen","cell":"C1","attempt":2,"by":"guard","guard":"test","exit":1,"reason":"fail","next":3}'
w "$L" '{"run":1,"t":"2026-12-20T10:04:00Z","kind":"usage","writer":"queen","role":"worker","bee":"w3","cell":"C1","attempt":3,"duration":60}'
w "$L" '{"run":1,"t":"2026-12-20T10:04:01Z","kind":"receipt","writer":"queen","cell":"C1","attempt":3,"verdict":"MATCH FAIL"}'
w "$L" '{"run":1,"t":"2026-12-20T10:04:02Z","kind":"stung","writer":"queen","cell":"C1","attempt":3,"by":"guard","guard":"test","exit":1,"reason":"fail","next":4}'
w "$L" '{"run":1,"t":"2026-12-20T10:04:03Z","kind":"dead","writer":"queen","cell":"C1","attempt":3,"reason":"guard test exit 1"}'
w "$L" '{"run":1,"t":"2026-12-20T10:04:10Z","kind":"flight","writer":"queen","phase":"end","result":"failed"}'
analyse "$T/p11" DEAD-1 > /dev/null
P=$F/flight-analysis.html; PAGE=$(cat "$P")
RD=$(kindnode "$P" receipt C1 3); DD=$(kindnode "$P" dead C1 3); NS=$(grep -F 'data-kind="notstarted"' "$P" | grep '^<a href' | sed -n 's/.*data-node="\(n[0-9]*\)".*/\1/p' | head -n 1)
[ -n "$DD" ] || fail "no dead cell node"
[ -n "$NS" ] || fail "no never-started node"
has_edge "$P" "$RD" "$DD" || fail "the dead cell is joined to its last attempt"
expect_has "$PAGE" 'dead: guard test exit 1' "the dead reason is on the edge"
expect_eq "$(attr_of "$P" "$NS" data-cell)" C2 "never-started cell"
expect_eq "$(attr_of "$P" "$NS" data-lane)" C2 "never-started cell has a lane"
expect_has "$PAGE" 'never started' "never-started mark"
expect_has "$PAGE" '>failed<' "failed outcome"
expect_has "$PAGE" 'data-fact="dead">1<' "dead cell total"
expect_has "$PAGE" 'data-fact="notstarted">1<' "never-started total"
expect_has "$PAGE" 'data-fact="stings">3: guard test 3<' "three guard stings"
expect_eq "$(grep -c 'class="edge unknown"' "$P")" 0 "a never-started cell is not an unknown link"
expect_lacks "$PAGE" 'data-banner' "nothing is missing"
expect_eq "$(grep -c 'data-kind="notstarted"' "$P")" 1 "the sting and guard files are not cells"

# ---------------------------------------------------------------------------
begin "an older run does not use today's cell files to mark never-started cells"
F=$(new_flight p12 OLD-2)
mkdir -p "$F/cells"; : > "$F/cells/C1.md"; : > "$F/cells/C2.md"
golden_run "$F/waggle.jsonl" 1
w "$F/waggle.jsonl" '{"run":2,"t":"2026-12-21T09:00:00Z","kind":"flight","writer":"queen","flower":"OLD-2","phase":"start"}'
analyse "$T/p12" OLD-2 --run 1 > /dev/null
expect_lacks "$(cat "$F/flight-analysis.html")" 'notstarted' "an older run is read from its own log"
analyse "$T/p12" OLD-2 > /dev/null
expect_eq "$(grep -c 'data-kind="notstarted"' "$F/flight-analysis.html")" 2 "the newest run marks both cells never started"

# ---------------------------------------------------------------------------
echo
if [ "$FAILS" -eq 0 ]; then
  echo "flight analysis: $CASES cases passed"
  exit 0
fi
echo "flight analysis: $FAILS failed checks in $CASES cases"
exit 1
