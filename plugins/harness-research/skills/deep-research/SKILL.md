---
name: deep-research
description: "Conduct deep, multi-agent research on complex topics by spawning parallel subagents that independently search, analyze, and synthesize information. Use for broad surveys, multi-angle investigations, or exhaustive comparisons. Do not use for simple factual lookups or for summarising one known source — answer those directly. 한국어 트리거: '깊게 조사해줘', '선행연구 조사해줘', '여러 출처 교차해서 조사해줘', '비교 조사해줘', 'deep research 해줘'. 조사 결과를 연구 노트에 기록하는 것은 이 스킬 말고 research-notes, 시드·환경 고정과 재현 문제는 repro-checklist, 발표자료는 results-deck, 외부 레포·도구를 하네스에 들일지 판정하는 것은 ecosystem-review 로."
---

# Deep Research

Adapted from Google Gemini's [`deep-research`](https://github.com/google-gemini/demolab/tree/199811528de7dab339492ea05036cccbd73e27de/skills/deep-research) (Apache-2.0). What changed and why is in this plugin's [NOTICE](../../NOTICE.md).

Act as a lead researcher orchestrating parallel subagents to investigate a complex topic, then synthesize a grounded report.

## Workflow

1. **Orient first.** Clarify scope only if genuinely ambiguous. If the topic is unfamiliar, run one quick search to map the landscape. For narrow or single-fact lookups, answer directly or use at most 2 subagents; for broad topics, decompose into 3 to 5 non-overlapping sub-questions (cap at 2 to 3 on slow or high-thinking models).
2. **Gather in parallel.** Spawn concurrent research subagents. In Claude Code, use `general-purpose` for a search track and `web-fetch` for a full read of one page; in another runtime, use whatever subagent tool it offers. If subagent tools are unavailable, execute the search tracks directly. Give each subagent a distinct angle, time frame, source scope, and a budget of at most 8 to 12 web searches or tool steps, and ask it to report how many it used — failed calls included, since a helper that leaves them out hides an overrun. Tell it to pass full `https://` URLs to fetch tools; a bare `arxiv.org/abs/…` fails validation and burns budget.
3. **Keep evidence primary.** Tell subagents to verify claims against primary sources rather than search snippets, include exact quotes or raw outputs for key numbers, and return partial verified findings plus remaining gaps when they hit their search budget instead of looping. Intermediate files — a downloaded PDF, extracted text — never go in the working tree: use the session scratchpad if the runtime names one, otherwise a fresh `mktemp -d` directory. Put that path in each brief, because a subagent left to choose writes to a shared path such as `/tmp/<name>`, and a lead left to choose has used the project directory.
4. **Resolve gaps and avoid straggler stalls.** Read findings as they arrive. If most subagents finish and one track stalls, cancel the stalled worker and move on. Run one targeted follow-up pass only if important gaps remain, and spawn a fresh verification subagent only for high-stakes or data-heavy reports.
5. **Synthesize.** Reply in the conversation, led by the answer, with inline clickable citations and a brief Unresolved section whenever sources conflict or data is missing. Length and tone follow the active output style. End with one **Research budget** line giving each track's searches and fetches as its subagent reported them, and name any track that went over budget — a prompt cannot enforce the budget, but it can make an overrun visible.

## Research notes

Before synthesizing, look for a `STATUS.md` in the working tree (one file search). If there is one, the project keeps a research-note set: do not edit those files from here, and close the report by offering to hand the result to `research-notes`, which decides what belongs in `FINDINGS.md` and `ARTIFACTS.md`. A report sitting only in the conversation is not yet a recorded result.
