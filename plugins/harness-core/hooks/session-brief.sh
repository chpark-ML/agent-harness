#!/bin/bash
# session-brief — inject a compact repo-state brief at session start.
#
# catches  nothing — informational. Prints a repo-state brief at session start
# scope    SessionStart (startup, resume, clear, compact)
# bypass   n/a — it never blocks
#
# stdout becomes session context. This runs on every start, resume, clear and
# compact, so verbosity here is a recurring tax paid on every session of the
# project's life; the output is deliberately capped at roughly ten lines and
# carries only facts the model would otherwise spend a tool call to learn.
#
# Informational: always exits 0, never blocks a session.

set -uo pipefail

# Resolve the toplevel once and address git through it, matching the other
# informational hook — the session may start in a subdirectory.
root="$(git rev-parse --show-toplevel 2>/dev/null)" || exit 0
[ -n "$root" ] || exit 0

branch="$(git -C "$root" branch --show-current 2>/dev/null)"
[ -z "$branch" ] && branch="(detached: $(git -C "$root" rev-parse --short HEAD 2>/dev/null))"

echo "[session-brief] repo state"
echo "- branch: ${branch}"

upstream="$(git -C "$root" rev-parse --abbrev-ref --symbolic-full-name '@{upstream}' 2>/dev/null || true)"
if [ -n "$upstream" ]; then
  counts="$(git -C "$root" rev-list --left-right --count "HEAD...$upstream" 2>/dev/null || true)"
  if [ -n "$counts" ]; then
    ahead="$(echo "$counts" | awk '{print $1}')"
    behind="$(echo "$counts" | awk '{print $2}')"
    if [ "$ahead" != "0" ] || [ "$behind" != "0" ]; then
      echo "- upstream(${upstream}): ahead ${ahead} / behind ${behind}"
    fi
  fi
fi

dirty="$(git -C "$root" status --porcelain 2>/dev/null | wc -l | tr -d ' ')"
[ "$dirty" != "0" ] && echo "- uncommitted: ${dirty} files"

# The rule files only load at project scope, so a machine-wide install leaves
# every new repository without them and nothing says so. This line is the whole
# remedy: it costs one line when the install is missing and nothing when it is
# not, and the agent reading it can offer to run the command.
#
# It reports; it does not install. A SessionStart hook fires in whatever
# directory you happened to open — including a repository you cloned for five
# minutes — and writing rules, settings and a .gitignore line into someone
# else's tree is not a thing a guard does uninvited. It would not even help:
# settings and plugins load at session start, so anything written here applies
# from the next session, which is exactly when being told would have worked too.
[ -f "$root/.claude/harness-manifest.json" ] \
  || echo "- harness: project rules not installed (harnessctl init --scope project)"

# A harness profile whose dependency is not installed where this session can
# see it fails to load, and Claude Code says so only inside /plugin. On
# 2026-11-30 that hid a whole profile behind what looked like a routing problem.
# Claude Code's own records answer it in two jq calls; asking the CLI costs
# ~0.8 s per session. The records format is undocumented, so anything
# unexpected — no jq, no file, another version, bad JSON — prints nothing
# rather than a guess. Presence only: version ranges are the CLI's business.
cfg="${CLAUDE_CONFIG_DIR:-${HOME:-}/.claude}"
records="$cfg/plugins/installed_plugins.json"
proj="${CLAUDE_PROJECT_DIR:-$root}"
json_or_empty() { if [ -f "$1" ]; then cat "$1" 2>/dev/null; else echo '{}'; fi; }
# Same wrapper as the guards: on Windows jq ends lines with CR, and a manifest
# path that keeps it fails the -f test below without a word.
jq() { local rc; command jq "$@" | tr -d '\r'; rc=${PIPESTATUS[0]}; return "$rc"; }
if type -P jq >/dev/null 2>&1 && [ -f "$records" ]; then
  # Line 1: every installed id this session can see. Then one manifest path per
  # enabled harness plugin, from its narrowest applicable scope.
  plan="$(jq -r --arg proj "$proj" \
      --argjson u "$(json_or_empty "$cfg/settings.json")" \
      --argjson p "$(json_or_empty "$proj/.claude/settings.json")" \
      --argjson l "$(json_or_empty "$proj/.claude/settings.local.json")" '
    select(.version == 2)
    | (($u.enabledPlugins // {}) + ($p.enabledPlugins // {}) + ($l.enabledPlugins // {})) as $on
    | [.plugins | to_entries[] | .key as $id | .value[]
        | select(.scope == "user" or .scope == "managed"
                 or ((.scope == "project" or .scope == "local") and .projectPath == $proj))
        | {id: $id, path: .installPath,
           rank: ({"local": 0, "project": 1, "user": 2, "managed": 3}[.scope])}] as $apply
    | ($apply | map(.id) | unique | tojson),
      ($apply | map(select((.id | endswith("@agent-harness")) and $on[.id] == true))
              | group_by(.id)[] | min_by(.rank) | .path + "/.claude-plugin/plugin.json")
  ' "$records" 2>/dev/null)"
  have="$(printf '%s\n' "$plan" | head -1)"
  manifests=()
  while IFS= read -r m; do
    [ -f "$m" ] && manifests+=("$m")
  done <<EOF
$(printf '%s\n' "$plan" | tail -n +2)
EOF
  if [ -n "$have" ] && [ "${#manifests[@]}" -gt 0 ]; then
    jq -r --argjson have "$have" '
      (.name // "a harness plugin") as $n
      | (.dependencies // [])[]
      | (if type == "string"
         then (split("@") | map(select(startswith("^") | not))) as $p
              | $p[0] + "@" + ($p[1] // "agent-harness")
         else .name + "@" + (.marketplace // "agent-harness") end) as $dep
      | select(($have | index($dep)) == null)
      | "\($dep)\t\($n)"
    ' "${manifests[@]}" 2>/dev/null \
      | awk -F '\t' '!seen[$1]++ { print "- harness: " $2 " cannot load: claude plugin install " $1 }'
  fi
fi

echo "- recent commits:"
# Truncate the subject so a rendered line fits 80 columns (2 indent + 7 hash +
# 1 space + 66 = 76). The budget is about how much context this costs, and a
# 170-column subject wraps to three rows however few logical lines it is.
git -C "$root" log -5 --pretty='  %h %<(66,trunc)%s' 2>/dev/null

exit 0
