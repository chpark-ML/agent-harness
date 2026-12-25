---
name: manuscript-audit
description: "Use before submitting or revising a paper, to trace a LaTeX or Markdown draft's numbers, tables and figures to their runs and its citations to the sources. Reports a ranked list; never edits the draft. 한국어 트리거: '논문 수치 검증해줘', '논문이랑 코드 정합성 봐줘', '이 표 어디서 나온 거야', '투고 전에 숫자 점검', '인용 원문 대조'. 이 스킬 말고: 발표자료는 results-deck, 결과 기록은 research-notes, 재현 셋업은 repro-checklist."
---

# manuscript-audit

Checks that **every number a manuscript states can be traced to the run that produced it**, and that **every source it cites says what the sentence claims**. Reports what cannot be shown.

The invariant is not this skill's — `harness-research`'s `ARTIFACTS.md` already states it: *a number not traceable through this file is not yet a result*. What this skill does is apply it to the one document where breaking it is most expensive, because a paper's numbers outlive the session, the repository and often the author's memory of which script made them.

**It reports and does not edit.** A finding about a number is either a missing row in the notes or a wrong number in the draft, and which one it is takes judgement the audit does not have.

## Step 0 — Is a manuscript actually in play?

This skill wants a draft — `.tex`, `.md`, or another plain-text manuscript — and the artifact map it should agree with. If the request is about turning results into a talk, hand off to `results-deck`. If it is about recording a result, `research-notes`. If it is about making a run repeatable, `repro-checklist`.

## Step 1 — Find the two inputs

```bash
git grep -l '\\begin{document}' -- '*.tex' '*.ltx'   # LaTeX manuscripts, not styles
git ls-files '*ARTIFACTS*' | grep -v templates/       # the artifact map, not its template
```

**Do not list every `.md` in the repository.** Measured on a repository with no manuscript at all, `git ls-files '*.tex' '*.md'` returned 53 files — `CLAUDE.md`, agent definitions, ordinary documentation — and truncating that list with `head` hides candidates without saying so. `\begin{document}` is the signal that discriminates. For a Markdown manuscript there is no equivalent marker, so **ask which file it is** rather than guessing from a glob.

**Excluding `templates/` matters.** `harness-research` ships an `ARTIFACTS.md` template, and a repository that has never created the real one will offer the template instead — auditing a draft against an empty template reports every number as untraceable, which reads exactly like a catastrophic finding.

**Name both files to the user before running anything.** A manuscript audited against the wrong artifact map produces a long list of findings that are all noise, and the user cannot tell that from a real one.

If there is no artifact map, say so and skip Step 2. The numbers have nothing to be checked against, and inventing a map from the results directory is how a provenance check starts certifying its own guesses. `research-notes` creates the set. Step 3 needs no map.

**One trap worth naming.** A `*.tex` glob sweeps in `preamble.tex` and style files, whose lengths and package options are not claims. The checker warns when it reads a `.tex` with no `\begin{document}` and no sectioning — if that warning appears, narrow the path rather than ignoring it.

## Step 2 — Two passes, because a manuscript has two kinds of number

```bash
harness-check-claims     <manuscript> <ARTIFACTS.md>
harness-check-provenance <manuscript> <ARTIFACTS.md>
```

The two partition the document, and knowing why keeps the report honest.

- **Prose figures** — the headline claims, in sentences. `harness-check-claims` asks whether each appears in the artifact map. Inline math is skipped: in a manuscript that is notation, not results.
- **Tables and figures** — cells produced wholesale by a run. Requiring every cell in the artifact map is a demand nobody meets, so `harness-check-provenance` asks once per block instead: does it name the run that made it?

A block names its run in a comment, which is invisible in the built output:

```
% source: make eval-main                     LaTeX
<!-- source: make eval-main -->              Markdown
```

The comment goes above the block or inside it, and its text must appear somewhere in the artifact map.

## Step 3 — Citations: open the source and compare the sentence

A bibliography entry shows that somebody typed a title. It does not show that the paper exists, that anyone read it, or that it says what the draft says it does. No script answers the last question, so this pass is reading.

Take the citations whose failure costs most first: a number quoted from another paper, a claim about what prior work did or did not do, a "first" or an "unlike". For each one:

1. **Find it.** Look up the entry's DOI, arXiv ID or URL and compare title, authors and year. If it has none, search the title. *Not found* means not found in the places searched, so name them: an index that lacks a paper does not prove the paper is missing.
2. **Open it.** Read the passage in the source, in the version the entry names or else the latest, and say which. A dated reading note in this project that quotes the passage also counts. The bibliography entry, a search snippet, a fetch tool's summary and your own memory of the paper do not. An abstract counts only for what the abstract itself says.
3. **Compare.** Put the draft's sentence beside the passage and choose one verdict:

| Verdict | Meaning |
|---|---|
| supported | the passage says it, at the same strength and scope |
| overstated | the source supports a weaker sentence: narrower scope, or less certainty |
| contradicted | the source says otherwise. A different number, or a number that belongs to a different model, dataset or split, is this and not *overstated* |
| absent | the source was read and does not say it |
| not found | the entry leads to no such paper, or to a different one |
| not checked | the source exists and could not be opened; say why |

Record each check as `file:line`, the cite key, the verdict, and the passage copied word for word with its section, table or page. **An audit without the quoted passage is an opinion**, and *supported* needs it as much as the others. Where no passage can exist, give what was searched for *not found*, and the nearest passage for *absent*.

**An unpublished draft stays here.** A lookup sends an identifier or a title, never a sentence from the draft. Sending draft text to another service or model needs the user's consent for that service.

If time runs out, say how many of how many citations were checked and how they were chosen.

## Step 4 — Rank the findings, and separate the kinds

The checkers and the reading report; **the ranking is this skill's job**, because the findings carry very different weight.

1. **A citation that is contradicted, absent or not found.** The author of the cited paper may be the reviewer.
2. **A block naming a run that is not in the artifact map.** The draft asserts provenance it does not have, and a reader who checks will find nothing. Either the row is missing from the notes or the name is wrong.
3. **A prose figure that appears nowhere in the artifact map, or an overstated citation.** The figure is one a reader cannot reproduce, often a stale value left behind by a re-run. A figure quoted from another paper is ranked by its citation's verdict instead, and only a *supported* one may carry `% no-claim` (`<!-- no-claim -->` in Markdown) to quiet the checker. Digits that are no figure, such as `v1.1` or `F1`, are noise.
4. **A block with no source comment at all.** Honest but unregistered. On a draft that has never been marked up this is *every* block, so report it as a count with the file and line list, not as N separate findings.

List every *not checked* citation after these, with its reason, so that none drops out of the report.

For each number give `file:line`, the number or marker text, and what each of the two fixes would mean — add the row to the artifact map, or correct the draft. The choice is the author's. For each citation give the draft's sentence and the passage side by side.

## Step 5 — Say what was not checked

Both checkers are deliberately dumb about meaning, and reading covers only what was opened. State the limits with the findings, or the report reads as a clean bill of health it did not earn:

- A number copied into the wrong sentence still passes, as long as the digits appear in the artifact map.
- Only inline math (`$…$`, `\(…\)`) is skipped as notation. Numbers in display math (`\[…\]`, `equation`) are checked like prose, so expect false alarms there.
- Table cells are never compared to the run's output — only the block's *registration* is checked. Comparing values is a separate job and this skill does not do it.
- The citations marked *not checked*, and those never reached. A paper the draft should have cited and did not is outside this audit.

## What this skill does not do

- Edit the manuscript. Step 4 produces a list; the user chooses.
- Build the paper. That is the project's own command.
- Judge whether a number is *correct* — only whether it is traceable.
