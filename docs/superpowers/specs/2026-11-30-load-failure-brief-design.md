# session-brief: a profile that cannot load says so — design

Status: approved 2026-11-30 (owner: "진행해" on approach B). Date: 2026-11-30.

## Intent

On 2026-11-30 the owner's user-scope `harness-dev` sat at *failed to load —
Dependency "archify@agent-harness" is not installed* because `archify` was
installed only at project scope for another worktree. Nothing in the session
said so; the visible symptom was a skill (`ecosystem-review`) that never fired,
which reads like a routing problem. Ledger: the reinstall-differs-from-fresh-
install axis, occurrence 3; detection side, occurrence 1. The owner's request
is the admission basis.

Goal: one brief line, only while a harness profile cannot load for a missing
dependency, naming the command that fixes it. Non-goals: installing anything
(the brief reports, as its not-installed notice already does); version-range
checks; plugins outside `agent-harness`. Anti-goal: a line in healthy sessions,
or a false alarm that teaches people to skip the brief.

## Approaches

| | What | Cost | Verdict |
|---|---|---|---|
| A | `claude plugin list --json` from the hook | **0.78–0.82 s** per session start (3 runs, 2026-11-30), and the CLI re-entered from inside a session | Rejected |
| **B** | Read `installed_plugins.json`, each plugin's `plugin.json` and `enabledPlugins` with jq | two jq calls | **Picked** |
| C | Check in the background, show it next session | stale by design, more moving parts | Rejected |

B's accepted risk: `installed_plugins.json` is an undocumented internal format
(`version: 2` today). If it changes, the check goes quiet rather than wrong.

## Design

- Config dir `${CLAUDE_CONFIG_DIR:-$HOME/.claude}`; project `${CLAUDE_PROJECT_DIR:-<git toplevel>}`.
- A record applies when `scope == "user"`, or `scope` is `project`/`local`
  with `projectPath` equal to the project. Where several apply to one plugin,
  local > project > user picks the `installPath` read for dependencies.
- Enabled = `enabledPlugins[id] == true` after merging user, project, local
  settings (later wins). Only enabled `*@agent-harness` plugins are checked.
- Dependency ids: a bare string → `<name>@agent-harness`; an object →
  `<name>@<marketplace>` (default `agent-harness`). Satisfied when any
  applicable record exists for that id. Presence only, no version ranges.
- Output, per missing dependency: `- harness: <plugin> cannot load: claude plugin install <dep>`.
- Silent on: no jq, no records file, `version != 2`, malformed JSON. Always exit 0.

## Verification

New cases in `verify-session-brief.sh`: healthy, missing dependency, dependency
only in another project's scope (the incident), dependency in this project's
scope, dependent disabled by project settings, cross-marketplace dependency
missing, no records file, no jq, malformed records, unknown format version, and
the line fits 80 columns. Hook runtime measured before and after. Core version
bump, `docs/hooks/session-brief.md`, published totals.
