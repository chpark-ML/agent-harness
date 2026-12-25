<h1 align="center">agent-harness</h1>

<p align="center">
  <strong>Shared workflows for Claude Code and Codex</strong><br>
  Guards, conventions and a reversible installer — assembled from what already exists, and measured against running without it.
</p>

<p align="center">
  <a href="https://github.com/chpark-ML/agent-harness/actions/workflows/verify.yml"><img alt="verify" src="https://github.com/chpark-ML/agent-harness/actions/workflows/verify.yml/badge.svg"></a>
  <img alt="checks" src="https://img.shields.io/badge/checks-1203-blue">
  <img alt="incidents stopped" src="https://img.shields.io/badge/incidents%20stopped-33%2F35-success">
  <img alt="Claude Code always-on context" src="https://img.shields.io/badge/Claude%20context-8.7k%2F9k-informational">
  <img alt="license" src="https://img.shields.io/badge/license-MIT-lightgrey">
</p>

<p align="center">
  <a href="#quick-start">Quick start</a> ·
  <a href="#what-you-get">What you get</a> ·
  <a href="#what-it-is-measured-to-do">Measurements</a> ·
  <a href="#how-it-is-built">How it is built</a> ·
  <a href="#contributing">Contributing</a> ·
  <a href="README.ko.md">한국어</a>
</p>

---

## The short version

Most agent harnesses are a pile of rules nobody checked. This one keeps a rule only while it can show the rule changes what the agent does — and **deletes the ones that measure zero.** Two are already gone: a commit-subject length limit and a draft loop rule, both of which scored identically with and without the harness.

> **Agent = Model + Harness.** The harness is everything around the model — tool dispatch, permissions, context, verification. In a production agent it is [most of the system](https://en.wikipedia.org/wiki/Agent_harness). This repository delivers shared workflows to Claude Code and Codex, with Claude guard integration and reversible host installers.

---

## Quick start

Choose the host. For Codex in the current repository, or both agents:

```bash
curl -fsSL https://raw.githubusercontent.com/chpark-ML/agent-harness/main/install.sh | bash -s -- --agent codex --scope project
curl -fsSL https://raw.githubusercontent.com/chpark-ML/agent-harness/main/install.sh | bash -s -- --agent both --scope project
```

Start a new session after installation. Both hosts use the same skill bodies and workflow checkpoints. Codex uses `AGENTS.md` and `.agents/skills`, with its own permissions and tools. When `CLAUDE.md` imports `@AGENTS.md`, Claude reads the rules from there too and [no second copy is installed](docs/harness-codex.md#one-copy-for-every-tool). Installation, update and removal details are in [Codex setup](docs/harness-codex.md); runtime coverage is recorded in [agent-layer](docs/agent-layer.md). For removal, use the matching command in [Codex setup](docs/harness-codex.md#check-preview-and-remove).

The commands below default to **Claude Code**. One command installs its plugins and declarative settings.

```bash
curl -fsSL https://raw.githubusercontent.com/chpark-ML/agent-harness/main/install.sh | bash
```

That is **user scope**: the guard hooks, skills and commands apply in every repository you open on this machine, and nothing is written into any project.

**Path-scoped rules do not come with it, and cannot.** There is no documented `~/.claude/rules`, so installing them machine-wide would place inert files where they look active. Rules load from a project only. To put them — and `CLAUDE.md` — into a repository your team clones, add a second command:

Go to the repository first. This is the only line you edit:

```bash
cd your-repo
```

Then paste the rest unchanged:

```bash
curl -fsSL https://raw.githubusercontent.com/chpark-ML/agent-harness/main/install.sh | bash
harnessctl init --scope project --with dev
```

**`--with` is not optional here, and its absence is silent.** `harnessctl` takes the module list from `--with` or from the target's own manifest, and a repository being set up for the first time has neither — so plain `harnessctl init --scope project` installs the catch-all workflow rule and nothing else. Name the same role profiles you installed: the default above is `dev`, and `--profile dev,python` would be `--with dev` (`python` is a language profile and carries no rules).

The split follows what each asset is *for*. Guards and skills are yours: they belong machine-wide, or the one repository you forgot to install in becomes the hole. Rules and project settings are the team's: they belong in the commit, so they arrive with a clone.

Run `harnessctl init` on its own in any repository later — `install.sh` is not repeated.

The first command puts `harnessctl` in `~/.local/bin`. If that directory is not already on your `PATH`, the installer says so and names the file to add it to, but it cannot change the shell you are sitting in — apply that line and reopen the shell, or call the shim by its full path: `~/.local/bin/harnessctl init --scope project --with dev`.

An existing project loses nothing. A `CLAUDE.md` you already have is kept as it is, your own rules outside `.claude/rules/harness/` are untouched, and `settings.json` is parsed and re-serialised rather than replaced, so existing keys and permissions survive and duplicates are not created. If a file the harness does not own already sits at one of its managed paths, the install **stops before writing anything** and names it. Add `--dry-run` to the `harnessctl` command to see its plan first; `install.sh` has no such flag.

<details>
<summary><b>If piping a remote script into a shell makes you uneasy</b></summary>

Reasonable. Any of these work instead.

```bash
# 1) Read it first. It does three things:
#    register the marketplace, install the plugins, run harnessctl init.
curl -fsSL https://raw.githubusercontent.com/chpark-ML/agent-harness/main/install.sh -o install.sh
less install.sh && bash install.sh --profile dev,python

# 2) Pin to a revision so a moving main cannot change what you get
bash install.sh --profile dev --ref v0.1.0

# 3) Clone, as before
git clone https://github.com/chpark-ML/agent-harness && bash agent-harness/install.sh --profile dev
```

`--ref` takes a tag, a branch or a commit SHA. Release tags version the whole snapshot — the installer, the declarative payload, and the plugin versions at that revision — and are independent of the plugins' own versions ([ADR-0013](docs/adr/0013-release-tags.md)).

The Claude bootstrap does not require a checkout. It looks for `harnessctl` in the plugin cache, then the marketplace clone, then the checkout — and the first two are what the script itself just created.

</details>

### Choose the profiles you use

The default is `core,dev`: guards, development conventions, PR workflows, Superpowers and archify. Add research, presentation, frontend and language profiles explicitly with `--profile`; core is always included as a dependency.

| Work | Flag | What it selects |
|---|---|---|
| **Development baseline** | *(none)* | `core,dev` |
| Development with Python | `--profile dev,python` | Development plus the Python LSP plugin; use `typescript` for TypeScript/JavaScript |
| Research | `--profile research` | Research notes, reproducibility and multi-agent deep research |
| Research and presentation | `--profile research,slides` | Research plus deck and manuscript traceability |
| Frontend development | `--profile dev,frontend,typescript` | Development, UI/UX reference and TypeScript LSP |
| Game or app work | `--profile dev,csharp` | Choose `csharp`, `cpp`, `lua`, `swift` or `kotlin` for your stack |
| Language server binaries | `--with-tools` | Fetch npm-distributed servers for selected profiles; other servers are reported by doctor |
| Guards and PR creation | `--profile core` | Core only |

Existing installations keep profiles already installed; this selection does not silently uninstall them. Remove unwanted profiles through Claude Code's plugin lifecycle. The third-party UI marketplace is registered only when selecting `frontend`.

**The one thing to know about `--scope`.** It defaults to `user`, which covers the whole machine — but the **rule files install at project scope only**, because `~/.claude/rules` is not a location Claude Code reads. So a new project needs one more run inside it:

```bash
bash install.sh --scope project
```

You do not have to remember that. From the next session in an uninstalled project, the brief says so on its first line, and the agent can run it for you:

```
- harness: project rules not installed (harnessctl init --scope project)
```

Restart Claude Code when the installer finishes. Plugins load at session start.

### Updating

Re-run the installer. It updates both halves in place, and a `--ref` pin is respected.

```bash
curl -fsSL https://raw.githubusercontent.com/chpark-ML/agent-harness/main/install.sh | bash
```

Or move the plugin half on its own — one command per profile you installed:

```bash
claude plugin update harness-core@agent-harness
```

**That path does not install a dependency a profile's new version adds.** `claude plugin update` moves the version and stops, so when `harness-dev` 1.3.0 added `archify`, a machine updated this way kept `harness-dev` at *failed to load*. The installer checks for exactly this and installs what is missing; by hand, `claude plugin list` names the missing dependency and the `claude plugin install` that fixes it.

**If you installed before this section existed, you are probably behind.** The installer used to run only `claude plugin install`, and that command is a presence check: on a plugin that is already installed it prints "is already installed" and exits 0 without comparing versions. So re-running it moved the marketplace to the latest, reported success, and left the plugins exactly where they were. One machine was found at `harness-core` 1.13.0 against a marketplace serving 1.21.0 — eight minor versions of hooks, skills and verifiers behind, with nothing saying so. Compare `claude plugin list` against the versions in this repository to see whether it happened to you.

**Restart Claude Code afterwards.** Plugins load at session start, so until you do, the new version is on disk and the old one is still the one running.

### Verify and undo

```bash
harnessctl doctor                    # what is installed, what is missing
bash uninstall.sh                    # all of it — both halves, marketplace, shims
harnessctl uninstall --scope user    # or just the declarative half
```

**Removal has four parts and `harnessctl` owns only the first.** It writes no plugins, no marketplace registration and no shims, so it removes none of them — it prints the commands and stops. `uninstall.sh` is `install.sh`'s counterpart and runs all four in the only order that works: declarative half first, because `harnessctl` ships *inside* the plugin cache and removing the plugins first leaves nothing that can revert it.

```bash
bash uninstall.sh --dry-run          # the plan, writing nothing
bash uninstall.sh --scope project    # this repository's install
```

Three things it reports and never removes: a jq it bootstrapped into `~/.local/bin`, `npm -g` language servers, and any plugin or marketplace this harness did not install. Deleting what you chose to install yourself is the same overreach the install side refuses.

By hand still works. Both `harnessctl` commands end by listing what is actually installed and the exact command for each, so there is nothing to remember:

```
  to remove the plugin half:
    claude plugin uninstall harness-core@agent-harness --prune
    claude plugin uninstall harness-dev@agent-harness --prune
    ...

  shell shims (written by install.sh):
    remove with:  rm ~/.local/bin/harnessctl ~/.local/bin/harness-log
```

Templates you may have edited — `CLAUDE.md`, `*-paths.txt`, `gh-account.txt` — are kept by default; add `--purge-templates` to remove those too.

**A verified property:** after uninstall, `settings.json` is **canonically identical** to what it was before (`jq -S`). The installer reverts only the receipt it wrote (`harness-manifest.json`) and touches nothing else. 255 assertions hold that line.

### Requirements

bash 3.2 or newer (stock macOS `/bin/bash` is the floor) · jq · git · a Claude Code that supports plugins. One more assumption: **a git repository.** Two guards call git directly and most of the conventions assume a forge.

**jq is the one requirement you do not have to satisfy yourself.** It is not optional — every guard parses its stdin with it and `harnessctl` merges `settings.json` with it — so if `install.sh` cannot find one it fetches a pinned build into `~/.local/bin`, checks it against a SHA-256 committed in this repository, and refuses to run it on a mismatch. No root needed. Nothing is downloaded when the machine already has jq.

---

## What you get

`core` is in every combination; the rest stack on top. **A blank cell means that profile does not add anything there.**

Profiles fall on three different axes — what you *do*, what you *produce*, and what you *write it in* — so they are not mutually exclusive.

| | `core`<br><sub>always</sub> | `+dev`<br><sub>role</sub> | `+research`<br><sub>role</sub> | `+slides`<br><sub>output</sub> | `+frontend`<br><sub>domain</sub> | `+python`·`+typescript`<br><sub>language</sub> |
|---|---|---|---|---|---|---|
| **Guard hooks** | **7** — 5 blocking, 2 informational | | | | | |
| **Permission tiers** | allow 47 / ask 0 / deny 4 | | | | | |
| **`CLAUDE.md`** | six behavioural principles | | | | | |
| **Workflow focus** | PR delivery | Engineering and review | Research records, reproducibility and deep research | Presentations and manuscripts | UI/UX design | |
| **Rule files** | `workflow.md` | `review.md` | `notes.md` | | | |
| **Executables** | `harnessctl` (install/verify/undo)<br>`harness-log` ([session history → HTML](docs/harness-log.md)) | | | | | |
| **External tools** | | | | [`slides-grab`](https://www.npmjs.com/package/slides-grab) (npm) | | language server (LSP) |
| **Claude Code context** | ~1,847 tok | **+4,240** | **+1,135** | **+421** | **+1,076** | **0** |

The maintained skill and dependency inventory is in [agent-layer §3](docs/agent-layer.md#3-categories-and-the-adoption-ladder).

**Claude Code context.** The default `core,dev` at project scope costs **~6,087 tok per session**; project scope with everything is **~8,719 tok per session** (2026-12-25). At user scope the same two are ~4,558 and ~6,595. The figures are estimated from source bytes, with divisors calibrated on real requests; earlier releases published ~5,957 from an estimator that missed about half the cost of our descriptions and all of the text Superpowers injects at session start (~1,276). LSP adds nothing. **The 9,000 ceiling is the gate**, enforced by CI on a complete install.

`make context-budget` counts this from source and `make verify` fails past the ceiling of 9,000. **Do not edit those numbers by hand** — an earlier table counted skills only and was wrong by 3.6×.

Use `/harness-dev:engineering` for pstack-derived design, impact, performance, migration and handoff procedures. Core dev rules apply data, ownership, pre-commit cleanup and evidence checkpoints during ordinary development. Superpowers retains implementation, TDD and debugging; `/harness-dev:project-verification` creates or maintains a project-owned verification contract. [Coverage and limits](docs/agent-layer.md#pstack-native-integration).

### The guards

| Hook | What it catches | Blocks |
|---|---|---|
| `secret-scrubber` | literal secrets on a command line (API keys, tokens, AWS keys) | ✅ |
| `large-file-veto` | `git add` over 10 MiB | ✅ |
| `protected-paths` | declared absolute path prefixes (off until configured) | ✅ |
| `ai-attribution-guard` | AI authorship marks in commits and PRs | ✅ |
| `gh-account-guard` | a push or PR as the wrong GitHub account (personal repos guarded by inferring the `origin` owner; others off until configured) | ✅ |
| `session-brief` | ten lines of repo state at session start | ❌ informational |
| `check-uncommitted` | work piling up on the default branch | ❌ informational |

**Only blocking hooks exit non-zero.** An informational hook that halts a turn is a bug. A block message says both *what was caught* and *how to resolve it*, because a consumer cannot open the hook file — it lives in the plugin cache, so the message is the only interface.

---

## What it is measured to do

Every layer is compared against stock Claude Code. **This table is the point of the repository** — [methods and caveats](docs/agent-layer.md).

| Layer | Question | Result |
|---|---|---|
| **Guards** | does it stop incidents? | **33 / 35** stopped — at the cost of **2 / 30** false positives on ordinary work |
| **Conventions** | does written prose change behaviour? | branch naming 0/12 → **10 / 12** (*p* ≈ 0.00007) |
| **Skill routing** | does work reach the skill we said it would? | **59 / 60** |
| **LSP** | does it reduce tokens or errors? | **inconclusive** — this sample can only resolve effects above 61% |
| **Installer** | does uninstall restore the original? | **canonically identical**, 255 assertions |

**Read the first row as two numbers.** A guard that blocks everything scores 100% and gets switched off the same day, after which it stops zero. 7% is the price of the 94%.

### Things it is measured *not* to do

- **A commit-subject length limit earned nothing** — 6/6 with the harness, 6/6 without. The model writes short subjects anyway. **Removed from the rules.**
- **A draft loop rule earned nothing** — given a task whose first attempt necessarily fails, both arms ran the verification command 3/3 unprompted. Running the check is what the model already does. **Not merged.**
- **The LSP result is "not visible with this ruler", not "no effect"** — the off arm's coefficient of variation is 26%, so detecting the observed 6.3% would need 137 runs per arm.

### The measurement is where most of the learning was

Ten times an instrument produced a confident zero that turned out to be its own fault — a read-only task that could not trigger the mechanism, a timeout indistinguishable from a non-trigger, a rule that was never installed into the fixture, a verification command the permission tier refused, a grader that marked a correct answer wrong, a config that could not reach the API. All ten looked identical on screen.

**The rule that came out of it: when you get a negative result, confirm the mechanism could have fired before concluding anything.** All ten are tabulated in [`docs/agent-layer.md` §4b](docs/agent-layer.md).

---

## How it is built

The following plugin and guard details describe Claude Code. The [Codex adapter](docs/harness-codex.md) delivers the shared workflow content through Codex's native discovery and instruction paths.

### Two halves, because the platform draws the line there

| | Plugin | `harnessctl` |
|---|---|---|
| **What** | guard hooks, skills, commands, verifiers | permission tiers, `CLAUDE.md`, `.claude/rules` |
| **Why here** | Claude Code loads, updates and scopes it | a plugin's `settings.json` supports only `agent` and `subagentStatusLine`; a plugin-root `CLAUDE.md` is not read as context; `rules` is not a plugin component |
| **Installed by** | `claude plugin install` | `harnessctl init` |

See [ADR-0008](docs/adr/0008-plugin-declarative-split.md). `harnessctl` ships in the plugin's `bin/`, which reaches the Bash tool's PATH but not your terminal, so the installer also writes a shim to `~/.local/bin` that resolves the newest version at run time.

### What `harnessctl` touches — all of it

| | What | Rule |
|---|---|---|
| 1 | `.claude/rules/harness/**` | **managed** — overwritten on reinstall. Fix these upstream. Not installed at user scope, nor when `CLAUDE.md` imports an `AGENTS.md` that carries them |
| 2 | `CLAUDE.md`, `*-paths.txt`, `gh-account.txt` | **templates** — copied only when absent, yours afterwards |
| 3 | `settings.json` | parsed and **re-serialised**, never replaced. Only missing permission strings and three scalars — `includeCoAuthoredBy: false`, `terminalProgressBarEnabled: true`, `outputStyle: harness-core:Report` |
| 4 | `settings.json.bak-<ts>` | a snapshot, only when settings actually change |
| 5 | `.gitignore` | two lines, project scope only |
| 6 | `harness-manifest.json` | the receipt for all of the above. Uninstall reverts only this |

**Never touched:** the `hooks` block in `settings.json` (the plugin registers hooks; a verifier asserts `.hooks` is byte-identical before and after install) · anything outside the chosen scope · `settings.local.json` · anything under `.claude/` not in the manifest · git itself.

---

## Verification

```bash
make verify-all              # everything, plus a check that the published total matches
make verify BASH=/bin/bash   # under macOS bash 3.2, the floor — required before merge
make context-budget          # always-on token cost per scope and profile
```

| Target | Cases |
|---|---|
| 7 hook verifiers | **295** |
| session-log renderer | **46** |
| installer round trip | **255** assertions |
| context-budget gate | **22** |
| inventory figures | **35** + selftest **7** |
| slide claim checker | **50** |
| block provenance checker | **29** |
| document references | **108** files + **23** own cases |
| documented commands exist | **70** + selftest **19** |
| frontmatter | **18** + selftest **7** |
| version bump | selftest **19** |
| plugin and marketplace manifests | **13** |
| benchmark health | **19** |
| engineering decision log | **27** |
| Codex installer and bootstrap | **106** + **34** |
| context-budget ceiling | **1** |
| **Total** | **1203** |

Cases come in three kinds — **no-op** (input the hook must ignore), **block**, and **boundary** (something that resembles what is blocked and must pass). The third is what earns its keep: a verifier with only block cases proves it stops what it should and says nothing about what it lets through, and the second is how guards actually die.

`make bench*` is different. Those burn model sessions, cost real money, and are run by hand — never in CI.

---

## What is deliberately absent

- **No general-purpose work skills.** Brainstorming, TDD, systematic debugging, worktrees — [Superpowers](https://github.com/obra/superpowers) covers those and this repository takes it as a dependency instead of rebuilding it ([ADR-0009](docs/adr/0009-external-dependencies.md)).
- **No domain verticals.** [`harness-100`](https://github.com/revfactory/harness-100) ships a hundred of them under Apache-2.0 and coexists cleanly — measured: our skills held all six of their own prompts, 3/3 each. Absorbing them would cost about 35k tokens per session, so they stay a dependency ([ADR-0011](docs/adr/0011-ecosystem-survey.md)).
- **No consumer sub-agents, no MCP servers.** Both are levers we have never needed twice.

**New assets are added for problems that occurred at least twice.** The count is kept in a ledger rather than in memory, because "twice" cannot be counted across sessions any other way.

---

## Contributing

Read [AGENTS.md](AGENTS.md) for repository conventions and [CONTRIBUTING.md](CONTRIBUTING.md) for the full workflow. Four points carry most of it:

- **A new guard is a bundle** — script, verifier, doc, `hooks.json` registration, SOT update. All four names must match.
- **A new skill is a bundle too** — a trigger eval (`evals/trigger/<name>.json`, 6 positive and 6 negative) or it is unfinished. Unmeasured negative routing is a claim, not a behaviour.
- **A guard merged without verification is decoration.**
- **Always-on context is a trade, not an addition.** Past the ceiling, say what comes out.

[`docs/agent-layer.md`](docs/agent-layer.md) is the single source of truth for scope, inventory and backlog. [`docs/engineering-axes.md`](docs/engineering-axes.md) separates the layers this work sits in — context, loop, graph — and is honest about which of them we have measured.

## Credits

Safe `settings.json` merging, collision-proof backups, symmetric removal and the "what does it touch" audit come from [`claude-statusline`](https://github.com/chpark-ML/claude-statusline). The two-tier install, per-hook verification mandate, ADR discipline, principle-based `CLAUDE.md`, harness-gap loop, PR conventions and the five-document research note pattern come from two internal harnesses that are not public, with the project-specific parts removed.

External works used directly, with their licences:

- **`CLAUDE.md` §1–§4** — condensed from the MIT-licensed [`karpathy-guidelines`](https://github.com/multica-ai/andrej-karpathy-skills), itself derived from Andrej Karpathy's observations on LLM coding pitfalls. §5 and §6 are ours.
- **The ledger mechanism in §5** — from the CC BY 4.0 [`task-observer`](https://github.com/rebelytics/one-skill-to-rule-them-all), whose argument is that writing the observation down *is* the enforcement.
- **Engineering, verification and review procedures** — adapted from Lauren Tan's MIT-licensed [`pstack`](https://github.com/cursor/plugins/tree/16541c6bc1ed6c8d808b2f78a33364003e82b967/pstack). The [dev](plugins/harness-dev/NOTICE.md) and [core](plugins/harness-core/NOTICE.md) plugins carry the attribution and license.
- **`deep-research` skill** — adapted from Google Gemini's Apache-2.0 [`deep-research`](https://github.com/google-gemini/demolab/tree/199811528de7dab339492ea05036cccbd73e27de/skills/deep-research). The [research](plugins/harness-research/NOTICE.md) plugin carries the attribution, the list of changes and the license.

Dependencies are [`superpowers`](https://github.com/obra/superpowers) and the official LSP plugins, under their own licences.

## License

MIT. See [`LICENSE`](LICENSE).
