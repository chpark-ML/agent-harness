---
name: results-deck
description: "Use when work in this repo must become something people sit through — a deck, readout, demo, sprint or stakeholder review, release summary — even if nobody says 'slides'. Builds an outline whose every number traces to its run, then hands rendering to slides-grab. 한국어 트리거: '결과 발표자료 만들어줘', '실험 결과 슬라이드로', '발표용으로 정리', '연구 결과 정리해서 보여줘', '스테이크홀더 리뷰용으로 정리해줘'. 이 스킬 말고: 렌더링·디자인·편집·PDF 변환은 slides-grab 스킬, 노트 작성은 research-notes."
---

# results-deck

Turns artefacts into a **narrative**. It does not render — `slides-grab` does that far better, and this skill's output is that tool's input.

There is one reason this skill exists. **A results talk is where untraceable numbers get quoted.** The notes may record which run produced a table, but the moment it moves onto a slide the number survives and the evidence falls away. And then the audience quotes that number and decides things with it.

## Step 0 — What is being presented, and to whom

Two forks. Settle both before writing a slide.

**What.** One of two. Do not mix them.

- **Research results** — sourced from `FINDINGS.md` (what came to be believed), `experiment_plan.md` (how it was found out), `ARTIFACTS.md` (where it came from). If the note set does not exist, run `research-notes` first.
- **Development results** — sourced from the change history, PR bodies, release notes, benchmark output.

**To whom.** Everywhere else in this harness the reader is fixed: someone who did not watch the work and owns the project's vocabulary. A release readout or a stakeholder review is not that reader, and what changes is not the tone.

- **Peers who will build on it** — they own the vocabulary. Slide 4 gives the sample and the variance, slide 5 names what was overturned, in the terms the method is written in.
- **Deciders who will act on it** — they own the decision, not the vocabulary. The same two slides, stated as a bound on that decision: *"this holds down to 3 trials"* rather than *"σ = 0.4, n = 5"*.

**If nobody said which, ask.** The two failures are not symmetric — a peer deck shown to a decider is merely dense, while a decider deck shown to a peer has already thrown away the evidence they came for. **A room holding both is a peer room**, for that reason: the sprint review this skill is built for usually is one.

## Step 1 — Collect the evidence first

**Gather the numbers before writing any slides.** Reversed, you end up looking for numbers that fit the narrative, which is choosing evidence to match a conclusion already decided.

If `ARTIFACTS.md` exists, that is the list of quotable numbers. If it does not, build the table first — claim · the command that produced it · where the output is · date. A number not in that table does not go on a slide.

## Step 2 — The narrative

One claim per slide. The skeleton of a results talk:

```
1  what the problem was      (why this work happened — in Step 0's reader's language)
2  what was done             (the approach, one slide)
3  what was found            (the core result — the numbers gather here)
4  how much to believe it    (sample, variance, controls, how to reproduce)
5  what is not established    (limits, and results that were overturned)
6  next                      (one concrete action)
```

Do not drop 4 and 5, for either reader. **A talk with no overturned results reads as a talk where they were deleted** — the same reason `FINDINGS.md` preserves reversals. A negative result is a result. Step 0 changes their *form*, never their presence.

## Step 3 — The traceability check

Once there is a draft, check it by machine. That is not the same as reading it over.

```bash
harness-check-claims <deck.md> [ARTIFACTS.md]
```

It asks whether every number in the deck appears in the evidence file. A flagged number is one of two things — a figure nobody can reproduce, or a row missing from the evidence table. **Decide which before acting**: if the row is missing, add it; if the number cannot be reproduced, take it off the slide.

Years, dates, versions, list numbers, slide references, identifiers shaped like `ADR-0008`, link targets, inline code and HTML comments are excluded by the checker itself. Only the remaining exceptions — a bare number after a word, like `bash 5` — get a `<!-- no-claim -->` on that line. **Never use `<!-- no-claim -->` to let an unsupported number through.** The moment you do, the check becomes decoration.

**Do not hand a draft that fails the check to the renderer.**

## Step 4 — Hand off to rendering

If the `slides-grab` skills are available in this host, pass the outline to them (`slides-grab-plan` → `slides-grab-html` → `slides-grab-export`). If they are absent, hand over the checked outline and report the missing renderer. In Claude Code, `harnessctl doctor` prints the install command; in Codex, use the host's supported renderer setup and do not invoke unavailable skills. This skill ends here — design, layout and PDF are not rebuilt.

## What this skill does not do

- Render or design slides.
- Put an approximate number on a slide because the evidence table has no row for it.
- Drop the limits section. If space is short, shorten a different slide.
