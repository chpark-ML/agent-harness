# ADR-0018: Rules in a shared `AGENTS.md` are installed once

- **Status**: Accepted
- **Date**: 2026-12-25
- **Related**: [ADR-0008](0008-plugin-declarative-split.md) (`harnessctl` writes what a plugin cannot carry) · [ADR-0016](0016-codex-workflows.md) (the `AGENTS.md` block)

## Context

The workflow rules had two destinations: `.claude/rules/harness/` for Claude and a block in `AGENTS.md` for Codex. Claude Code reads `.claude/rules/`; other tools do not. All of them can read `AGENTS.md`, Claude through a `CLAUDE.md` whose line is `@AGENTS.md`.

A project set up that way and installed for both hosts gave Claude every rule twice. The two texts also differed: each named its own ledger for harness gaps, so one project kept two.

## Decision

Where Claude reads an `AGENTS.md` that carries the harness block, that block is the only copy. `harnessctl init` leaves out each rule whose title is in the block and removes the copy it installed before. Everything else installs as it did.

The block no longer addresses Codex alone, and it names one ledger.

## Consequences

- One edit upstream reaches every tool from one file, and Claude pays for the rules once.
- Nothing changes for a project whose `CLAUDE.md` does not import `AGENTS.md`, or that has no block.
- The rules load at session start instead of at the first file read.
- Claude now depends on the block. Removing the Codex half leaves Claude without rules until the next `harnessctl init`; the removal says so and `harnessctl doctor` fails.
- `install.sh --agent both` installs the Codex half before `harnessctl`. If the Codex half fails, the Claude half still completes and the installer exits non-zero.

## Alternatives considered

- **Have `harnessctl` write the block itself.** Two installers would own the same bytes, and each keeps its own receipt.
- **A flag to choose the layout.** The import line already states the choice; a flag could contradict it.
- **Point `.claude/rules/harness/` at the same files with links.** Claude would still load both.
