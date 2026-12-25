#!/bin/bash
# context-budget.sh — what the harness costs every session, all of it.
#
# docs/agent-layer.md §4 carried a cost table that counted plugin skills and
# nothing else, then one that asked `claude plugin details` for the plugin half.
# Both were wrong. `details` prices the same plugin differently by login state:
# on one machine with one CLI (2.1.358) harness-core read 159 tok logged out and
# 897 logged in, while a real request grew by 328. CI is logged out, so the gate
# saw about half of what our Korean-trigger descriptions cost. This reads bytes
# from the sources instead, so every machine gets the same number for one tree.
#
# Method — bytes, with two divisors calibrated on real requests (claude -p,
# Opus 5.6, usage.input_tokens with and without each piece, 2026-12-25):
#   prose        CLAUDE.md, rules, output style   bytes / 3
#   listing      skill/command/agent descriptions bytes / 2.5
#   session hook text a plugin injects at start   bytes / 2.5
# Each piece landed within 16% of its real figure and the worst case within 2%.
# Recalibrate with the method in docs/agent-layer.md §4 when the tokenizer or
# the language mix changes.
#
# Our own plugins are read from this TREE, so an unreleased change is priced
# before it ships. Third-party dependencies are read from the plugin cache.
#
# Files are globbed, never listed. A hardcoded list is how a new rule file gets
# added and silently costs nothing.
#
# Run:  bash scripts/context-budget.sh [--ceiling N] [--require-plugins]
#       exit 1 when the worst-case combination exceeds the ceiling
#
# --require-plugins turns the partial run into a failure. Without it, a machine
# without the third-party plugins reports them as 0 and the ceiling passes on
# our half alone. That is useful locally and worthless as a gate, and for a long
# time it WAS the gate.
#
# It also compares the worst case against the number the documents publish —
# but only ever WARNS: a third-party release moves the figure without a defect
# here. The CEILING is the gate.

set -uo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
PAYLOAD="$REPO/plugins/harness-core/declarative"
CEILING=0
REQUIRE_PLUGINS=0

while [ $# -gt 0 ]; do
  case "$1" in
    --ceiling) shift; CEILING="${1:-0}" ;;
    --ceiling=*) CEILING="${1#--ceiling=}" ;;
    --require-plugins) REQUIRE_PLUGINS=1 ;;
    *) echo "context-budget: unknown argument '$1'" >&2; exit 2 ;;
  esac
  shift
done

est_prose() { echo $(( $1 / 3 )); }
est_listing() { echo $(( $1 * 2 / 5 )); }
bytes() { wc -c < "$1" | tr -d ' '; }
# Claude Code drops block comments from CLAUDE.md before loading it.
bytes_loaded() { awk '/^<!--/ { c = 1 } !c { print } /-->/ { c = 0 }' "$1" | wc -c | tr -d ' '; }

# ---- declarative ------------------------------------------------------------
# CLAUDE.md installs at both scopes. rules/ install at project scope only —
# ~/.claude/rules is not read, so harnessctl skips it (see bin/harnessctl).
CLAUDE_BYTES="$(bytes_loaded "$PAYLOAD/CLAUDE.md")"
CLAUDE_TOK=$(est_prose "$CLAUDE_BYTES")
CORE_RULE_TOK=0
DEV_RULE_TOK=0
RESEARCH_RULE_TOK=0

echo "=== context budget ==="
echo "estimate from bytes: prose / 3 · descriptions and session-start text / 2.5"
echo
echo "declarative — installed by harnessctl (rules load at the first file read)"
printf "  %-38s %7s %10s  %s\n" "file" "bytes" "~tok" "scope"
printf "  %-38s %7s %10s  %s\n" "CLAUDE.md" "$CLAUDE_BYTES" "$CLAUDE_TOK" "user + project"
for f in "$PAYLOAD"/rules/*/*.md; do
  [ -f "$f" ] || continue
  mod="$(basename "$(dirname "$f")")"
  rel="rules/$mod/$(basename "$f")"
  b="$(bytes "$f")"; t="$(est_prose "$b")"
  printf "  %-38s %7s %10s  %s\n" "$rel" "$b" "$t" "project only"
  case "$mod" in
    core)     CORE_RULE_TOK=$((CORE_RULE_TOK + t)) ;;
    dev)      DEV_RULE_TOK=$((DEV_RULE_TOK + t)) ;;
    research) RESEARCH_RULE_TOK=$((RESEARCH_RULE_TOK + t)) ;;
    *)        CORE_RULE_TOK=$((CORE_RULE_TOK + t)) ;;
  esac
done

# ---- output styles ----------------------------------------------------------
# These live inside a plugin but are prose loaded whole, so they are priced like
# the declarative files rather than by their description.
#
# The MAXIMUM, not the sum. Claude Code holds exactly one output style active at
# a time, so the worst case a consumer can be in is the largest single style,
# never the total of every style we ship. Summing would overstate the moment a
# second one exists. Globbed, so a new style cannot arrive costing nothing.
#
# Known limit: the maximum is taken across every plugin and charged to the CORE
# rows, so a style shipped by a PROFILE plugin would be billed to a core-only
# install that never loads it. The rules loop above buckets by module for exactly
# that reason. Correct while harness-core is the only plugin shipping one — bucket
# it the same way the rules are bucketed if that stops being true.
STYLE_TOK=0
STYLE_ANY=0
for f in "$REPO"/plugins/*/output-styles/*.md; do
  [ -f "$f" ] || continue
  STYLE_ANY=1
  break
done
if [ "$STYLE_ANY" -eq 1 ]; then
  echo
  echo "output styles — always-on when selected (only one can be active)"
  printf "  %-38s %7s %10s  %s\n" "file" "bytes" "~tok" "plugin"
  for f in "$REPO"/plugins/*/output-styles/*.md; do
    [ -f "$f" ] || continue
    plug="$(basename "$(dirname "$(dirname "$f")")")"
    rel="output-styles/$(basename "$f")"
    b="$(bytes "$f")"; t="$(est_prose "$b")"
    printf "  %-38s %7s %10s  %s\n" "$rel" "$b" "$t" "$plug"
    [ "$t" -gt "$STYLE_TOK" ] && STYLE_TOK="$t"
  done
fi

# ---- plugins ----------------------------------------------------------------
MISSING=""

# The newest live cache directory for a third-party plugin, or empty.
cached_dir() {
  local cfg="${CLAUDE_CONFIG_DIR:-$HOME/.claude}" d
  for d in "$cfg/plugins/cache"/*/"$1"/*/; do
    [ -d "$d" ] && [ ! -f "$d/.orphaned_at" ] && printf '%s\n' "$d"
  done | sort -V | tail -1
}

# Sets UNITS and LISTING: how many components a plugin lists and the bytes of
# their descriptions. The four skill locations are the ones our dependencies
# use: skills/, .claude/skills/ (ui-ux-pro-max) and a bare SKILL.md (archify).
listing_of() { # <plugin dir>
  local f n
  UNITS=0; LISTING=0
  for f in "$1"/skills/*/SKILL.md "$1"/.claude/skills/*/SKILL.md "$1"/SKILL.md \
           "$1"/commands/*.md "$1"/agents/*.md; do
    [ -f "$f" ] || continue
    n="$(awk '
      /^---[[:space:]]*$/ { if (++fence == 2) exit; next }
      fence != 1 { next }
      /^description:/ { on = 1; sub(/^description:[[:space:]]*/, ""); print; next }
      /^[A-Za-z_-]+:/ { on = 0 }
      on { print }' "$f" | wc -c | tr -d ' ')"
    UNITS=$((UNITS + 1)); LISTING=$((LISTING + n))
  done
}

echo
echo "plugins — always-on"
printf "  %-38s %7s %10s  %s\n" "plugin" "bytes" "~tok" "source"
CORE_P=0; DEV_P=0; RESEARCH_P=0; SLIDES_P=0; FRONTEND_P=0
for spec in \
  "harness-core:CORE_P" \
  "harness-dev:DEV_P" \
  "superpowers:DEV_P" \
  "archify:DEV_P" \
  "harness-research:RESEARCH_P" \
  "harness-slides:SLIDES_P" \
  "harness-frontend:FRONTEND_P" \
  "ui-ux-pro-max:FRONTEND_P"
do
  name="${spec%%:*}"; var="${spec##*:}"
  dir="$REPO/plugins/$name"; src="tree"
  if [ ! -d "$dir" ]; then
    dir="$(cached_dir "$name")"; src="installed"
    [ -n "$dir" ] && listing_of "$dir" || UNITS=0
    # A dependency that lists nothing is a layout this script cannot read, not
    # a free plugin.
    if [ "$UNITS" -eq 0 ]; then
      printf "  %-38s %7s %10s  %s\n" "$name" "-" "-" "not installed or unreadable"
      MISSING="$MISSING $name"
      continue
    fi
  else
    listing_of "$dir"
  fi
  v="$(est_listing "$LISTING")"
  printf "  %-38s %7s %10s  %s\n" "$name" "$LISTING" "$v" "$src"
  eval "$var=\$(( \$$var + v ))"
  # Superpowers' SessionStart hook injects this skill's whole file.
  inject="$dir/skills/using-superpowers/SKILL.md"
  if [ "$name" = superpowers ] && [ -f "$inject" ]; then
    b="$(bytes "$inject")"; v="$(est_listing "$b")"
    printf "  %-38s %7s %10s  %s\n" "superpowers (session-start text)" "$b" "$v" "$src"
    eval "$var=\$(( \$$var + v ))"
  fi
done

# ---- totals -----------------------------------------------------------------
echo
echo "totals — scope x profile"
printf "  %-8s %-34s %10s\n" "scope" "profiles" "~tok"
WORST=0
report() { # scope, label, total
  printf "  %-8s %-34s %10s\n" "$1" "$2" "$3"
  [ "$3" -gt "$WORST" ] && WORST="$3"
  return 0
}
U_CORE=$((CLAUDE_TOK + STYLE_TOK + CORE_P))
report user    "core"                      "$U_CORE"
report user    "core,dev"                  "$((U_CORE + DEV_P))"
report user    "core,dev,research,slides"  "$((U_CORE + DEV_P + RESEARCH_P + SLIDES_P))"
report user    "core,dev,research,slides,frontend" "$((U_CORE + DEV_P + RESEARCH_P + SLIDES_P + FRONTEND_P))"
P_CORE=$((CLAUDE_TOK + STYLE_TOK + CORE_RULE_TOK + CORE_P))
report project "core"                      "$P_CORE"
report project "core,dev"                  "$((P_CORE + DEV_RULE_TOK + DEV_P))"
report project "core,dev,research,slides"  "$((P_CORE + DEV_RULE_TOK + DEV_P + RESEARCH_RULE_TOK + RESEARCH_P + SLIDES_P))"
report project "core,dev,research,slides,frontend" "$((P_CORE + DEV_RULE_TOK + DEV_P + RESEARCH_RULE_TOK + RESEARCH_P + SLIDES_P + FRONTEND_P))"

echo
echo "  worst case: $WORST tok"

# ---- is this measurement complete? ------------------------------------------
PARTIAL=0
if [ -n "$MISSING" ]; then
  PARTIAL=1
  echo
  echo "  PARTIAL — ceiling NOT enforced."
  echo "        not in the plugin cache, counted as 0:$MISSING"
fi

# ---- does the published number still match? ---------------------------------
# The same job verify-check-total.sh does for the check count. A measurement
# nobody compares against the claim lets the claim drift, which is exactly what
# happened: three different worst cases across four documents, none of them
# right. The phrasing below is load-bearing — reword the sentence and this
# fails loudly, which is the correct direction.
PUB_FAIL=0
check_published() { # <file> <extended-regex capturing ~N tok>
  local f="$REPO/$1" re="$2" hit num
  hit="$(grep -oE "$re" "$f" 2>/dev/null | head -1)"
  if [ -z "$hit" ]; then
    echo "  warn  $1 — could not find the published worst case (was the sentence reworded?)"
    PUB_FAIL=1
    return 0
  fi
  num="$(printf '%s' "$hit" | grep -oE '[0-9][0-9,]*' | tr -d ',')"
  if [ "$num" != "$WORST" ]; then
    echo "  warn  $1 — publishes $num, this run produced $WORST"
    PUB_FAIL=1
  else
    printf "  ok    %-24s publishes %s\n" "$1" "$num"
  fi
}

# The README badge carries the same figure rounded to 0.1k. It drifted twice
# while every sentence above was right, because nothing read it.
check_badge() { # <file>
  local f="$REPO/$1" hit want tenths
  hit="$(grep -oE 'Claude%20context-[0-9.]+k' "$f" 2>/dev/null | head -1)"
  if [ -z "$hit" ]; then
    echo "  warn  $1 — badge: could not find the context badge (was it reworded?)"
    PUB_FAIL=1
    return 0
  fi
  hit="${hit#Claude%20context-}"; hit="${hit%k}"
  tenths=$(( (WORST + 50) / 100 ))
  want="$((tenths / 10)).$((tenths % 10))"
  if [ "$hit" != "$want" ]; then
    echo "  warn  $1 — badge shows ${hit}k, this run produced ${want}k"
    PUB_FAIL=1
  else
    printf "  ok    %-24s badge %sk\n" "$1" "$hit"
  fi
}

if [ "$PARTIAL" -eq 0 ]; then
  echo
  echo "published worst case (informational — a third-party release can move it)"
  check_badge "README.md"
  check_badge "README.ko.md"
  check_published "README.md"          'project scope with everything is \*\*~[0-9,]+ tok'
  check_published "README.ko.md"       '프로젝트 스코프 전 프로파일은 \*\*~[0-9,]+ tok'
  check_published "docs/agent-layer.md" 'worst case[^|]*\|[^|]*~[0-9,]+ tok'
  check_published "Makefile"           'Measured at [0-9,]+'
fi

if [ "$REQUIRE_PLUGINS" -eq 1 ]; then
  [ "$PARTIAL" -eq 1 ] && { echo; echo "  --require-plugins: a partial measurement is not a gate."; exit 1; }
  # PUB_FAIL is deliberately NOT fatal — see the header.
  [ "$PUB_FAIL" -eq 1 ] && echo "  (a stale published figure is a warning, not a failure)"
fi

if [ "$CEILING" -gt 0 ]; then
  if [ "$WORST" -gt "$CEILING" ]; then
    echo "  FAIL  over the ceiling of $CEILING."
    echo "        Adding always-on context is a tradeoff, not an addition —"
    echo "        propose what comes out in the same change, or raise the"
    echo "        ceiling deliberately in the Makefile and say why."
    exit 1
  fi
  echo "  ceiling:    $CEILING tok    OK ($((CEILING - WORST)) headroom)"
fi
exit 0
