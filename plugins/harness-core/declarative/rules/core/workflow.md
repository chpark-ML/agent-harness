---
description: Branch, commit and PR conventions, plus the harness-gap loop. Catch-all — applies to every session.
paths: ["**/*"]
---

# Workflow — catch-all rules

**Precedence:** `CLAUDE.md` ⊂ this file ⊂ domain rules ⊂ skills and agents; narrower scope wins. Reinstalling [agent-harness](https://github.com/chpark-ML/agent-harness) replaces this file; edit the upstream source.

## R1 — A finished unit of work becomes a PR

Create a PR when the user requests it or a cohesive change is finished. A single-file typo, one-line fix or throwaway exploration needs no commit or push unless requested. Split unrelated changes. `pr-create` runs the procedure.

- Branch first; never push directly to the default branch or force-push.
- Branch: `{feat,fix,chore}-<slug>`, with no `/`.
- PR title: `[<slug>] <description>`, at most 70 characters; do not repeat the type.
- PR body: motivation → changes → verification → notes.
- When a non-interactive push needs approval, stop; do not retry or bypass the permission policy. Unattended publishing requires the project's explicit authorization.

## R2 — Commits

Start the subject with a verb; use the body to explain why. Split commits by meaning. No AI attribution in commits or PRs; references to tools and filenames are fine.

## R3 — Harness gap detection

Follow `CLAUDE.md` §5. A new rule needs two occurrences and must apply unchanged across projects, domains and stacks.

## R3.1 — Retro immediately after a merge

Review corrections, repeated commands, direction changes and unstated assumptions against R3. If nothing qualifies, report `retro: no new harness gaps`.

## R4 — Self-check before opening a PR

- Status and diff contain only this work's files.
- Commits follow R2; title and body follow R1.
- The project's applicable checks ran and their actual results are reported. If none applies, state what was checked by hand.

## R5 — Verify diagnostics before they enter a plan

Verify the numeric or structural claims that decide the design and record the command and result beside each. Revise the plan when they disagree; skip incidental observations.
