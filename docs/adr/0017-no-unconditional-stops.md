# ADR-0017: Bash rules leave `ask` and `deny`

- **Status**: Accepted
- **Date**: 2026-12-24
- **Related**: [ADR-0012](0012-test-runners-in-allow.md) (same family: the permission design blocks a step the harness mandates) · [`SECURITY.md`](../../SECURITY.md)

## Context

The harness shipped `git push`, `git rebase` and `git merge` in `ask`, and `rm -rf`, force push, `reset --hard` and `clean -fd` in `deny`.

An `ask` rule prompts in every mode, auto mode included, and waits with no time limit. Rules are evaluated deny → ask → allow, so a consumer's `allow` cannot override either tier ([permissions](https://code.claude.com/docs/en/permissions), [permission modes](https://code.claude.com/docs/en/permission-modes)). An unattended session therefore stops at its first push.

Removing the rules by hand did not last: `harnessctl init` adds whatever the fragment lists and the file lacks, so the next init brought all eight back.

## Decision

The fragment ships no `ask` tier, and `deny` holds only the secret-file reads.

The eight commands are **not** added to `allow`. An unlisted command goes to the classifier in auto mode and prompts in default mode.

## Consequences

- `ask` goes 3 → 0 and `deny` 9 → 4.
- In auto mode, a push no longer waits for a person. In default mode it still prompts.
- Force push, `reset --hard`, `clean -fd` and `rm -rf` lose their unconditional block. The classifier or a person decides. A consumer who wants the block back adds it to their own `settings.json`, and init leaves it there.
- On the next init, consumers on an older release lose the eight rules the receipt says we added. Rules they wrote themselves stay.

## Alternatives considered

- **Move the commands to `allow`.** An allowed command skips the auto-mode classifier, so a force push would run unchecked for every consumer. That stays a per-machine choice.
- **An `--unattended` flag on init.** A second permission set to maintain and test, for a default nobody asked to keep.

> **Added 2026-12-25.** This decision leans on auto mode's classifier, and that has an expiry date for older installs. From **2027-02-16**, a session on Claude Code earlier than 2.1.345, or one without server-side classifier review, can prompt or deny where the classifier used to decide ([Anthropic's notice](https://code.claude.com/docs/en/auto-mode-classifier-billing)). An unattended run would stop again. Two things to check: the version, which `harnessctl doctor` reports from `harness-core` 1.30.0, and `Auto mode server: Enabled` in `/status`.
