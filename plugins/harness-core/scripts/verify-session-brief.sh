#!/bin/bash
# verify-session-brief.sh — behavioural verification of the session-brief hook.
#
# This hook is informational: it must never block a session (exit 0 always) and
# must stay inside its output budget, because its stdout is prepended to every
# session's context.
#
# Run from any cwd:  bash scripts/verify-session-brief.sh

set -uo pipefail
. "$(cd "$(dirname "$0")" && pwd)/_verify-lib.sh"
verify_begin session-brief hooks/session-brief.sh

mkrepo() {
  local dir="$1" branch="$2" n=1
  mkdir -p "$dir"
  git -C "$dir" init -q
  git -C "$dir" symbolic-ref HEAD "refs/heads/$branch"
  git -C "$dir" config user.email verify@example.invalid
  git -C "$dir" config user.name verify
  while [ "$n" -le 6 ]; do
    printf 'v%s\n' "$n" > "$dir/file.txt"
    git -C "$dir" add file.txt
    git -C "$dir" commit -q -m "commit number $n"
    n=$((n + 1))
  done
}

mkdir -p "$WORK/plain"
mkrepo "$WORK/clean" main
mkrepo "$WORK/dirty" main
printf 'uncommitted\n' > "$WORK/dirty/file.txt"
printf 'new\n' > "$WORK/dirty/extra.txt"
mkrepo "$WORK/detached" main
git -C "$WORK/detached" checkout -q --detach HEAD

# A repo with a real upstream, one commit ahead of it, and a dirty tree. This
# is the only fixture that reaches the upstream block, and it is also the
# worst case for the output budget: every optional line renders at once.
git init --bare -q "$WORK/remote.git"
mkrepo "$WORK/ahead" main
git -C "$WORK/ahead" remote add origin "$WORK/remote.git"
git -C "$WORK/ahead" push -q -u origin main
printf 'v7\n' > "$WORK/ahead/file.txt"
git -C "$WORK/ahead" add file.txt
git -C "$WORK/ahead" commit -q -m "commit number 7"
printf 'uncommitted\n' > "$WORK/ahead/file.txt"

# --- outside a repo ---------------------------------------------------------

CASE_CWD="$WORK/plain"
run_hook '{}'
expect "not a git repo → exit 0" 0 "$RC"
expect_empty "not a git repo → silent" "$OUT"

# --- clean repo -------------------------------------------------------------

CASE_CWD="$WORK/clean"
run_hook '{}'
expect "clean repo → exit 0" 0 "$RC"
expect_match "names the branch" "$OUT" "branch: main"
expect_match "lists recent commits" "$OUT" "commit number 6"
expect_absent "clean repo omits the uncommitted line" "$OUT" "uncommitted:"
expect_absent "no upstream configured → no upstream line" "$OUT" "upstream"

# --- output budget ----------------------------------------------------------
# Ten lines is the stated cap. This runs on every start, resume, clear and
# compact, so a regression here is a tax on every future session.
lines="$(printf '%s\n' "$OUT" | grep -c .)"
if [ "$lines" -le 10 ]; then
  _pass "output stays within the 10-line budget ($lines lines)"
else
  _fail "output stays within the 10-line budget" "got $lines lines"
fi

# --- dirty repo -------------------------------------------------------------

CASE_CWD="$WORK/dirty"
run_hook '{}'
expect "dirty repo → exit 0" 0 "$RC"
expect_match "reports uncommitted changes" "$OUT" "uncommitted: 2"

lines="$(printf '%s\n' "$OUT" | grep -c .)"
if [ "$lines" -le 10 ]; then
  _pass "dirty repo also stays within the budget ($lines lines)"
else
  _fail "dirty repo also stays within the budget" "got $lines lines"
fi

# --- detached HEAD ----------------------------------------------------------

CASE_CWD="$WORK/detached"
run_hook '{}'
expect "detached HEAD → exit 0" 0 "$RC"
expect_match "detached HEAD is labelled" "$OUT" "detached"

# --- the budget is about context, so width counts too ------------------------
# The line-count cap is blind to a 170-column subject that wraps to three rows.
mkrepo "$WORK/wide" main
printf 'v9\n' > "$WORK/wide/file.txt"
git -C "$WORK/wide" add file.txt
git -C "$WORK/wide" commit -q -m "$(printf 'a very long subject %.0s' 1 2 3 4 5 6 7 8 9 10)"

CASE_CWD="$WORK/wide"
run_hook '{}'
expect "long subject → exit 0" 0 "$RC"
widest="$(printf '%s\n' "$OUT" | awk '{ if (length($0) > m) m = length($0) } END { print m+0 }')"
if [ "$widest" -le 80 ]; then
  _pass "no line exceeds 80 columns ($widest)"
else
  _fail "no line exceeds 80 columns" "widest line is $widest"
fi

# --- upstream divergence, and the budget's worst case ------------------------

CASE_CWD="$WORK/ahead"
run_hook '{}'
expect "repo with an upstream → exit 0" 0 "$RC"
expect_match "reports the upstream ref" "$OUT" "upstream(origin/main)"
expect_match "reports the divergence" "$OUT" "ahead 1 / behind 0"

# Every optional line renders here, including the not-installed notice. The
# ceiling was 10 and is 11 because of that notice, which is a deliberate
# exception rather than headroom: it appears only while the harness is missing
# from the project, and it extinguishes itself the moment somebody acts on it.
# The steady state is pinned separately, two cases below, and is still 10.
lines="$(printf '%s\n' "$OUT" | grep -c .)"
if [ "$lines" -le 11 ]; then
  _pass "worst case (upstream + dirty + 5 commits + notice) fits the budget ($lines lines)"
else
  _fail "worst case (upstream + dirty + 5 commits + notice) fits the budget" "got $lines lines"
fi

# --- the not-installed notice, and its absence --------------------------------
# A brief that nagged about the install in every session of an installed
# project would be tuned out, and the rest of the brief with it.

expect_match "an uninstalled project is told so" "$OUT" "project rules not installed"
expect_match "and told the command that fixes it" "$OUT" "harnessctl init --scope project"

mkdir -p "$WORK/ahead/.claude"
printf '{"modules":["dev"]}\n' > "$WORK/ahead/.claude/harness-manifest.json"
CASE_CWD="$WORK/ahead"
run_hook '{}'
expect "an installed project → exit 0" 0 "$RC"
expect_absent "and says nothing about the install" "$OUT" "project rules not installed"
lines="$(printf '%s\n' "$OUT" | grep -c .)"
if [ "$lines" -le 10 ]; then
  _pass "the steady state is still within ten lines ($lines)"
else
  _fail "the steady state is still within ten lines" "got $lines lines"
fi

# --- a profile that cannot load -------------------------------------------
# 2026-11-30: harness-dev sat at "failed to load — Dependency archify is not
# installed" because archify was installed only for another project. Nothing in
# the session said so. The brief now names the plugin and the command, and
# only while the dependency is missing.

CFG="$WORK/cfg"; CACHE="$WORK/cfg/cache"
mkdir -p "$CACHE/harness-core/.claude-plugin" "$CACHE/harness-dev/.claude-plugin" \
         "$CACHE/harness-x/.claude-plugin" "$CACHE/archify" "$CACHE/superpowers"
printf '{"name":"harness-core"}\n' > "$CACHE/harness-core/.claude-plugin/plugin.json"
printf '%s\n' '{"name":"harness-dev","dependencies":["harness-core",{"name":"superpowers","marketplace":"claude-plugins-official"},"archify"]}' \
  > "$CACHE/harness-dev/.claude-plugin/plugin.json"
# The schema also accepts "name@marketplace" and "name@^range" strings.
printf '%s\n' '{"name":"harness-x","dependencies":["superpowers@claude-plugins-official","archify@^1.0"]}' \
  > "$CACHE/harness-x/.claude-plugin/plugin.json"
rec() { # <id> <dir> [scope] [projectPath]
  printf '"%s":[{"scope":"%s","projectPath":%s,"version":"1","installPath":"%s"}]' \
    "$1" "${3:-user}" "$( [ -n "${4:-}" ] && printf '"%s"' "$4" || printf null )" "$CACHE/$2"
}
mkcfg() { # <records…> — writes installed_plugins.json and an enabling settings.json
  local body="" r
  for r in "$@"; do body="${body:+$body,}$r"; done
  mkdir -p "$CFG/plugins"
  printf '{"version":2,"plugins":{%s}}\n' "$body" > "$CFG/plugins/installed_plugins.json"
  printf '%s\n' '{"enabledPlugins":{"harness-core@agent-harness":true,"harness-dev@agent-harness":true,"harness-x@agent-harness":true,"archify@agent-harness":true,"superpowers@claude-plugins-official":true}}' \
    > "$CFG/settings.json"
}
CORE="$(rec harness-core@agent-harness harness-core)"
DEV="$(rec harness-dev@agent-harness harness-dev)"
SUP="$(rec superpowers@claude-plugins-official superpowers)"
ARC="$(rec archify@agent-harness archify)"
brief() { run_hook '{}' CLAUDE_CONFIG_DIR="$CFG" CLAUDE_PROJECT_DIR="$WORK/clean" "$@"; }
CASE_CWD="$WORK/clean"

mkcfg "$CORE" "$DEV" "$SUP" "$ARC"; brief
expect "every dependency installed → exit 0" 0 "$RC"
expect_absent "every dependency installed → no load-failure line" "$OUT" "cannot load"

mkcfg "$CORE" "$DEV" "$SUP"; brief
expect "a missing dependency → exit 0" 0 "$RC"
expect_match "a missing dependency names the plugin and the command" "$OUT" \
  "harness-dev cannot load: claude plugin install archify@agent-harness"
widest="$(printf '%s\n' "$OUT" | grep 'cannot load' | awk '{ print length($0) }')"
if [ "${widest:-0}" -le 80 ]; then
  _pass "the incident line fits 80 columns (${widest:-0})"
else
  _fail "the incident line fits 80 columns" "got $widest"
fi

mkcfg "$CORE" "$DEV" "$SUP" "$(rec archify@agent-harness archify project /elsewhere)"; brief
expect_match "a dependency installed only for another project still counts as missing" "$OUT" \
  "harness-dev cannot load: claude plugin install archify@agent-harness"

mkcfg "$CORE" "$DEV" "$SUP" "$(rec archify@agent-harness archify project "$WORK/clean")"; brief
expect_absent "a dependency installed for this project is satisfied" "$OUT" "cannot load"

mkcfg "$CORE" "$DEV" "$SUP"
mkdir -p "$WORK/clean/.claude"
printf '%s\n' '{"enabledPlugins":{"harness-dev@agent-harness":false}}' > "$WORK/clean/.claude/settings.json"
brief
expect_absent "a plugin disabled by project settings is not reported" "$OUT" "cannot load"
rm -f "$WORK/clean/.claude/settings.json"

mkcfg "$CORE" "$DEV" "$ARC"; brief
expect_match "a missing cross-marketplace dependency is named with its marketplace" "$OUT" \
  "claude plugin install superpowers@claude-plugins-official"

mkcfg "$CORE" "$DEV" "$SUP" "$(rec archify@agent-harness archify managed)"; brief
expect_absent "a dependency installed at managed scope is satisfied" "$OUT" "cannot load"

X="$(rec harness-x@agent-harness harness-x)"
mkcfg "$CORE" "$X" "$SUP" "$ARC"; brief
expect_absent "name@marketplace and name@^range dependencies resolve when installed" "$OUT" "cannot load"
mkcfg "$CORE" "$DEV" "$X" "$SUP"; brief
expect_match "a ranged dependency is named without its range" "$OUT" "claude plugin install archify@agent-harness"
expect_absent "...and never as name@^range@marketplace" "$OUT" "@^"
n="$(printf '%s\n' "$OUT" | grep -c 'install archify@agent-harness')"
expect "two plugins missing the same dependency → one line" 1 "$n"

rm -rf "$CFG/plugins"; brief
expect "no records file → exit 0" 0 "$RC"
expect_absent "no records file → no load-failure line" "$OUT" "cannot load"
expect_match "...and the rest of the brief still prints" "$OUT" "branch:"

mkcfg "$CORE" "$DEV" "$SUP"
sed -i.bak 's/"version":2/"version":3/' "$CFG/plugins/installed_plugins.json"; brief
expect_absent "an unknown records format version → silent" "$OUT" "cannot load"
expect_match "...and the rest of the brief still prints" "$OUT" "branch:"

printf 'not json\n' > "$CFG/plugins/installed_plugins.json"; brief
expect "malformed records → exit 0" 0 "$RC"
expect_absent "malformed records → silent" "$OUT" "cannot load"

# HOME and CLAUDE_CONFIG_DIR both unset: run_hook always sets HOME, so call
# the hook directly. An informational hook must not die on set -u.
( cd "$WORK/clean" && env -i PATH="$PATH_SAVE" LC_ALL=C "$BASH_SAVE" "$HOOK" ) \
  > "$WORK/.stdout" 2> "$WORK/.stderr"; RC=$?
expect "HOME unset → exit 0" 0 "$RC"
expect_empty "HOME unset → nothing on stderr" "$(cat "$WORK/.stderr")"

mkcfg "$CORE" "$DEV" "$SUP"
NOJQ="$WORK/nojq-bin"; mkdir -p "$NOJQ"
for t in git awk wc tr cat sed grep head dirname basename; do
  tp="$(command -v "$t" 2>/dev/null)" && ln -sf "$tp" "$NOJQ/$t"
done
brief PATH="$NOJQ"
expect "no jq → exit 0" 0 "$RC"
expect_absent "no jq → no load-failure line" "$OUT" "cannot load"
expect_match "...and the rest of the brief still prints" "$OUT" "branch:"

verify_summary
