# session-brief load-failure line Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `session-brief` prints one line per missing dependency of an enabled `@agent-harness` plugin, and nothing otherwise.

**Architecture:** One new block in `plugins/harness-core/hooks/session-brief.sh`: jq call 1 reads `installed_plugins.json` plus merged `enabledPlugins` and emits the applicable installed ids and the chosen `installPath`s; jq call 2 reads those plugins' `plugin.json` files and emits missing dependency lines.

**Tech Stack:** bash 3.2, jq (CLAUDE.md §3), `_verify-lib.sh`.

**Spec:** `docs/superpowers/specs/2026-11-30-load-failure-brief-design.md`

## Global Constraints

- bash 3.2 + jq only; informational hook — always exit 0, never stderr noise on the healthy path.
- Config dir `${CLAUDE_CONFIG_DIR:-$HOME/.claude}`; project `${CLAUDE_PROJECT_DIR:-$root}`.
- Line copy, exactly: `- harness: <plugin-name> cannot load: claude plugin install <dep-id>`.
- Silent on: no jq, no records file, `.version != 2`, malformed JSON.
- `harness-core` 1.27.1 → 1.28.0.

## Review Focus

1. Healthy machines must see no new line — pinned by the "all deps installed" case.
2. A dependency installed only for another project must still be reported — the incident case.
3. A plugin disabled in project settings must not be reported even if user settings enable it — merge order case.
4. Odd records (unknown version, malformed JSON, missing file, no jq) must leave the rest of the brief intact — four silent cases also assert `branch:` is printed.
5. The line must fit 80 columns for a typical id — width case.

---

### Task 1: Verifier cases (RED)

**Files:** Modify `plugins/harness-core/scripts/verify-session-brief.sh` (append before `verify_summary`).

- [ ] **Step 1:** Add `mkcfg <dir> <records-json> <user-settings-json>` writing `<dir>/plugins/installed_plugins.json`, `<dir>/settings.json`, and plugin manifests at `<dir>/cache/<name>/.claude-plugin/plugin.json` for `harness-core` (no deps) and `harness-dev` (`["harness-core", {"name":"superpowers","marketplace":"claude-plugins-official"}, "archify"]`); records point `installPath` at those dirs.
- [ ] **Step 2:** Cases (each also `expect … 0 "$RC"`), run in `$WORK/clean` with `CLAUDE_CONFIG_DIR` and `CLAUDE_PROJECT_DIR=$WORK/clean`:
  - all of harness-core, harness-dev, archify, superpowers at user scope → `expect_absent … "cannot load"`
  - archify absent → `expect_match … "harness-dev cannot load: claude plugin install archify@agent-harness"`
  - archify only `scope:"project"` for `/elsewhere` → same match
  - archify `scope:"project"` for `$WORK/clean` → absent
  - as missing-archify, plus `$WORK/clean/.claude/settings.json` `{"enabledPlugins":{"harness-dev@agent-harness":false}}` → absent
  - superpowers absent → match `superpowers@claude-plugins-official`
  - no records file / `{"version":3,...}` / `not json` → absent and `expect_match … "branch:"`
  - missing-archify with a PATH lacking jq → absent, `branch:` present
  - missing-archify line width ≤ 80
- [ ] **Step 3:** `bash plugins/harness-core/scripts/verify-session-brief.sh` → the match cases FAIL (feature missing); absent cases pass.

### Task 2: Hook block (GREEN), docs, version

**Files:** Modify `plugins/harness-core/hooks/session-brief.sh` (before "recent commits"), `docs/hooks/session-brief.md`, `plugins/harness-core/.claude-plugin/plugin.json`.

- [ ] **Step 1:** Implement the block per Architecture; record choice local > project > user per id.
- [ ] **Step 2:** Verifier → all PASS under `bash` and `/bin/bash`.
- [ ] **Step 3:** Time the hook on this machine, 5 runs each, `main`'s hook vs this one (`/usr/bin/time -p`), record medians.
- [ ] **Step 4:** Doc section "Load failures" (what, why, silent cases, the format risk); core 1.28.0.
- [ ] **Step 5:** `make verify-all` → republish the check total; `make verify BASH=/bin/bash` → PASS; agent-layer §3 hook row unchanged (no new hook).
