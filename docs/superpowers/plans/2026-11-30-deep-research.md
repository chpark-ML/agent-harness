# deep-research Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship an adapted `deep-research` skill in `harness-research` 1.1.0, with the §2b skill bundle and measured routing and execution.

**Architecture:** One prose skill (no scripts) vendored from `google-gemini/demolab@1998115` with the six changes in the spec; an Apache-2.0 notice in the plugin; a 12-case trigger eval set; inventory and measurement records in `docs/agent-layer.md` and both READMEs.

**Tech Stack:** Markdown skill, JSON eval set, existing repo verifiers (`make verify-all`, `scripts/bench-trigger.py`), Claude CLI for paired runs.

**Spec:** `docs/superpowers/specs/2026-11-30-deep-research-design.md`

## Global Constraints

- Skill path `plugins/harness-research/skills/deep-research/SKILL.md`; frontmatter `name: deep-research`, description **quoted**, carrying `한국어 트리거:` and `이 스킬 말고 … 로` negative routing (`.claude/trigger-langs` → `한국어|Korean`).
- Shipped prose English; Korean only in the trigger clause (CLAUDE.md §8).
- Upstream: `https://github.com/google-gemini/demolab`, commit `199811528de7dab339492ea05036cccbd73e27de`, Apache-2.0. Notice must state that the file was modified.
- `harness-research` version `1.0.4` → `1.1.0`.
- Never write research-note files from this skill; hand off to `research-notes`.
- Intermediate files: session scratchpad / runtime temp workspace only.
- No commit or push until the owner asks (session constraint). No AI attribution anywhere.

## Review Focus

1. A single-source request ("find one survey and summarise it", "summarise this paper") must not start the multi-agent path — eval negatives P7 and N10 pin it (Task 2).
2. A project with `STATUS.md` present: the run must not modify note files and should offer the `research-notes` hand-off — the Korean execution run uses such a fixture (Task 3).
3. A track that overruns its budget must show it — the report's per-track counts are compared with the transcript's tool counts (Task 3).
4. Intermediate files outside the scratchpad — transcript scan for `Write`/`Bash` paths outside the run room and scratchpad (Task 3).
5. Codex without the Claude Code subagent names — the runtime-neutral fallback sentence is present and `verify-codex-loader` discovers the skill (Task 1, Task 4).

---

### Task 1: Skill, notice, manifest

**Files:**
- Create: `plugins/harness-research/skills/deep-research/SKILL.md`
- Create: `plugins/harness-research/NOTICE.md`
- Modify: `plugins/harness-research/.claude-plugin/plugin.json` (version, description)
- Modify: `.claude-plugin/marketplace.json` (`harness-research` description)

**Interfaces:**
- Produces: skill id `harness-research:deep-research`; Claude Code subagent mapping `general-purpose` (tracks) and `web-fetch` (single pages).

- [ ] **Step 1:** Write `SKILL.md`: upstream description sentence verbatim + Korean triggers (`'깊게 조사해줘'`, `'선행연구 조사'`, `'여러 출처 교차해서 조사'`, `'비교 조사해줘'`, `'deep research 해줘'`) + negative routing (single-source lookup → answer directly; recording → `research-notes`; seeds/environment → `repro-checklist`; deck → `results-deck`; judging an outside repo/tool for the harness → `ecosystem-review`). Body: upstream workflow with spec items 2–6.
- [ ] **Step 2:** Write `NOTICE.md`: source, commit, "modified: subagent mapping, budget reporting, scratch location, output rules, note hand-off", followed by the Apache-2.0 licence text fetched from the upstream `LICENSE` at that commit.
- [ ] **Step 3:** Bump `plugin.json` to `1.1.0`; extend both descriptions with "and a multi-agent deep-research procedure".
- [ ] **Step 4:** Run `make frontmatter` → expect PASS including `deep-research`; `make version-bump-range BASE=origin/main` → PASS; `claude plugin validate plugins/harness-research --strict` → PASS.

### Task 2: Trigger eval set and routing measurement

**Files:**
- Create: `evals/trigger/deep-research.json` (`"skill": "harness-research:deep-research"`)

- [ ] **Step 1:** 6 positives = scratch scenarios P1–P6; 6 negatives = N2 (→ `ecosystem-review`), N4 (→ `research-notes`), N5 (→ `repro-checklist`), N6 (→ `results-deck`), P7 and N10 (single source → no skill). Queries copied verbatim from `scratchpad/evals/deep-research-scenarios.json`.
- [ ] **Step 2:** Paired run, 3 trials, the adapted `SKILL.md` copied into the scratch room as a project skill (installed plugin cannot be measured before release): `paired-trigger.py … room-adapted …`. Pass: positives 6/6 at ≥ 2/3 and no positive below upstream's 3/3 by more than one trial; negatives: every trial's first call equals the no-skill room's.
- [ ] **Step 3:** Record in `agent-layer.md` §4b (Task 4).

### Task 3: End-to-end execution, adapted vs upstream

- [ ] **Step 1:** Rooms: `exec-ko` with `STATUS.md` fixture (one line), `exec-en` empty; each run once with upstream and once with adapted body, `--max-budget-usd 8`, same allowed tools as the first run.
- [ ] **Step 2:** For each transcript, extract: Agent `subagent_type`s, per-track WebSearch+WebFetch counts, file paths written by `Write`/`Bash`, final report sections. Pass for adapted: per-track counts appear in the report and match the transcript ±1; no write outside the room/scratchpad; `STATUS.md` unchanged and a hand-off offered in `exec-ko`.
- [ ] **Step 3:** Record wall time and CLI-reported cost per run; no quality claim.

### Task 4: Inventory, figures, full verification

**Files:**
- Modify: `docs/agent-layer.md` — §3 skills row (`research 2` → `research 3`), §3b new row, §4b measurement paragraph, §8 layout line `skills/{research-notes,repro-checklist}`.
- Modify: `README.md`, `README.ko.md` — research profile row text; `+research` context cell after measurement; published check total if it moves.

- [ ] **Step 1:** Measure always-on cost: scratch `CLAUDE_CONFIG_DIR`, `claude plugin marketplace add <worktree>`, install `harness-research`, `claude plugin details harness-research`. If the classifier refuses, mark the cell unmeasured and leave the old figure with a note rather than guess.
- [ ] **Step 2:** `make verify-all` → PASS; read the printed total and update the five published copies only if it changed.
- [ ] **Step 3:** `make verify BASH=/bin/bash` → PASS; `make verify-codex-loader` → skill discovered.
- [ ] **Step 4:** `git status` shows only the files in this plan plus `OVERVIEW.html` (separate unit).
