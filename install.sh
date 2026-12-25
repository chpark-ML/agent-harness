#!/usr/bin/env bash
# agent-harness — one command, complete install.
#
#   ./install.sh                                  # core + dev, user scope
#   ./install.sh --scope project                  # core + dev, this repo only
#   ./install.sh --profile research,slides        # research and presentation
#   ./install.sh --profile dev,python             # one language axis, not all seven
#   ./install.sh --with-tools                     # npm-install the language servers too
#   ./install.sh --agent both --scope project     # Claude Code and Codex workflows
#
# The harness ships in two halves and this runs both. The plugin half
# (`claude plugin install`) carries hooks, skills, commands and verifiers. The
# declarative half (`harnessctl init`) writes permissions, CLAUDE.md and rules,
# because a plugin cannot carry those: a plugin's settings.json supports only
# the `agent` and `subagentStatusLine` keys, a plugin-root CLAUDE.md is not
# loaded as context, and rules are not a plugin component.
#
# harnessctl normally reaches you through the plugin's bin/ on the Bash tool's
# PATH, which only happens in a session started after the plugin is enabled.
# This script does not wait for that — it locates harnessctl in the plugin
# directory and runs it directly, so the install finishes here rather than
# leaving you a second step to remember.
#
# Requires bash 3.2, git and jq; Claude targets need Claude Code plugin support.
# Codex uses native skill discovery and AGENTS.md through harness-codex.
# jq is required too,
# and this script installs one if the machine has none — see ensure_jq below.
set -uo pipefail

MARKETPLACE_REPO="chpark-ML/agent-harness"
MARKETPLACE_NAME="agent-harness"
# harness-frontend's dependency lives on its author's marketplace, not on
# claude-plugins-official, so unlike superpowers it has to be registered here.
UIUX_REPO="nextlevelbuilder/ui-ux-pro-max-skill"
UIUX_MARKETPLACE="ui-ux-pro-max-skill"
# Start with the development baseline. Role, output and language profiles are
# selected explicitly with --profile; all supported profiles remain available.
PROFILES_DEFAULT="core,dev"
PROFILES="$PROFILES_DEFAULT"
AGENT_TARGET=claude
SCOPE="user"
REF=""
WITH_TOOLS=0
# Where the shims go, and where a bootstrapped jq goes with them. Read here
# rather than at step 5b because ensure_jq runs long before that.
BIN_DIR="${BIN_DIR:-$HOME/.local/bin}"
JQ_BOOTSTRAPPED=0
# Answered now, because ensure_jq puts BIN_DIR on PATH for the rest of this
# process. Asking again at step 5b would report "already on PATH" about a PATH
# this script wrote a minute ago, and stay silent about the user's own.
case ":$PATH:" in *":$BIN_DIR:"*) BIN_DIR_ON_PATH=1 ;; *) BIN_DIR_ON_PATH=0 ;; esac

# jq is not optional anywhere in this harness: every guard hook parses its stdin
# with it and harnessctl merges settings.json with it. Without root there was no
# way through, and the failure did not even name jq — see ensure_jq.
#
# Pinned, and checksummed against hashes committed *here*. Checking against the
# release's own sha256sum.txt would only prove the download was not corrupted in
# transit, which TLS already covers; a hash in this repository is a second party.
# Taken from the 1.8.2 release and verified against a downloaded binary.
JQ_VERSION="1.8.2"

say()  { printf '==> %s\n' "$*"; }
warn() { printf '!   %s\n' "$*" >&2; }
die()  { printf '!   %s\n' "$*" >&2; exit 1; }

usage() {
  # Bounded by the first line of code rather than by a line number: `2,25p` ran
  # one line long and printed `set -uo pipefail` into --help, and any edit to
  # the header above would have moved that boundary again.
  awk 'NR==1{next} /^set -uo pipefail/{exit} {print}' "$0" | sed 's/^# \{0,1\}//'
  cat <<EOF

  --profile <list>   comma-separated: core, dev, research, slides, frontend,
                     and the language profiles python, typescript, csharp, cpp,
                     lua, swift, kotlin
                     Default: $PROFILES_DEFAULT
                     Select the roles, outputs and languages you use.
  --scope <s>        user (default) or project
  --agent <a>        claude (default), codex, or both
  --with-tools       npm install the language servers the LSP plugins need
  --ref <ref>        pin the marketplace to a git tag or branch
  -h, --help
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --profile)    shift; [ $# -gt 0 ] || die "--profile needs a value"; PROFILES="$1" ;;
    --profile=*)  PROFILES="${1#--profile=}" ;;
    --scope)      shift; [ $# -gt 0 ] || die "--scope needs a value"; SCOPE="$1" ;;
    --scope=*)    SCOPE="${1#--scope=}" ;;
    --agent)      shift; [ $# -gt 0 ] || die "--agent needs a value"; AGENT_TARGET="$1" ;;
    --agent=*)    AGENT_TARGET="${1#--agent=}" ;;
    --with-tools) WITH_TOOLS=1 ;;
    --ref)        shift; [ $# -gt 0 ] || die "--ref needs a value"; REF="$1" ;;
    --ref=*)      REF="${1#--ref=}" ;;
    -h|--help)    usage; exit 0 ;;
    *)            die "unknown argument: $1  (see --help)" ;;
  esac
  shift
done

case "$SCOPE" in user|project) ;; *) die "--scope takes user or project (got: $SCOPE)" ;; esac
case "$AGENT_TARGET" in claude|codex|both) ;; *) die "--agent takes claude, codex or both" ;; esac

PROFILE_LIST="$(printf '%s' "$PROFILES" | tr ',' ' ' | tr -s ' ')"
# Both hosts need the current shared core even when only a role was selected.
if [ "$AGENT_TARGET" = both ]; then
  case " $PROFILE_LIST " in *" core "*) ;; *) PROFILE_LIST="core $PROFILE_LIST" ;; esac
fi
for p in $PROFILE_LIST; do
  case "$p" in core|dev|research|slides|frontend|python|typescript|csharp|cpp|lua|swift|kotlin) ;; *) die "unknown profile: $p" ;; esac
done

# Only dev and research carry declarative rules. The language profiles are
# dependency bundles, and slides ships a skill and a script but no rules, so
# none of the three give harnessctl anything to install.
WITH=""
for p in $PROFILE_LIST; do
  case "$p" in dev|research) WITH="${WITH:+$WITH,}$p" ;; esac
done

# ---- 0. jq --------------------------------------------------------------------
# The published asset for this machine, or empty if upstream has no build for
# it. Windows here means Git Bash, which is a supported platform for the rest of
# the harness. Every combination that survives both cases exists upstream.
jq_asset() {
  local os arch
  case "$(uname -s 2>/dev/null)" in
    Linux)                os=linux ;;
    Darwin)               os=macos ;;
    MINGW*|MSYS*|CYGWIN*) os=windows ;;
    *)                    return 0 ;;
  esac
  case "$(uname -m 2>/dev/null)" in
    x86_64|amd64)  arch=amd64 ;;
    arm64|aarch64) arch=arm64 ;;
    *)             return 0 ;;
  esac
  printf 'jq-%s-%s' "$os" "$arch"
  [ "$os" = windows ] && printf '.exe'
  return 0
}

# bash 3.2 has no associative arrays, so the table is a case.
jq_sha256() {
  case "$1" in
    jq-linux-amd64)       printf 'b1c22172dd303f3be49e935aa56aa48a8b7a46e0bc838b4997d3bb451495870f' ;;
    jq-linux-arm64)       printf '8b85c817833814ddca00a144c33705546355afccf0cf39b188f3cdb48b852309' ;;
    jq-macos-amd64)       printf 'e94b266e3c26690550006abe63152b782280f4e14374accdf04cbde844f00bc0' ;;
    jq-macos-arm64)       printf '2d75340ba57a4b4b4c8708a21c2dc8e958a48aaa8bba13b27f77f6e4c0eca07e' ;;
    jq-windows-amd64.exe) printf 'a6fc67fedaf9128a3309a1e2ebb8b986aeccf70122ee46d2cb4849e423f0c627' ;;
    jq-windows-arm64.exe) printf '083b5377392bc57cf27052b6d20a2d927770683bca844632901ff38b4b7b0ac7' ;;
  esac
}

# Linux ships sha256sum, macOS ships shasum, Git Bash ships both. Empty output
# means neither, and the caller refuses to continue on that.
file_sha256() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1
  elif command -v shasum >/dev/null 2>&1; then shasum -a 256 "$1" | cut -d' ' -f1
  fi
}

JQ_MANUAL="   Install jq by hand and re-run — it is a single static binary:
     https://jqlang.github.io/jq/download/"

# Without jq the install used to stop at harnessctl with a message that blamed
# settings.json and never said the word jq, and on a machine without root there
# was nothing the user could do about it anyway.
ensure_jq() {
  # `type -P`, not `command -v`: it answers with a path and never with a shell
  # function of the same name. That difference has already cost this repository
  # one silently dead preflight.
  type -P jq >/dev/null 2>&1 && return 0

  local asset want dest tmp got
  asset="$(jq_asset)"
  [ -n "$asset" ] || die "jq is missing, and jq publishes no build for this platform ($(uname -s 2>/dev/null) $(uname -m 2>/dev/null)).
$JQ_MANUAL"
  command -v curl >/dev/null 2>&1 || die "jq is missing and there is no curl to fetch one with.
$JQ_MANUAL"

  say "jq: not found — installing $JQ_VERSION into $BIN_DIR"
  mkdir -p "$BIN_DIR" || die "cannot create $BIN_DIR.
$JQ_MANUAL"
  dest="$BIN_DIR/jq"
  case "$asset" in *.exe) dest="$BIN_DIR/jq.exe" ;; esac
  tmp="$dest.download.$$"

  curl -fsSL --retry 2 -o "$tmp" \
    "https://github.com/jqlang/jq/releases/download/jq-$JQ_VERSION/$asset" \
    || { rm -f "$tmp"; die "could not download $asset from github.com.
$JQ_MANUAL"; }

  want="$(jq_sha256 "$asset")"
  got="$(file_sha256 "$tmp")"
  [ -n "$got" ] || { rm -f "$tmp"; die "downloaded $asset but neither sha256sum nor shasum is here to check it, so it will not be run.
$JQ_MANUAL"; }
  [ "$got" = "$want" ] || { rm -f "$tmp"; die "checksum mismatch on $asset — the download was not what this installer pins, so it will not be run.
     expected  $want
     got       $got
$JQ_MANUAL"; }

  chmod +x "$tmp" && mv -f "$tmp" "$dest" || { rm -f "$tmp"; die "could not place jq at $dest.
$JQ_MANUAL"; }
  # The rest of this script and harnessctl both need it on PATH.
  PATH="$BIN_DIR:$PATH"
  export PATH
  # The checksum proves the bytes are the ones upstream published; this proves
  # the platform mapping picked an architecture this machine can actually run.
  "$dest" --version >/dev/null 2>&1 || die "installed jq at $dest but it does not run here — the wrong architecture, most likely.
$JQ_MANUAL"
  JQ_BOOTSTRAPPED=1
  say "  $dest  ($("$dest" --version 2>/dev/null))"
}

install_codex() (
  [ "$SCOPE" != project ] || [ -e "$PWD/.git" ] || die "--scope project must be run from the root of a git repository."
  codex_modules=""
  for p in $PROFILE_LIST; do
    case "$p" in
      core) ;;
      dev|research|slides) codex_modules="${codex_modules:+$codex_modules,}$p" ;;
      *)
        [ "$AGENT_TARGET" = both ] || die "Codex workflow profiles: core, dev, research, slides (got: $p)"
        say "  $p: Claude profile only; Codex keeps its host tooling" ;;
    esac
  done
  [ "$WITH_TOOLS" -eq 0 ] || [ "$AGENT_TARGET" = both ] || die "--with-tools applies to Claude language profiles"
  ensure_jq
  codex_source=""
  codex_tmp=""
  trap '[ -z "$codex_tmp" ] || rm -rf "$codex_tmp"' EXIT
  if [ "$AGENT_TARGET" = both ]; then
    codex_source="$(claude plugin marketplace list --json 2>/dev/null \
      | jq -er --arg name "$MARKETPLACE_NAME" '[.[] | select(.name == $name) | (.installLocation // .path)] | .[0] | select(type == "string" and length > 0)' \
      | tr -d '\r')" || die "cannot resolve the marketplace source selected by Claude"
    [ -f "$codex_source/plugins/harness-core/bin/harness-codex" ] \
      || die "selected Claude marketplace has no Codex adapter; update that marketplace revision before using --agent both"
  elif [ -z "$REF" ] && [ -n "${BASH_SOURCE[0]:-}" ] && [ -f "${BASH_SOURCE[0]}" ]; then
    candidate="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    [ ! -f "$candidate/plugins/harness-core/bin/harness-codex" ] || codex_source="$candidate"
  fi
  if [ -z "$codex_source" ]; then
    command -v git >/dev/null 2>&1 || die "git is required to fetch Codex workflow sources"
    codex_tmp="$(mktemp -d)" || die "cannot create source workspace"
    codex_source="$codex_tmp/source"
    git init --quiet "$codex_source" || die "cannot initialize source workspace"
    git -C "$codex_source" remote add origin "https://github.com/$MARKETPLACE_REPO.git"
    git -C "$codex_source" fetch --quiet --depth 1 -- origin "${REF:-main}" || die "could not fetch Codex source ref: ${REF:-main}"
    git -C "$codex_source" checkout --quiet --detach FETCH_HEAD || die "could not check out Codex source"
  fi
  say "Codex workflows (scope: $SCOPE)"
  "${BASH:-bash}" "$codex_source/plugins/harness-core/bin/harness-codex" init \
    --source "$codex_source" --scope "$SCOPE" --with "$codex_modules"
)

if [ "$AGENT_TARGET" = codex ]; then
  install_codex || die "Codex installation failed; read the named conflict above"
  exit 0
fi

command -v claude >/dev/null 2>&1 || die "Claude Code is not on PATH."
claude plugin --help >/dev/null 2>&1 || die "This Claude Code does not support plugins. Run 'claude update' and try again."
[ "$SCOPE" = project ] && [ ! -e "$PWD/.git" ] && die "--scope project must be run from the root of a git repository."
ensure_jq

# ---- 1. marketplace -----------------------------------------------------------
SOURCE="$MARKETPLACE_REPO"
[ -n "$REF" ] && SOURCE="$MARKETPLACE_REPO@$REF"
say "marketplace: $SOURCE"
if claude plugin marketplace list 2>/dev/null | grep -q "$MARKETPLACE_NAME"; then
  claude plugin marketplace update "$MARKETPLACE_NAME" >/dev/null 2>&1 \
    && say "  already registered — updated to latest" || warn "  update failed, continuing with the existing cache"
else
  claude plugin marketplace add "$SOURCE" >/dev/null || die "could not register the marketplace"
  say "  registered"
fi

# ---- 1b. the frontend profile's marketplace -----------------------------------
# A cross-marketplace dependency does not register the marketplace it points at.
# Measured on a clean config directory: `plugin install harness-frontend` exits 0
# and prints success, and the plugin then sits at "failed to load — Dependency
# \"ui-ux-pro-max@ui-ux-pro-max-skill\" is not installed". Registering the
# marketplace first is what makes it resolve, and the add pulls the plugin in by
# itself ("+ 1 dependency: ui-ux-pro-max"). superpowers needs none of this
# because claude-plugins-official is registered by Claude Code, not by us.
case " $PROFILE_LIST " in
  *" frontend "*)
    say "marketplace: $UIUX_REPO  (required by the frontend profile)"
    if claude plugin marketplace list 2>/dev/null | grep -q "$UIUX_MARKETPLACE"; then
      say "  already registered"
    elif claude plugin marketplace add "$UIUX_REPO" >/dev/null 2>&1; then
      say "  registered"
    else
      die "could not register $UIUX_REPO — harness-frontend cannot resolve ui-ux-pro-max without it"
    fi
    ;;
esac

# ---- 2. plugins ---------------------------------------------------------------
# `plugin install` is a presence check, not a version check: on a plugin that is
# already installed it prints "is already installed" and exits 0 without looking
# at the version. Step 1 just moved the marketplace to the latest, so install
# alone would leave a returning machine advertising new versions while running
# whichever ones arrived first — measured once at harness-core 1.13.0 against a
# marketplace serving 1.21.0. `plugin update` is the only command that advances
# it, and it resolves "latest" from the marketplace, so a --ref pin is respected
# rather than broken (measured: pinned to v0.2.0 it answers "already at the
# latest version (1.11.0)").
for p in $PROFILE_LIST; do
  say "plugin: harness-$p (scope: $SCOPE)"
  out="$(claude plugin install "harness-$p@$MARKETPLACE_NAME" --scope "$SCOPE" 2>&1)"
  if [ $? -ne 0 ]; then printf '%s\n' "$out" >&2; die "could not install harness-$p"; fi
  case "$out" in
    *"already installed"*)
      out="$(claude plugin update "harness-$p@$MARKETPLACE_NAME" --scope "$SCOPE" 2>&1)"
      if [ $? -ne 0 ]; then printf '%s\n' "$out" >&2; die "could not update harness-$p"; fi
      ;;
  esac
  printf '%s\n' "$out" | sed 's/^/    /' | tail -2
done

# ---- 2b. dependencies -------------------------------------------------------
# Step 2 moves the profiles. It does not move what they depend on, in two ways,
# both measured on scratch configs:
#
#   missing  harness-dev 1.3.0 added archify; `plugin update harness-dev` moved
#            the version, installed nothing, and the profile sat at "failed to
#            load — Dependency "archify@agent-harness" is not installed".
#   stale    after archify's pin moved v3.0.0 -> v3.0.1, `plugin update
#            harness-dev` answered "already at the latest version" and archify
#            stayed on the old SHA. `plugin update archify@agent-harness` moved
#            it and kept its auto flag.
#
# So ask Claude Code. A plugin of ours that lacks a dependency reports it as
# `dependency-unsatisfied`, and only that name is installed — re-installing a
# present one is not harmless: it marks it manually installed, and
# `uninstall.sh --prune` then leaves it behind (found in review, 2.1.286). Every
# non-profile plugin of ours that is present gets the update step 2 gives the
# profiles. Both trs are for Windows, where jq and the CLI write CRLF and a name
# ending in CR is "not found in marketplace".
#
# A failure does not stop the rest — the next dependency and the declarative
# half still run — but it is collected, named with its retry command, and makes
# the install exit non-zero at the end instead of reporting success over a
# profile that cannot load.
DEP_FAILED=""
plugin_ids() {  # jq filter over our plugins at this scope -> ids, one per line
  claude plugin list --json 2>/dev/null | tr -d '\r' \
    | jq -r --arg m "@$MARKETPLACE_NAME" --arg s "$SCOPE" \
        ".[]? | select(.id | endswith(\$m)) | $1" 2>/dev/null \
    | tr -d '\r' | sort -u
}
for dep in $(plugin_ids '.errorDetails[]? | select(.type == "dependency-unsatisfied") | .dependency'); do
  if out="$(claude plugin install "$dep" --scope "$SCOPE" 2>&1)"; then
    say "plugin: $dep (declared by a newer profile version, not installed by the update)"
    printf '%s\n' "$out" | sed 's/^/    /' | tail -2
  else
    warn "could not install $dep — run: claude plugin install $dep --scope $SCOPE"
    DEP_FAILED="$DEP_FAILED $dep"
  fi
done
for id in $(plugin_ids 'select(.scope == $s) | .id | select(startswith("harness-") | not)'); do
  if out="$(claude plugin update "$id" --scope "$SCOPE" 2>&1)"; then
    case "$out" in
      *"already at the latest"*) ;;
      *) say "plugin: $id (dependency, updated)"; printf '%s\n' "$out" | sed 's/^/    /' | tail -2 ;;
    esac
  else
    warn "could not update $id — run: claude plugin update $id --scope $SCOPE"
    DEP_FAILED="$DEP_FAILED $id"
  fi
done

# ---- 3. locate harnessctl -----------------------------------------------------
# The install cache is versioned (<cache>/<marketplace>/<plugin>/<version>/) and
# marks the live copy with .in_use. Prefer that; fall back to the marketplace
# clone, then to this checkout, so the script also works before a first install.
CFG="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
HCTL=""
# The cache is one directory per version. Glob order is lexicographic, which
# would rank 0.9.0 above 0.10.0, so sort by version when the tools allow it.
# The exec bit is not required: the invocation below is `bash "$HCTL"`.
_cands=""
for d in "$CFG/plugins/cache/$MARKETPLACE_NAME/harness-core"/*/; do
  [ -f "$d/.in_use" ] || continue
  [ -f "$d/.orphaned_at" ] && continue
  [ -f "$d/bin/harnessctl" ] || continue
  _cands="$_cands$d
"
done
if [ -n "$_cands" ]; then
  if printf 'x' | sort -V >/dev/null 2>&1; then
    HCTL="$(printf '%s' "$_cands" | grep -v '^$' | sort -V | tail -1)bin/harnessctl"
  else
    HCTL="$(printf '%s' "$_cands" | grep -v '^$' | tail -1)bin/harnessctl"
  fi
fi
[ -n "$HCTL" ] || HCTL="$(ls "$CFG/plugins/marketplaces/$MARKETPLACE_NAME/plugins/harness-core/bin/harnessctl" 2>/dev/null | head -1)"
if [ -z "$HCTL" ]; then
  SELF="${BASH_SOURCE[0]:-}"
  [ -n "$SELF" ] && [ -f "$SELF" ] && \
    HCTL="$(cd "$(dirname "$SELF")" && pwd)/plugins/harness-core/bin/harnessctl"
fi
[ -n "$HCTL" ] && [ -f "$HCTL" ] || die "harnessctl not found. Start a new Claude Code session and run 'harnessctl init --scope $SCOPE' yourself."

# ---- 3b. Codex half -----------------------------------------------------------
# Before harnessctl, which leaves out the rules it finds in an AGENTS.md Claude
# reads. A failure is reported at the end, so the Claude half still completes.
CODEX_FAILED=0
if [ "$AGENT_TARGET" = both ]; then install_codex || CODEX_FAILED=1; fi

# ---- 4. declarative half ------------------------------------------------------
say "harnessctl init (scope: $SCOPE${WITH:+, modules: $WITH})"
bash "$HCTL" init --scope "$SCOPE" ${WITH:+--with "$WITH"} 2>&1 | sed 's/^/    /' \
  || die "harnessctl init failed"

# ---- 5. language servers ------------------------------------------------------
# The LSP plugins do not bundle their server binary. Installing one is a global
# npm change, so it stays opt-in; doctor reports it either way.
install_tool() {
  local bin="$1" pkgs="$2"
  command -v "$bin" >/dev/null 2>&1 && return 0
  if [ "$WITH_TOOLS" -eq 0 ]; then return 0; fi
  command -v npm >/dev/null 2>&1 || { warn "no npm, so $bin cannot be installed"; return 0; }
  say "installing language server: $pkgs"
  # shellcheck disable=SC2086
  npm install -g $pkgs >/dev/null 2>&1 && say "  done" || warn "  install failed — do it by hand: npm install -g $pkgs"
}
for p in $PROFILE_LIST; do
  case "$p" in
    python)     install_tool pyright-langserver "pyright" ;;
    typescript) install_tool typescript-language-server "typescript-language-server typescript" ;;
    # The other five language servers do not come from npm — csharp-ls is a
    # dotnet tool, sourcekit-lsp ships with Xcode, and the rest are brew or a
    # distribution package. --with-tools only knows `npm install -g`, so there
    # is nothing honest for it to do here and `harnessctl doctor` reports them
    # with the right command instead.
    csharp|cpp|lua|swift|kotlin) : ;;
  esac
done

# ---- 5b. shim for the user's own shell -----------------------------------------
# The plugin's bin/ lands on the PATH of Claude Code's *Bash tool*, not on the
# PATH of the terminal the user is sitting in. Typing `harnessctl` in zsh finds
# nothing, which reads as a broken install.
#
# A symlink would not survive either: the plugin cache is versioned
# (.../harness-core/1.6.0/bin/harnessctl) and every `claude plugin update`
# creates a new directory, so anything pinned to today's path breaks tomorrow.
# So this writes a shim that resolves the newest version at run time. It is a
# plain executable, which means it works the same in zsh, bash and fish.
#
# One shim per executable in the plugin's bin/, discovered rather than listed.
# A hardcoded name means the next executable ships with a documented terminal
# command that does not exist, and nothing fails to say so.
# The cache lives under the Claude config directory, which is $CLAUDE_CONFIG_DIR
# when set — the same resolution step 3 uses to locate harnessctl. Hardcoding
# $HOME/.claude here (as this did) meant a non-default config directory got a
# successful install and no shim: the glob matched nothing, the loop ran zero
# times, and a single warning was the only sign. The shim body resolves it at
# run time rather than baking today's value in, so moving the config directory
# later does not strand an already-written shim.
# The newest non-orphaned harness-core bin/ under a config directory, or empty.
# Same filter step 3 applies when locating harnessctl, for the same reason.
newest_bindir() {
  local c out=""
  for c in "$1"/plugins/cache/*/harness-core/*/; do
    [ -d "$c/bin" ] || continue
    [ -f "$c/.orphaned_at" ] && continue
    out="$out$c/bin
"
  done
  # Degrade to lexicographic where sort lacks -V, matching step 3 above —
  # wrong only across a digit-count boundary, and slightly-old beats none.
  if printf 'x' | sort -V >/dev/null 2>&1; then
    printf '%s' "$out" | grep -v '^$' | sort -V | tail -1
  else
    printf '%s' "$out" | grep -v '^$' | sort | tail -1
  fi
}

say "shell shim"
if mkdir -p "$BIN_DIR" 2>/dev/null; then
  bindir="$(newest_bindir "$CFG")"
  shimmed=0
  for exe in "$bindir"/*; do
    [ -f "$exe" ] && [ -x "$exe" ] || continue
    name="$(basename "$exe")"
    sed "s/@NAME@/$name/g" > "$BIN_DIR/$name" <<'SHIM'
#!/bin/sh
# @NAME@ shim — resolves the installed plugin at run time.
# Installed by agent-harness/install.sh. Safe to delete; re-created on install.
cfg="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
# Skip superseded copies. `claude plugin update` leaves the old version behind
# with an .orphaned_at marker and its bin/ emptied, and it can sort ABOVE the
# live one — so taking the highest version blindly picks a directory with
# nothing in it. Step 3 of install.sh has always filtered on these markers; the
# shim did not, and that asymmetry is the bug.
d=""
for c in "$cfg"/plugins/cache/*/harness-core/*/; do
  [ -f "$c/.orphaned_at" ] && continue
  [ -x "$c/bin/@NAME@" ] || continue
  d="$d$c/bin
"
done
if printf 'x' | sort -V >/dev/null 2>&1; then
  d=$(printf '%s' "$d" | grep -v '^$' | sort -V | tail -1)
else
  d=$(printf '%s' "$d" | grep -v '^$' | sort | tail -1)
fi
[ -n "$d" ] || { echo "@NAME@: harness-core plugin not found under $cfg. Install it first:" >&2
                 echo "  claude plugin install harness-core@agent-harness --scope user" >&2; exit 1; }
exec "$d/@NAME@" "$@"
SHIM
    chmod +x "$BIN_DIR/$name"
    say "  $BIN_DIR/$name"
    shimmed=$((shimmed + 1))
  done
  [ "$shimmed" -gt 0 ] || warn "  could not find harness-core's bin/ — check that the plugin installed."
  if [ "$BIN_DIR_ON_PATH" -eq 1 ]; then
    say "  already on PATH"
  else
    # Name the file for the shell the user actually runs, not for bash.
    case "${SHELL##*/}" in
      zsh)  rc="~/.zshrc" ;;
      fish) rc="~/.config/fish/config.fish" ;;
      *)    rc="~/.bashrc (or ~/.bash_profile)" ;;
    esac
    warn "  $BIN_DIR is not on PATH. Add it in $rc:"
    if [ "${SHELL##*/}" = fish ]; then
      say "    fish_add_path $BIN_DIR"
    else
      say "    export PATH=\"$BIN_DIR:\$PATH\""
    fi
    # jq landing here changes what the missing PATH entry costs. The guards do
    # not fail loudly without jq — each one disables itself with a single line
    # on stderr, which is the contract — so the harness would look installed and
    # block nothing.
    [ "$JQ_BOOTSTRAPPED" -eq 1 ] && \
      warn "  jq was installed there too, so until you do that Claude Code cannot see it — and every guard hook disables itself when jq is missing."
  fi
else
  warn "  cannot create $BIN_DIR, skipping — call the plugin path directly."
fi
echo

# ---- 6. doctor ----------------------------------------------------------------
say "harnessctl doctor"
bash "$HCTL" doctor --scope "$SCOPE" 2>&1 | sed 's/^/    /'
rc=$?

if [ -n "$DEP_FAILED" ]; then
  warn ""
  warn "Not installed — a dependency failed, so the profile that needs it cannot load:"
  for d in $DEP_FAILED; do warn "  $d"; done
  warn "Fix the cause (network, GitHub access) and run the installer again."
  exit 1
fi

[ "$CODEX_FAILED" -eq 0 ] || die "Claude is installed; Codex installation needs the correction named above"

cat <<EOF

Installed — both halves are in place.

  plugins     hooks, skills, commands, verifiers
  harnessctl  permissions, CLAUDE.md$([ "$SCOPE" = project ] && printf ', rules')

**Restart Claude Code.** Plugins load in a new session, and the guards start
working from then on. The shims above make harnessctl and harness-log callable
from any shell.

After restarting, check with:  harnessctl doctor
EOF
exit "$rc"
