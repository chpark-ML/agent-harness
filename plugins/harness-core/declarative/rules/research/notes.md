---
description: Five-document research-note discipline (STATUS / experiment_plan / FINDINGS / ARTIFACTS / review_log) — which file is the entry point, which are append-only, and which may be rewritten.
paths: ["**/*"]
---

# Research — note discipline

**Precedence:** `CLAUDE.md` ⊂ [workflow](../workflow.md) ⊂ this file ⊂ skills and agents; narrower scope wins.

One directory per research project; the project chooses its path. `research-notes` maintains these files.

| Rule | Document | Updates |
|---|---|---|
| R1 | `STATUS.md` — the only session entry point | rewrite current state |
| R2 | `experiment_plan.md` — chronological ledger | append only |
| R3 | `FINDINGS.md` — established conclusions and reversals | rewrite; preserve reversals |
| R4 | `ARTIFACTS.md` — claim-to-evidence map | add rows and correct paths |
| R5 | `review_log.md` — checkpoint history | append only |

- **R1** Dated current state, work in flight and next actions, sufficient to resume a session. History goes in the ledger; keep no second current-state document.
- **R2** Numbered intent → setup → result entries; correct an earlier one in a new entry. Setup records the command, configuration, revision and inputs (`repro-checklist`). Interpretation goes in FINDINGS.
- **R3** What is established now and the controls it passed. An overturned conclusion leaves the current table but stays recorded with the evidence that reversed it.
- **R4** Before publishing a number, record its claim, producing run or command, durable output path and date, logs included. Session temp files are not durable; an untraceable number is not an established result.
- **R5** Dated checkpoints. First classify the previous action items as resolved, open or regressed; then add new findings.
