---
description: Code-review conventions for product/service development — what counts as a review-worthy changeset, the language-agnostic reviewer checklist, and how findings are reported.
paths: ["**/*"]
---

# Dev — code review

**Precedence:** `CLAUDE.md` ⊂ [workflow](../workflow.md) ⊂ this file ⊂ skills and agents; narrower scope wins.

`pr-review` applies this checklist to an open PR. A commit range before merge is `requesting-code-review`; responding to feedback is `receiving-code-review`.

## R0 — Implementation checkpoints

- Before adding logic, name the observable user result and the data or state shape. `harness-dev:engineering` has procedures for performance, impact analysis, migrations and handoffs.
- Validate at boundaries, give mutable state one owner and check retries against partial prior state. Prefer a smaller interface.
- Migrate owned internal callers before deleting their old API; honor external contracts.
- Verify each unit before building on it. If two fixes fail while assuming the same fact, write down and test that premise.
- Tests should catch broken behavior and survive changes to the internals.

## R1 — What counts as a review unit

Use workflow R1's unit boundary. Split a change that needs unrelated explanations. Honor an explicit review request, however small.

## R2 — Reviewer checklist

- [ ] Every changed line serves the stated intent; unrelated cleanup is separate.
- [ ] Tests or other applicable checks cover the change, or the body explains their absence.
- [ ] Boundary inputs, repeated calls, failing dependencies and partial failures are handled.
- [ ] No helpers, flags, configuration or branches are added for future work.
- [ ] The body describes changes to behavior, contracts, defaults and performance.
- [ ] New dependencies are justified against standard-library and existing alternatives.

Do not repeat style or lint checks already handled by tooling.

Before commit, remove authorized dead code, scaffolding and redundant comments; a comment is not a reason to keep a workaround. Prove the changed public path and refresh applicable checks when the patch changes.

## R3 — How to report findings

Separate blocking findings from suggestions, ordered by impact. Each needs `file:line`, what breaks and a concrete fix; if no breakage can be named, it is not blocking. Ask the author for the rationale where a dependency or design choice needs judgment.
