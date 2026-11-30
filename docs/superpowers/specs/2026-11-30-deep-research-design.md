# deep-research — design

Status: approved 2026-11-30 (owner: "진행해봐" on approach A). Date: 2026-11-30.

> Dated design record. Figures below describe the scratch runs of 2026-11-30;
> [`agent-layer.md`](../../agent-layer.md) is the source of truth for current numbers.

## Intent

The owner asked to bring Google Gemini's `deep-research` skill
([`google-gemini/demolab`](https://github.com/google-gemini/demolab/tree/199811528de7dab339492ea05036cccbd73e27de/skills/deep-research),
commit `1998115`, Apache-2.0, published 2026-11-27) into the harness, on the
research side. The harness has no seat for *researching outside sources and
synthesising them*: `harness-research` covers experiment notes and
reproducibility, and the closest record is the risk at `agent-layer.md` §7 that
reading-and-synthesis research leaves the five-document set thin. The owner's
request is the admission basis ([ADR-0015](../../adr/0015-pstack-native-integration.md)
precedent); no two-incident history is claimed.

## What was measured before deciding

- **Body.** One 21-line `SKILL.md`, no scripts, `LICENSE` present. The demolab
  plugin also ships `gemini-frontend-design`, which would land on
  `harness-frontend` seats — so the whole plugin is not a candidate.
- **Routing, upstream description unchanged** (17 scenarios × 3 runs, paired
  rooms with and without the skill, `scripts/bench-trigger.py`'s
  `first_tool_call`, Opus high, user-scope `harness-dev` 1.3.0). Six broad
  research requests: **18/18** with, **0/18** without (Fisher exact
  p ≈ 2×10⁻¹⁰); without the skill they opened `ToolSearch`, i.e. no skill
  held the seat. Ten neighbour requests: identical first calls in both rooms,
  **30/30** — no seat taken (95% upper bound on displacement ≈ 10%). One
  label was wrong: "find one recent survey and summarise it" stayed a direct
  search (0/3), which is the right call for a single-source lookup; it moves to
  the negatives. `engineering` was absent from that room, so that boundary is
  unmeasured.
- **Execution, upstream body, n = 1** (LLM-as-a-judge bias topic, Korean).
  4 `general-purpose` tracks in parallel plus one `web-fetch` verifier — the
  Antigravity subagent names mapped without help. Primary-source checking
  caught a wrong snippet figure. Defects: one track used **14** searches/fetches
  against a stated budget of 10; a subagent wrote `/tmp/pl_out/pl.txt` outside
  the workspace; the "2-sentence summary" ran to 4 sentences; there is no
  "session Artifact Directory Path" in Claude Code, so the report went to chat.
  Wall time 2 min 50 s, `total_cost_usd` 1.60 as reported by the CLI.

## Approaches

| | What | Trade-off | Verdict |
|---|---|---|---|
| **A** | Vendor the body into `harness-research`, change only what measurement showed broken or absent in Claude Code | We own a 21-line file; upstream changes need a manual diff | **Picked** |
| B | A, plus writing results into `FINDINGS.md` / `ARTIFACTS.md` | Touches the five-document invariant and `research-notes`' seat; the §7 risk says "when a real case appears" and none has | Held |
| C | Depend on the upstream folder, pinned (`archify` shape) | Cheapest, but none of the defects above can be fixed and the house description conventions cannot be applied | Rejected |

## Design (A)

New `plugins/harness-research/skills/deep-research/SKILL.md`:

1. **Description** keeps upstream's sentence (it routed 18/18 and 30/30) and
   appends the house conventions: Korean trigger examples and negative routing
   naming `research-notes`, `repro-checklist`, `results-deck`,
   `ecosystem-review` and `engineering`.
2. **Subagents** — runtime-neutral wording with the Claude Code mapping
   named: search tracks as `general-purpose`, single-page reads as `web-fetch`;
   elsewhere whatever subagent tool exists, otherwise run tracks directly. The
   same file is delivered to Codex ([ADR-0016](../../adr/0016-codex-workflows.md)).
3. **Budget made visible** — keep 8–12 per track, and require the final report
   to list each track's actual search/fetch count, so an overrun is seen rather
   than silent. Prose cannot enforce it; it can expose it.
4. **Intermediate files** go to the session scratchpad (or the runtime's
   temporary workspace), never a shared path like `/tmp/<name>`.
5. **Output** — reply in chat, led by the answer, with inline citations and an
   Unresolved section. Drop "Simplified Technical English" and the fixed
   2-sentence rule: the active output style governs prose. If a research-note
   set exists (`STATUS.md`), offer to hand the result to `research-notes`;
   never write the note files from this skill.
6. Keep upstream's workflow otherwise: orient, 3–5 non-overlapping tracks,
   primary evidence with exact quotes for key numbers, cancel stalled tracks,
   one follow-up pass, a verifier only for high-stakes or data-heavy reports.

Also: `plugins/harness-research/NOTICE.md` (Apache-2.0 notice, statement of
changes, licence text), `harness-research` 1.0.4 → 1.1.0, the trigger eval set
`evals/trigger/deep-research.json`, and the inventory documents
(`README*.md`, `agent-layer.md` §3 count, §3b row, §4b measurement).

## Verification

1. Repository gates locally (`make check`-equivalent targets, Linux check,
   Codex loader) — GitHub Actions is not relied on.
2. Always-on cost by `claude plugin details` in a scratch `CLAUDE_CONFIG_DIR`,
   against the ~3,191 tok headroom.
3. Routing re-run of the 17-scenario set with the adapted description, paired
   with the no-skill room. Pass: positives ≥ the upstream 6/6 at 3/3, all
   negative trials keep their first call. The `engineering` boundary needs
   user-scope `harness-dev` ≥ 1.5; if the room still has 1.3.0, that row is
   reported as unmeasured.
4. Execution, adapted vs upstream, one Korean and one English topic each.
   Checked: per-track counts appear in the report, nothing written outside the
   scratchpad, subagent types as intended. **No quality claim** — that needs
   blind grading, which is out of scope.

## Left to the builder

Exact Korean trigger wording; how much of upstream's prose survives verbatim
(prefer verbatim where unchanged); the eval set's final wording.
