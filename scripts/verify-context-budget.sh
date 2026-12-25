#!/bin/bash
# verify-context-budget.sh — behavioural verification of context-budget.sh,
# and specifically of the paths that turn it from a measurement into a gate.
#
# CI only ever exercises the happy path: the plugin job installs everything and
# the strict run passes. So the partial, mismatch and ceiling exits — the
# load-bearing ones — ran nowhere, and a regression in any of them would silently
# restore the exact blind spot the flag was added to close.
#
# The three failure directions were checked by hand once. This repository has
# already written down what that is worth: "손 확인은 회귀를 막지 못한다."
#
# Harness-repo only — not shipped to consumers.
# Run:  bash scripts/verify-context-budget.sh

set -uo pipefail

HARNESS="$(cd "$(dirname "$0")/.." && pwd)"
BASH_BIN="${BASH:-bash}"
WORK="$(mktemp -d)" || exit 1
trap 'rm -rf "$WORK"' EXIT

. "$(cd "$(dirname "$0")" && pwd)/_check-lib.sh"

echo "=== context-budget verification ==="
echo

# ---- a fixture repository ---------------------------------------------------
# context-budget.sh resolves its own repo as <script>/.., so a copy of the tree
# it reads is enough, and it lets a case publish a wrong number without touching
# the real documents.
FIX="$WORK/repo"
mkdir -p "$FIX/scripts" "$FIX/plugins/harness-core/declarative" "$FIX/docs"
cp "$HARNESS/scripts/context-budget.sh" "$FIX/scripts/"
cp -R "$HARNESS/plugins/harness-core/declarative/CLAUDE.md" \
      "$HARNESS/plugins/harness-core/declarative/rules" \
      "$FIX/plugins/harness-core/declarative/"
cp -R "$HARNESS/plugins/harness-core/output-styles" "$FIX/plugins/harness-core/"

mk_skill() { # <dir> <description bytes> [body bytes]
  mkdir -p "$1"
  { printf -- '---\nname: x\ndescription: '; pad "$2"; printf '\nallowed-tools: Read\n---\n'; pad "${3:-10}"; } > "$1/SKILL.md"
}
pad() { awk -v n="$1" 'BEGIN { while (n-- > 0) printf "a" }'; }
for p in core dev research slides; do mk_skill "$FIX/plugins/harness-$p/skills/one" 200; done
mkdir -p "$FIX/plugins/harness-frontend"   # ships no skill, and that is not an error

# The published figures. Rewritten per case; the phrasing has to match the
# patterns context-budget.sh greps for.
publish() { # <number> [badge] — the badge defaults to the number rounded to 0.1k
  local badge="${2:-$(( ($1 + 50) / 100 / 10 )).$(( ($1 + 50) / 100 % 10 ))}"
  printf '<img src="https://img.shields.io/badge/Claude%%20context-%sk%%2F9k-informational">\n' "$badge" \
    | tee "$FIX/README.ko.md" > "$FIX/README.md"
  printf 'project scope with everything is **~%s tok per session** x\n' "$1" >> "$FIX/README.md"
  printf '프로젝트 스코프 전 프로파일은 **~%s tok / 세션** 이다\n' "$1" >> "$FIX/README.ko.md"
  printf '| **worst case** (project, every profile) | **~%s tok / session** | ceiling 9,000 |\n' "$1" \
    > "$FIX/docs/agent-layer.md"
  printf '# Measured at %s in CI\n' "$1" > "$FIX/Makefile"
}

# ---- a plugin cache ---------------------------------------------------------
# The three third-party dependencies, each in the layout it really uses.
CACHE="$WORK/cfg/plugins/cache"
mk_cache() {
  rm -rf "$WORK/cfg/plugins"
  mk_skill "$CACHE/official/superpowers/1.0.0/skills/using-superpowers" 200 1000
  mk_skill "$CACHE/agent-harness/archify/abc" 200
  mk_skill "$CACHE/uiux/ui-ux-pro-max/1.0.0/.claude/skills/one" 200
}
mk_cache

run_budget() { # <extra args...> — sets RC, OUT
  OUT="$( cd "$FIX" && env PATH="${RUN_PATH:-$PATH}" CLAUDE_CONFIG_DIR="$WORK/cfg" \
          "$BASH_BIN" "$FIX/scripts/context-budget.sh" "$@" 2>&1 )"
  RC=$?
}
worst_of() { printf '%s' "$OUT" | grep -oE 'worst case: [0-9]+' | grep -oE '[0-9]+'; }

# ---- 1. the happy path ------------------------------------------------------
echo "complete measurement"
run_budget --ceiling 99999
W="$(worst_of)"
publish "$W"
run_budget --ceiling 99999 --require-plugins
check_eq "a complete strict run passes" 0 "$RC"
case "$OUT" in *"PARTIAL"*) bad "...and does not call itself partial" ;; *) ok "...and does not call itself partial" ;; esac

# ---- 2. what is priced ------------------------------------------------------
echo
echo "what is priced"
S1="$FIX/plugins/harness-dev/skills/one"
mk_skill "$S1" 450; run_budget --ceiling 99999
check_eq "250 more description bytes cost 100 tok" "$((W + 100))" "$(worst_of)"
mk_skill "$S1" 200 9000; run_budget --ceiling 99999
check_eq "a longer skill body costs nothing" "$W" "$(worst_of)"
{ printf -- '---\nname: x\ndescription: >\n  '; pad 197; printf '\nallowed-tools: Read\n---\n'; } > "$S1/SKILL.md"
run_budget --ceiling 99999
[ "$(worst_of)" -ge "$W" ] && ok "a folded description is priced past its first line" || bad "a folded description is priced past its first line" "$(worst_of) < $W"
mk_skill "$S1" 200
mk_skill "$FIX/plugins/harness-dev/skills/two" 250; run_budget --ceiling 99999
[ "$(worst_of)" -gt "$W" ] && ok "a new skill cannot arrive free" || bad "a new skill cannot arrive free"
rm -rf "$FIX/plugins/harness-dev/skills/two"
mk_skill "$CACHE/official/superpowers/1.0.0/skills/using-superpowers" 200 1250; run_budget --ceiling 99999
check_eq "text injected at session start is priced whole" "$((W + 100))" "$(worst_of)"
mk_cache
cp "$FIX/plugins/harness-core/declarative/CLAUDE.md" "$WORK/claude.bak"
printf '<!--\n%s\n-->\n' "$(pad 3000)" >> "$FIX/plugins/harness-core/declarative/CLAUDE.md"; run_budget --ceiling 99999
check_eq "a block comment in CLAUDE.md costs nothing" "$W" "$(worst_of)"
cp "$WORK/claude.bak" "$FIX/plugins/harness-core/declarative/CLAUDE.md"

# The defect this replaced: the figure followed the CLI's login state, and our
# own plugins were priced from whatever version happened to be installed.
mkdir -p "$WORK/bin"; printf '#!/bin/bash\necho "  Always-on:   ~9999 tok"\n' > "$WORK/bin/claude"; chmod +x "$WORK/bin/claude"
RUN_PATH="$WORK/bin:$PATH" run_budget --ceiling 99999
check_eq "what the claude CLI reports does not move the figure" "$W" "$(worst_of)"
mk_skill "$CACHE/agent-harness/harness-dev/0.0.1/skills/one" 5000; run_budget --ceiling 99999
check_eq "an installed copy of our plugin does not stand in for the tree" "$W" "$(worst_of)"
mk_cache

# ---- 3. a dependency is missing ---------------------------------------------
echo
echo "incomplete measurement"
rm -rf "$CACHE/uiux"
run_budget --ceiling 99999 --require-plugins
check_eq "a missing dependency under --require-plugins fails" 1 "$RC"
case "$OUT" in *"PARTIAL"*"ui-ux-pro-max"*) ok "...and names the plugin it could not read" ;; *) bad "...and names the plugin it could not read" "$OUT" ;; esac
# Without the flag a partial run is allowed — that is the local-development
# affordance, and it is why the flag had to exist at all.
run_budget --ceiling 99999
check_eq "a missing dependency without the flag still exits 0" 0 "$RC"
mk_cache
mv "$CACHE/agent-harness/archify/abc/SKILL.md" "$CACHE/agent-harness/archify/abc/README.md"
run_budget --ceiling 99999 --require-plugins
check_eq "an installed dependency with no readable skill fails too" 1 "$RC"
mk_cache

# ---- 5. the published number is deliberately NOT fatal ----------------------
# Pinned as a decision: a third-party release moves the figure, so a mismatch is
# news rather than a defect. Assert it warns and does not fail, or the next
# person "fixes" it into a gate that goes red on someone else's release.
echo
echo "published figure"
publish 1
run_budget --ceiling 99999 --require-plugins
check_eq "a wrong published number warns rather than fails" 0 "$RC"
case "$OUT" in *warn*) ok "...and says so on the warn line" ;; *) bad "...and says so on the warn line" ;; esac
case "$OUT" in *FAIL*) bad "...and does not print FAIL" ;; *) ok "...and does not print FAIL" ;; esac

# ---- 5b. the README badge is a published figure too -------------------------
# It drifted twice while every sentence was right (2026-10-18: 5.3k, 2026-11-30:
# 5.8k after the worst case moved to 5,957), because nothing read it. Same
# policy as the sentences: a mismatch warns, it never fails.
echo
echo "published badge"
run_budget --ceiling 99999
W="$(worst_of)"
publish "$W"
run_budget --ceiling 99999 --require-plugins
case "$OUT" in *"badge"*warn*|*"warn"*badge*) bad "a badge matching the worst case passes quietly" ;; *) ok "a badge matching the worst case passes quietly" ;; esac
publish "$W" "0.1"
run_budget --ceiling 99999 --require-plugins
case "$OUT" in *"warn  README.md — badge"*) ok "a stale badge warns, naming the file" ;; *) bad "a stale badge warns, naming the file" ;; esac
check_eq "...and still does not fail" 0 "$RC"

# ---- 6. the ceiling is the gate ---------------------------------------------
echo
echo "ceiling"
run_budget --ceiling 99999
publish "$(worst_of)"
run_budget --ceiling 1 --require-plugins
check_eq "over the ceiling fails" 1 "$RC"
case "$OUT" in *"over the ceiling"*) ok "...and says what to do about it" ;; *) bad "...and says what to do about it" ;; esac

summary
exit $?
