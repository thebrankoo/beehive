#!/bin/sh
# Beehive flight analysis. Fills one self-contained HTML page from the waggle log
# of one flight run. No model call, no network, needs only a POSIX sh and awk.
#
# Usage:
#   flight-analysis.sh [flower id or flight folder] [--run <n>]
#       Writes <flight folder>/flight-analysis.html (overwriting the previous one)
#       and prints its path. With no flower it takes the newest flight folder that
#       has a waggle log. With no --run it takes the newest run of the log.
#       A flower id is looked up in .beehive/flights/ of $CLAUDE_PROJECT_DIR (or the
#       current folder).
#
# What the page holds (see the awk program for the exact rules):
# - Header: flower, run, outcome, start time, wall time, tokens.
# - One lane per cell, time running left to right, and a top lane for the flight
#   (scout, harvest guard bee and inspector, harvest reuse, grader).
# - A node for every bee run (role, model, effort, time, tokens, verdict) and for
#   the Queen's steps (receipt check, cap, harvest reuse).
# - Edges come from fixed rules per role and cell, never from prompts, and are
#   named by the file one bee handed on. A sting is an edge to the next attempt's
#   worker, named by the sting file and labelled with the reason. A node with no
#   link gets a dashed edge and the page says how many links are unknown.
# - Retries: a sting loops to the next attempt, labelled with its reason (guard name
#   and exit code, or the inspector's reason). A cherry-pick conflict loops from the
#   clashing cap to the redo worker and names the other cell and the files. A worker
#   on royal jelly is marked. A dead cell ends in a dead node. A cell with a cell file
#   and no waggle in the newest run is marked never started.
# - Totals in the header: tokens, wall time, attempts, stings by guard and inspector,
#   royal jelly, conflict redos, dead and never-started cells, swarm size.
# - Missing data never fails the command and nothing is guessed: a banner counts the
#   missing events, a bee with no report says "no report", a run with no end reads
#   "did not finish".
# - Click a node for its milestones and sentences (CSS :target, no script).

set -u

die() { echo "flight-analysis: $*" >&2; exit 2; }

here=$(cd "$(dirname "$0")" && pwd)
template=$here/TEMPLATE.html
[ -f "$template" ] || die "missing template $template"

target= want=
while [ $# -gt 0 ]; do
  case $1 in
    --run) [ $# -ge 2 ] || die "--run needs a number"; want=$2; shift ;;
    -*) die "unknown option $1" ;;
    *) [ -z "$target" ] || die "usage: flight-analysis.sh [flower] [--run <n>]"; target=$1 ;;
  esac
  shift
done
case $want in
  *[!0-9]*) die "--run needs a number" ;;
esac

base=${CLAUDE_PROJECT_DIR:-$(pwd)}/.beehive/flights
if [ -z "$target" ]; then
  newest=$(ls -t "$base"/*/waggle.jsonl 2>/dev/null | head -n 1)
  [ -n "$newest" ] || die "no flight with a waggle log in $base"
  target=$(dirname "$newest")
elif [ -d "$target" ]; then
  :
elif [ -d "$base/$target" ]; then
  target=$base/$target
else
  die "no flight folder for '$target'"
fi
log=$target/waggle.jsonl
[ -f "$log" ] || die "no waggle log at $log"
flower=$(basename "$target")

if [ -z "$want" ]; then
  want=$(sed -n 's/^{"run":\([0-9][0-9]*\),.*/\1/p' "$log" | sort -n | tail -n 1)
  [ -n "$want" ] || die "the waggle log at $log has no runs"
fi
grep -q -F "{\"run\":$want," "$log" || die "run $want is not in $log"

work=$(mktemp -d "${TMPDIR:-/tmp}/flight-analysis.XXXXXX") || die "cannot make a temp folder"
trap 'rm -rf "$work"' EXIT INT TERM

# Cells that have a cell file but no waggle in this run never started. The cell files
# are those of the newest flight run, so an older run reads only its own log.
newest=$(sed -n 's/^{"run":\([0-9][0-9]*\),.*/\1/p' "$log" | sort -n | tail -n 1)
allcells=
if [ "$want" = "$newest" ]; then
  for f in $(ls "$target"/cells 2>/dev/null | grep '^C[0-9][0-9]*\.md$'); do
    b=${f%.md}
    allcells="$allcells $b"
  done
fi

grep -F "{\"run\":$want," "$log" | awk -v want="$want" -v flower="$flower" -v out="$work" -v allcells="$allcells" '
function esc(s) {
  gsub(/&/, "\\&amp;", s); gsub(/</, "\\&lt;", s); gsub(/>/, "\\&gt;", s); gsub(/"/, "\\&quot;", s)
  return s
}
function cut(s, n) { if (length(s) > n) return substr(s, 1, n - 1) "..."; return s }
function epoch(ts,   y, m, d, H, M, S, yy, era, yoe, mm, doy, doe) {
  if (ts !~ /^[0-9][0-9][0-9][0-9]-/) return 0
  y = substr(ts, 1, 4) + 0; m = substr(ts, 6, 2) + 0; d = substr(ts, 9, 2) + 0
  H = substr(ts, 12, 2) + 0; M = substr(ts, 15, 2) + 0; S = substr(ts, 18, 2) + 0
  yy = (m <= 2) ? y - 1 : y
  era = int(yy / 400); yoe = yy - era * 400
  mm = (m > 2) ? m - 3 : m + 9
  doy = int((153 * mm + 2) / 5) + d - 1
  doe = yoe * 365 + int(yoe / 4) - int(yoe / 100) + doy
  return (era * 146097 + doe - 719468) * 86400 + H * 3600 + M * 60 + S
}
function fmt_dur(sec,   m, s) {
  sec = sec + 0
  if (sec < 60) return sec "s"
  m = int(sec / 60); s = sec - m * 60
  return m "m " (s < 10 ? "0" : "") s "s"
}
function fmt_tok(n) { n = n + 0; if (n >= 1000) return int(n / 1000 + 0.5) "k"; return n "" }
function cellnum(c) { sub(/^C/, "", c); return c + 0 }
function parse(line,    i, len, key, j, val, c) {
  split("", v)
  sub(/^\{/, "", line); sub(/\}$/, "", line)
  i = 1; len = length(line)
  while (i <= len) {
    if (substr(line, i, 1) == ",") { i++; continue }
    j = index(substr(line, i + 1), "\"")
    key = substr(line, i + 1, j - 1)
    i = i + j + 2
    val = ""
    if (substr(line, i, 1) == "\"") {
      i++
      while (i <= len) {
        c = substr(line, i, 1)
        if (c == "\\") { val = val substr(line, i + 1, 1); i += 2 }
        else if (c == "\"") { i++; break }
        else { val = val c; i++ }
      }
    } else {
      while (i <= len && substr(line, i, 1) != ",") { val = val substr(line, i, 1); i++ }
    }
    v[key] = val
  }
}
function mk(kind, role, cell, att,   i) {
  i = ++nn
  nk[i] = kind; nrole[i] = role; ncell[i] = cell; natt[i] = att
  return i
}
# findbee: the bee node an event belongs to, made when there is none yet. A node
# takes each of sent, usage and reported once; a second one is a second bee run.
function findbee(ev, role, cell, att, bee,   i, key) {
  if (bee != "" && (bee in byid) && !seen[byid[bee], ev]) { seen[byid[bee], ev] = 1; return byid[bee] }
  key = role "|" cell "|" att
  for (i = nn; i >= 1; i--) {
    if (nk[i] != "bee" || seen[i, ev]) continue
    if (nrole[i] "|" ncell[i] "|" natt[i] != key) continue
    if (bee != "" && nbee[i] != "" && nbee[i] != bee) continue
    seen[i, ev] = 1
    if (bee != "") { nbee[i] = bee; byid[bee] = i }
    return i
  }
  i = mk("bee", role, cell, att)
  seen[i, ev] = 1
  if (bee != "") { nbee[i] = bee; byid[bee] = i }
  return i
}
function lookup(role, cell, att, bee,   i, key) {
  if (bee != "" && (bee in byid)) return byid[bee]
  if (role == "") return 0
  key = role "|" cell "|" att
  for (i = nn; i >= 1; i--)
    if (nk[i] == "bee" && nrole[i] "|" ncell[i] "|" natt[i] == key) return i
  return 0
}
function addedge(f, t, file, label, loop) {
  if (!f || !t || f == t) return
  ne++
  ef[ne] = f; et[ne] = t; efile[ne] = file; elabel[ne] = label; eloop[ne] = loop; edash[ne] = 0
  indeg[t]++; outdeg[f]++
}
function rolename(i) {
  if (nk[i] == "receipt") return "receipt check"
  if (nk[i] == "cap") return "cap"
  if (nk[i] == "reuse") return "harvest reuse"
  if (nk[i] == "dead") return "dead cell"
  if (nk[i] == "notstarted") return "never started"
  if (nrole[i] == "guard") return "guard bee"
  return nrole[i]
}
# lastnode: the last known node of one attempt of a cell (cap, inspector, guard bee, receipt, worker).
function lastnode(c, a) {
  if (PA[c, a]) return PA[c, a]
  if (I[c, a]) return I[c, a]
  if (G[c, a]) return G[c, a]
  if (R[c, a]) return R[c, a]
  return W[c, a] + 0
}
BEGIN { nn = 0; ne = 0; ns = 0; nr = 0; maxcol = 0 }
{
  parse($0)
  if (v["run"] + 0 != want + 0) next
  kind = v["kind"]; t = v["t"]; te = epoch(t)
  role = v["role"]; sub(/^.*bee-/, "", role)
  cell = v["cell"]; att = v["attempt"]; bee = v["bee"]
  if (te > 0 && (tmin == 0 || te < tmin)) { tmin = te; first_t = t }
  if (kind == "flight") {
    if (v["phase"] == "start") { fl_flower = v["flower"]; fl_swarm = v["swarm"]; fl_start = te; fl_start_t = t }
    else if (v["phase"] == "end") { fl_end = te; fl_result = v["result"] }
  } else if (kind == "sent") {
    i = findbee("sent", role, cell, att, bee)
    nmodel[i] = v["model"]; neffort[i] = v["effort"]; nroyal[i] = v["royal_jelly"]
    nstart[i] = te; hasstart[i] = 1; hassent[i] = 1
  } else if (kind == "usage") {
    i = findbee("usage", role, cell, att, bee)
    ntok[i] = v["tokens"]; ntools[i] = v["tool_uses"]; ndur[i] = v["duration"]
    if (v["royal_jelly"] != "") nroyal[i] = v["royal_jelly"]
    nend[i] = te; hasend[i] = 1; hasreport[i] = 1
  } else if (kind == "reported") {
    i = findbee("reported", role, cell, att, bee)
    nverdict[i] = v["verdict"]; nsum[i] = v["summary"]
    if (neffort[i] == "") neffort[i] = v["effort"]
    if (ndur[i] == "") ndur[i] = v["duration"]
    if (!hasend[i]) { nend[i] = te; hasend[i] = 1 }
    hasreport[i] = 1
  } else if (kind == "step" || kind == "said") {
    i = lookup(role, cell, att, bee)
    if (i) {
      if (kind == "step") {
        s = v["what"]
        if (v["count"] != "") s = s " " v["count"]
        if (v["path"] != "") s = s " " v["path"]
      } else s = v["text"]
      if (kind == "step") { nsteps[i]++; stepl[i, nsteps[i]] = substr(t, 12, 8) "  " s }
      else { nsaid[i]++; saidl[i, nsaid[i]] = substr(t, 12, 8) "  " s }
    }
  } else if (kind == "receipt") {
    i = mk("receipt", "receipt", cell, att)
    nverdict[i] = v["verdict"]; nsum[i] = v["reason"]
    nstart[i] = te; nend[i] = te; hasstart[i] = 1; hasend[i] = 1
  } else if (kind == "capped") {
    i = mk("cap", "cap", cell, att)
    nsum[i] = v["commit"]
    nstart[i] = te; nend[i] = te; hasstart[i] = 1; hasend[i] = 1
  } else if (kind == "reused") {
    i = mk("reuse", "reuse", "", "")
    nsum[i] = v["names"]; nmodel[i] = v["from"]
    nstart[i] = te; nend[i] = te; hasstart[i] = 1; hasend[i] = 1
  } else if (kind == "stung") {
    ns++
    sc[ns] = cell; sa[ns] = att; sby[ns] = v["by"]; sreason[ns] = v["reason"]
    sguard[ns] = v["guard"]; sexit[ns] = v["exit"]; snext[ns] = v["next"]
  } else if (kind == "redone") {
    nr++
    rc_[nr] = cell; ra[nr] = att; rwith[nr] = v["with"]; rfiles[nr] = v["files"]
  } else if (kind == "dead") {
    i = mk("dead", "dead", cell, att)
    nsum[i] = v["reason"]
    nstart[i] = te; nend[i] = te; hasstart[i] = 1; hasend[i] = 1
  } else if (kind == "graded") {
    gr_risk = v["risk"]; gr_reason = v["reason"]
  }
  if (te > tmax) tmax = te
}
END {
  # --- cells that never started: a cell file and no waggle in this run --------
  nac = split(allcells, ac, " ")
  for (k = 1; k <= nac; k++) {
    seenc = 0
    for (i = 1; i <= nn; i++) if (ncell[i] == ac[k]) { seenc = 1; break }
    if (!seenc) { i = mk("notstarted", "notstarted", ac[k], ""); nnotstarted++ }
  }
  # --- index the nodes ------------------------------------------------------
  for (i = 1; i <= nn; i++) {
    c = ncell[i]; a = natt[i]
    if (nk[i] == "bee") {
      r = nrole[i]
      if (r == "scout") { if (!S) S = i }
      else if (r == "grader") { if (!GR) GR = i }
      else if (c == "" && r == "guard") { if (!HG) HG = i }
      else if (c == "" && r == "inspector") { if (!HI) HI = i }
      else if (r == "worker") W[c, a] = i
      else if (r == "guard") G[c, a] = i
      else if (r == "inspector") I[c, a] = i
    } else if (nk[i] == "receipt") R[c, a] = i
    else if (nk[i] == "cap") { P[c] = i; capatt[c] = a; PA[c, a] = i }
    else if (nk[i] == "dead") D[c] = i
    else if (nk[i] == "reuse") { if (!U) U = i }
    if (c != "" && !(c in iscell)) { iscell[c] = 1; cells[++ncells] = c }
    if (c != "" && a + 0 > maxatt[c]) maxatt[c] = a + 0
  }
  for (i = 2; i <= ncells; i++) {   # insertion sort by cell number
    x = cells[i]
    for (j = i - 1; j >= 1 && cellnum(cells[j]) > cellnum(x); j--) cells[j + 1] = cells[j]
    cells[j + 1] = x
  }
  for (i = 1; i <= ncells; i++) lane_of[cells[i]] = i
  nlanes = ncells + 1
  for (i = 1; i <= nn; i++) lane[i] = (ncell[i] != "") ? lane_of[ncell[i]] : 0

  # --- derived verdicts (fixed rules over logged facts) ---------------------
  for (i = 1; i <= nn; i++) {
    if (nk[i] != "bee" || nverdict[i] != "" || ncell[i] == "") continue
    c = ncell[i]; a = natt[i]
    if (nrole[i] == "inspector") {
      if ((c, a) in PA) nverdict[i] = "CAP"
      else for (k = 1; k <= ns; k++) if (sc[k] == c && sa[k] == a && sby[k] == "inspector") nverdict[i] = "STING"
    } else if (nrole[i] == "guard") {
      for (k = 1; k <= ns; k++) if (sc[k] == c && sa[k] == a && sby[k] == "guard") nverdict[i] = "FAIL"
      if (nverdict[i] == "" && ((c, a) in I)) nverdict[i] = "PASS"
    }
  }
  if (GR && nverdict[GR] == "" && gr_risk != "") {
    nverdict[GR] = (gr_risk == "unavailable") ? "grade unavailable" : "RISK: " gr_risk
    if (nsum[GR] == "") nsum[GR] = gr_reason
  }

  # --- edges: fixed rules per role and cell ---------------------------------
  for (ci = 1; ci <= ncells; ci++) {
    c = cells[ci]; first = 1
    for (a = 1; a <= maxatt[c]; a++) {
      stage[1] = W[c, a]; stage[2] = R[c, a]; stage[3] = G[c, a]; stage[4] = I[c, a]
      if (stage[1] && first && S) { addedge(S, stage[1], c ".md", "", 0) }
      if (stage[1]) first = 0
      prev = 0
      for (k = 1; k <= 4; k++) {
        if (!stage[k]) continue
        if (prev) {
          if (k == 2) f = c ".a" a ".worker.receipt"
          else if (k == 3 && prevk == 2) f = "guards.cell.txt"
          else if (k == 3) f = c ".nectar.md"
          else if (prevk == 1) f = c ".nectar.md"
          else f = c ".guard.md"
          addedge(prev, stage[k], f, "", 0)
        }
        prev = stage[k]; prevk = k
      }
    }
    for (a = 1; a <= maxatt[c]; a++)
      if (PA[c, a]) addedge(I[c, a], PA[c, a], c ".inspection.md", "", 0)
  }
  for (k = 1; k <= ns; k++) {
    c = sc[k]; a = sa[k]
    if (sby[k] == "inspector") from = I[c, a]
    else from = G[c, a] ? G[c, a] : R[c, a]
    nxt = (snext[k] != "") ? snext[k] : a + 1
    why = sreason[k]
    if (sby[k] == "guard" && sguard[k] != "") why = sguard[k] (sexit[k] != "" ? " exit " sexit[k] : "") (why != "" ? ": " why : "")
    addedge(from, W[c, nxt], c ".sting.md", "sting by " sby[k] (why != "" ? ": " why : ""), 1)
  }
  # a cherry-pick conflict: the cap of the clashing attempt loops back to the next attempt
  for (k = 1; k <= nr; k++) {
    c = rc_[k]; a = ra[k]
    why = "cherry-pick conflict" (rwith[k] != "" ? " with " rwith[k] : "") (rfiles[k] != "" ? ": " rfiles[k] : "")
    redone[c, a] = 1
    addedge(lastnode(c, a), W[c, a + 1], c ".sting.md", why, 1)
  }
  # a dead cell: its last attempt ends in the dead node
  for (c in D) {
    a = natt[D[c]]
    addedge(lastnode(c, a), D[c], "", "dead: " nsum[D[c]], 0)
  }
  # harvest: from the last cap before the first harvest node
  minh = 0
  if (U && (!minh || U < minh)) minh = U
  if (HG && (!minh || HG < minh)) minh = HG
  if (HI && (!minh || HI < minh)) minh = HI
  HP = 0
  if (minh) for (i = minh - 1; i >= 1; i--) if (nk[i] == "cap") { HP = i; break }
  if (U) {
    fc = nmodel[U]
    if (fc != "" && (fc in P)) rf = fc ".a" capatt[fc] ".worker.receipt"; else rf = "worker.receipt"
    addedge(HP, U, rf, "", 0)
    addedge(U, HI, rf, "", 0)
  }
  if (HG) {
    addedge(HP, HG, "comb.md", "", 0)
    addedge(HG, HI, "harvest.guard.md", "", 0)
  }
  if (!U && !HG) addedge(HP, HI, "comb.md", "", 0)
  addedge(HI, GR, "comb.md", "", 0)

  # --- every node gets a link; an unknown one is dashed and counted ----------
  missing = 0
  for (i = 1; i <= nn; i++) {
    if (nk[i] == "bee" && hassent[i] && !hasreport[i]) missing++
    if (i == S || indeg[i] || nk[i] == "notstarted") continue
    pred = 0
    for (j = i - 1; j >= 1; j--) if (lane[j] == lane[i]) { pred = j; break }
    if (!pred && S) pred = S
    if (pred) {
      addedge(pred, i, "", "unknown link", 0)
      edash[ne] = 1; missing++
    } else if (!outdeg[i]) missing++
  }

  # --- columns: along the edges, and after whatever ended before a node began ---
  for (i = 1; i <= nn; i++) {
    if (!hasstart[i] && hasend[i]) { nstart[i] = nend[i] - (ndur[i] != "" ? ndur[i] + 0 : 0); hasstart[i] = 1 }
    if (hasstart[i] && !hasend[i]) { nend[i] = nstart[i]; hasend[i] = 1 }
    if (hasend[i] && ndur[i] != "" && !hassent[i] && nk[i] == "bee") nstart[i] = nend[i] - ndur[i]
  }
  for (iter = 0; iter < nn + 10; iter++) {
    changed = 0
    for (e = 1; e <= ne; e++)
      if (col[et[e]] < col[ef[e]] + 1) { col[et[e]] = col[ef[e]] + 1; changed = 1 }
    for (a = 1; a <= nn; a++) for (b = a + 1; b <= nn; b++) {
      if (hasstart[a] && hasstart[b] && nend[a] <= nstart[b] && col[b] <= col[a]) { col[b] = col[a] + 1; changed = 1 }
      if (lane[a] == lane[b] && col[a] == col[b]) { col[b] = col[a] + 1; changed = 1 }
    }
    if (!changed) break
  }
  for (i = 1; i <= nn; i++) if (nk[i] != "notstarted" && col[i] > maxcol) maxcol = col[i]
  for (i = 1; i <= nn; i++) if (nk[i] == "notstarted") col[i] = maxcol

  # --- geometry -------------------------------------------------------------
  LM = 96; TM = 24; COLW = 300; LANEH = 112
  width = LM + (maxcol + 1) * COLW + 20
  height = TM + nlanes * LANEH + 12
  for (i = 1; i <= nn; i++) {
    if (nk[i] == "bee") { nw[i] = 156; nh[i] = 70 } else { nw[i] = 124; nh[i] = 46 }
    nx[i] = LM + col[i] * COLW + 12
    ny[i] = TM + lane[i] * LANEH + int((LANEH - nh[i]) / 2)
  }

  # --- header ---------------------------------------------------------------
  name = (fl_flower != "") ? fl_flower : flower
  if (fl_end > 0) outcome = (fl_result != "") ? fl_result : "finished"
  else outcome = "did not finish"
  oc = outcome; gsub(/ /, "-", oc)
  tstart = fl_start > 0 ? fl_start : tmin
  tend = fl_end > 0 ? fl_end : tmax
  startstr = (fl_start_t != "") ? fl_start_t : first_t
  gsub(/T/, " ", startstr)
  tottok = 0
  for (i = 1; i <= nn; i++) tottok += ntok[i] + 0
  nattempts = 0; nroyaltot = 0
  for (i = 1; i <= nn; i++) {
    if (nk[i] == "bee" && nrole[i] == "worker") nattempts++
    if (nk[i] == "bee" && (nroyal[i] == "true" || nroyal[i] == "yes" || nroyal[i] == "1")) nroyaltot++
  }
  ndead = 0; for (c in D) ndead++
  nbyl = 0
  for (k = 1; k <= ns; k++) {
    lbl = (sby[k] == "guard") ? "guard" (sguard[k] != "" ? " " sguard[k] : "") : sby[k]
    if (!(lbl in bycount)) bylist[++nbyl] = lbl
    bycount[lbl]++
  }
  stingtxt = ns + 0
  if (ns > 0) {
    stingtxt = ns ":"
    for (k = 1; k <= nbyl; k++) stingtxt = stingtxt (k > 1 ? "," : "") " " bylist[k] " " bycount[bylist[k]]
  }
  hf = out "/head.html"; hh = out "/header.html"; sf = out "/svg.html"; df = out "/details.html"
  print "<title>Flight analysis: " esc(name) ", run " want "</title>" > hf
  print "<h1>" esc(name) "</h1>" > hh
  print "<dl class=\"facts\">" > hh
  print "<div><dt>Flower</dt><dd data-fact=\"flower\">" esc(name) "</dd></div>" > hh
  print "<div><dt>Run</dt><dd data-fact=\"run\">" want "</dd></div>" > hh
  print "<div><dt>Outcome</dt><dd data-fact=\"outcome\" class=\"outcome " oc "\">" esc(outcome) "</dd></div>" > hh
  print "<div><dt>Started</dt><dd data-fact=\"started\">" startstr "</dd></div>" > hh
  print "<div><dt>Wall time</dt><dd data-fact=\"time\">" fmt_dur(tend > tstart ? tend - tstart : 0) "</dd></div>" > hh
  print "<div><dt>Tokens</dt><dd data-fact=\"tokens\">" (tottok > 0 ? tottok : "none logged") "</dd></div>" > hh
  print "<div><dt>Attempts</dt><dd data-fact=\"attempts\">" nattempts "</dd></div>" > hh
  print "<div><dt>Stings</dt><dd data-fact=\"stings\">" esc(stingtxt) "</dd></div>" > hh
  print "<div><dt>Royal jelly</dt><dd data-fact=\"royal\">" nroyaltot "</dd></div>" > hh
  if (nr > 0) print "<div><dt>Conflict redos</dt><dd data-fact=\"redone\">" nr "</dd></div>" > hh
  if (ndead > 0) print "<div><dt>Dead cells</dt><dd data-fact=\"dead\">" ndead "</dd></div>" > hh
  if (nnotstarted > 0) print "<div><dt>Never started</dt><dd data-fact=\"notstarted\">" nnotstarted "</dd></div>" > hh
  if (fl_swarm + 0 > 1) print "<div><dt>Swarm</dt><dd data-fact=\"swarm\">" fl_swarm + 0 "</dd></div>" > hh
  print "</dl>" > hh
  if (missing > 0) print "<p class=\"banner\" data-banner=\"missing\">" missing " event" (missing == 1 ? "" : "s") " missing or unknown. Unknown links are dashed, a bee with no report says so.</p>" > hh
  close(hf); close(hh)

  # --- svg ------------------------------------------------------------------
  print "<svg xmlns=\"http://www.w3.org/2000/svg\" class=\"graph\" width=\"" width "\" height=\"" height "\" viewBox=\"0 0 " width " " height "\" role=\"img\" aria-label=\"Flight graph of " esc(name) ", run " want "\">" > sf
  print "<defs><marker id=\"arr\" viewBox=\"0 0 10 10\" refX=\"9\" refY=\"5\" markerWidth=\"7\" markerHeight=\"7\" orient=\"auto\"><path d=\"M0 0L10 5L0 10z\" class=\"head\"/></marker><marker id=\"arrl\" viewBox=\"0 0 10 10\" refX=\"9\" refY=\"5\" markerWidth=\"7\" markerHeight=\"7\" orient=\"auto\"><path d=\"M0 0L10 5L0 10z\" class=\"head loop\"/></marker></defs>" > sf
  for (l = 0; l < nlanes; l++) {
    ln = (l == 0) ? "Flight" : cells[l]
    y0 = TM + l * LANEH
    print "<g class=\"lane\" data-lane=\"" esc(ln) "\"><rect x=\"0\" y=\"" y0 "\" width=\"" width "\" height=\"" LANEH "\"/><text x=\"12\" y=\"" (y0 + int(LANEH / 2) + 4) "\">" esc(ln) "</text></g>" > sf
  }
  for (e = 1; e <= ne; e++) {
    f = ef[e]; t = et[e]
    x1 = nx[f] + nw[f]; y1 = ny[f] + int(nh[f] / 2)
    x2 = nx[t]; y2 = ny[t] + int(nh[t] / 2)
    dx = int((x2 - x1) / 2); if (dx < 30) dx = 30
    cls = "edge" (eloop[e] ? " loop" : "") (edash[e] ? " unknown" : "")
    print "<path class=\"" cls "\" data-edge=\"e" e "\" data-from=\"n" f "\" data-to=\"n" t "\" data-file=\"" esc(efile[e]) "\" data-label=\"" esc(elabel[e]) "\" d=\"M" x1 " " y1 " C" (x1 + dx) " " y1 " " (x2 - dx) " " y2 " " x2 " " y2 "\" marker-end=\"url(#" (eloop[e] ? "arrl" : "arr") ")\"/>" > sf
    xm = int((x1 + x2) / 2); ym = int((y1 + y2) / 2) - 6
    if (x2 - x1 > COLW) { xm = x2 - 80; ym = y2 - 8 }   # a long edge: label near its target
    if (efile[e] != "") print "<text class=\"elabel\" x=\"" xm "\" y=\"" ym "\">" esc(efile[e]) "</text>" > sf
    if (elabel[e] != "") print "<text class=\"elabel why\" x=\"" xm "\" y=\"" (ym + 13) "\">" esc(cut(elabel[e], 44)) "</text>" > sf
  }
  for (i = 1; i <= nn; i++) {
    ln = (lane[i] == 0) ? "Flight" : ncell[i]
    nm = rolename(i)
    if (nk[i] == "bee" && ncell[i] == "" && (nrole[i] == "guard" || nrole[i] == "inspector")) nm = nm " (harvest)"
    if (natt[i] != "" && nk[i] != "reuse") nm = nm " a" natt[i]
    cls = "node " nk[i] " " (nk[i] == "bee" ? nrole[i] : nk[i])
    if (redone[ncell[i], natt[i]] && nk[i] == "cap") cls = cls " conflict"
    if (nroyal[i] == "true" || nroyal[i] == "yes" || nroyal[i] == "1") cls = cls " royal"
    print "<a href=\"#d-n" i "\" class=\"" cls "\" data-node=\"n" i "\" data-kind=\"" nk[i] "\" data-role=\"" esc(nrole[i]) "\" data-lane=\"" esc(ln) "\" data-cell=\"" esc(ncell[i]) "\" data-attempt=\"" esc(natt[i]) "\" data-col=\"" col[i] "\">" > sf
    print "<rect x=\"" nx[i] "\" y=\"" ny[i] "\" width=\"" nw[i] "\" height=\"" nh[i] "\" rx=\"8\"/>" > sf
    tx = nx[i] + 10; ty = ny[i] + 17
    print "<text class=\"t1\" x=\"" tx "\" y=\"" ty "\">" esc(nm) (cls ~ / royal/ ? " (royal jelly)" : "") "</text>" > sf
    if (nk[i] == "bee") {
      mm = nmodel[i]; if (neffort[i] != "") mm = mm (mm != "" ? " / " : "") neffort[i]
      if (mm != "") print "<text class=\"t2\" x=\"" tx "\" y=\"" (ty + 15) "\">" esc(cut(mm, 24)) "</text>" > sf
      if (hasreport[i] || ndur[i] != "") {
        m3 = ""
        if (ndur[i] != "") m3 = fmt_dur(ndur[i])
        if (ntok[i] != "") m3 = m3 (m3 != "" ? " · " : "") fmt_tok(ntok[i]) " tokens"
        if (m3 != "") print "<text class=\"t2\" x=\"" tx "\" y=\"" (ty + 30) "\">" esc(m3) "</text>" > sf
      } else print "<text class=\"t2 gap\" x=\"" tx "\" y=\"" (ty + 30) "\">no report</text>" > sf
      if (nverdict[i] != "") print "<text class=\"t3 v-" esc(nverdict[i]) "\" x=\"" tx "\" y=\"" (ty + 45) "\">" esc(cut(nverdict[i], 24)) "</text>" > sf
    } else if (nk[i] == "notstarted") {
      print "<text class=\"t2 gap\" x=\"" tx "\" y=\"" (ty + 15) "\">no waggle in this run</text>" > sf
    } else {
      sm = (nk[i] == "receipt") ? nverdict[i] : nsum[i]
      if (sm != "") print "<text class=\"t2\" x=\"" tx "\" y=\"" (ty + 15) "\">" esc(cut(sm, 18)) "</text>" > sf
    }
    print "</a>" > sf
  }
  print "</svg>" > sf
  close(sf)

  # --- details (shown with :target) -----------------------------------------
  for (i = 1; i <= nn; i++) {
    nm = rolename(i)
    if (nk[i] == "bee" && ncell[i] == "" && (nrole[i] == "guard" || nrole[i] == "inspector")) nm = nm " (harvest)"
    if (natt[i] != "" && nk[i] != "reuse") nm = nm " a" natt[i]
    print "<section class=\"detail\" id=\"d-n" i "\" data-detail=\"n" i "\">" > df
    print "<a class=\"close\" href=\"#top\">close</a>" > df
    print "<h2>" esc(nm) (ncell[i] != "" ? " on " esc(ncell[i]) : "") "</h2><dl>" > df
    if (nbee[i] != "") print "<dt>Bee</dt><dd>" esc(nbee[i]) "</dd>" > df
    if (nmodel[i] != "" && nk[i] == "bee") print "<dt>Model</dt><dd>" esc(nmodel[i]) "</dd>" > df
    if (neffort[i] != "") print "<dt>Effort</dt><dd>" esc(neffort[i]) "</dd>" > df
    if (nroyal[i] != "") print "<dt>Royal jelly</dt><dd>" esc(nroyal[i]) "</dd>" > df
    if (ndur[i] != "") print "<dt>Time</dt><dd>" fmt_dur(ndur[i]) "</dd>" > df
    if (ntok[i] != "") print "<dt>Tokens</dt><dd>" esc(ntok[i]) "</dd>" > df
    if (ntools[i] != "") print "<dt>Tool uses</dt><dd>" esc(ntools[i]) "</dd>" > df
    if (nverdict[i] != "") print "<dt>Verdict</dt><dd>" esc(nverdict[i]) "</dd>" > df
    if (nsum[i] != "" || nk[i] != "bee") {
      lbl = (nk[i] == "cap") ? "Commit" : (nk[i] == "reuse") ? "Guards reused" : (nk[i] == "receipt") ? "Stale reason" : "Summary"
      if (nsum[i] != "") print "<dt>" lbl "</dt><dd>" esc(nsum[i]) "</dd>" > df
    }
    if (nk[i] == "reuse" && nmodel[i] != "") print "<dt>From</dt><dd>" esc(nmodel[i]) "</dd>" > df
    print "</dl>" > df
    if (nsteps[i] > 0) {
      print "<h3>Milestones</h3><ul class=\"steps\">" > df
      for (j = 1; j <= nsteps[i]; j++) print "<li>" esc(stepl[i, j]) "</li>" > df
      print "</ul>" > df
    }
    if (nsaid[i] > 0) {
      print "<h3>Said</h3><ul class=\"said\">" > df
      for (j = 1; j <= nsaid[i]; j++) print "<li>" esc(saidl[i, j]) "</li>" > df
      print "</ul>" > df
    }
    print "</section>" > df
  }
  close(df)
}'
rc=$?
[ "$rc" -eq 0 ] || die "could not read the waggle log"

for f in head header svg details; do : >> "$work/$f.html"; done

outfile=$target/flight-analysis.html
tmpout=$work/page.html
awk -v dir="$work" '
  /^<!--[A-Z]+-->$/ {
    name = tolower(substr($0, 5, length($0) - 7))
    file = dir "/" name ".html"
    while ((getline l < file) > 0) print l
    close(file)
    next
  }
  { print }' "$template" > "$tmpout" || die "could not fill the template"
mv "$tmpout" "$outfile" 2>/dev/null || cp "$tmpout" "$outfile" || die "cannot write $outfile"
echo "$outfile"
