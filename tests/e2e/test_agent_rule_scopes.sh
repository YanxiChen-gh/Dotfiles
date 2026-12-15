#!/bin/sh
set -eu

ROOT="$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)"
TMP=$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-e2e-agent-rule-scopes.XXXXXX")
trap 'rm -rf "$TMP"' EXIT INT TERM

fail() {
    printf 'FAIL: %s\n' "$*" >&2
    exit 1
}

FIXTURE="$TMP/generator"
mkdir -p "$FIXTURE"
cp -R "$ROOT/agent-rules" "$FIXTURE/agent-rules"
python3 "$FIXTURE/agent-rules/build.py" >/dev/null
python3 "$FIXTURE/agent-rules/build.py" --check >/dev/null

[ -f "$FIXTURE/cursor/rules/local-dev-environment.mdc" ] || fail "Cursor rules omit local-dev guidance"
[ ! -e "$FIXTURE/cursor/rules-work" ] || fail "generator emitted a work rules directory"
[ ! -e "$FIXTURE/claude/CLAUDE-work.md" ] || fail "generator emitted work Claude instructions"
[ ! -e "$FIXTURE/codex/AGENTS-work.md" ] || fail "generator emitted work Codex instructions"
[ ! -e "$FIXTURE/opencode/AGENTS-work.md" ] || fail "generator emitted work OpenCode instructions"

STALE_RULE="$FIXTURE/cursor/rules/stale-scope-test.mdc"
UNMANAGED_RULE="$FIXTURE/cursor/rules/unmanaged.mdc"
cp "$FIXTURE/claude/CLAUDE.md" "$STALE_RULE"
printf 'unmanaged rule\n' >"$UNMANAGED_RULE"
if python3 "$FIXTURE/agent-rules/build.py" --check >/dev/null 2>&1; then
    fail "generator did not detect an obsolete output"
fi
python3 "$FIXTURE/agent-rules/build.py" >/dev/null
[ ! -e "$STALE_RULE" ] || fail "generator did not remove an obsolete output"
[ "$(cat "$UNMANAGED_RULE")" = "unmanaged rule" ] || fail "generator changed an unmanaged rule"
python3 "$FIXTURE/agent-rules/build.py" --check >/dev/null

resolve_script_dir() {
    printf '%s\n' "$ROOT"
}

# shellcheck source=../../install.d/10-helpers.sh
. "$ROOT/install.d/10-helpers.sh"
# shellcheck source=../../install.d/40-cursor.sh
. "$ROOT/install.d/40-cursor.sh"
# shellcheck source=../../install.d/50-claude.sh
. "$ROOT/install.d/50-claude.sh"
# shellcheck source=../../install.d/60-codex.sh
. "$ROOT/install.d/60-codex.sh"
# shellcheck source=../../install.d/65-opencode.sh
. "$ROOT/install.d/65-opencode.sh"

HOME="$TMP/personal/home"
XDG_CONFIG_HOME="$HOME/.config"
export HOME XDG_CONFIG_HOME

mkdir -p "$HOME/.claude"
python3 - "$ROOT" "$HOME/.claude/settings.json" <<'PYFIXTURE'
import json
import sys
from pathlib import Path

commands = [f"bash {sys.argv[1]}/claude/hooks/verify-gate-pretooluse.sh", "other-hook"]
Path(sys.argv[2]).write_text(json.dumps({"hooks": {"PreToolUse": [
    {"matcher": "Bash", "hooks": [{"type": "command", "command": cmd} for cmd in commands]}
]}}))
PYFIXTURE
setup_claude_config >/dev/null
python3 - "$HOME/.claude/settings.json" <<'PYFIXTURE'
import json
import sys
from pathlib import Path

groups = json.loads(Path(sys.argv[1]).read_text())["hooks"]["PreToolUse"]
assert groups == [{"matcher": "Bash", "hooks": [{"type": "command", "command": "other-hook"}]}]
PYFIXTURE
setup_codex_config >/dev/null
setup_codex_config >/dev/null
setup_opencode_config >/dev/null

skill="$HOME/.agents/skills/codex-session-control"
[ "$(readlink "$skill")" = "$ROOT/codex/skills/codex-session-control/" ] || fail "Codex did not link its session-control skill"
[ -f "$skill/SKILL.md" ] || fail "Codex skill link is unreadable"
[ -f "$HOME/.agents/skills/troubleshoot-herdr/SKILL.md" ] || fail "shared skills were not linked"
[ -f "$HOME/.claude/skills/troubleshoot-herdr/SKILL.md" ] || fail "Claude omitted shared skills"

[ "$(readlink "$HOME/.claude/CLAUDE.md")" = "$ROOT/claude/CLAUDE.md" ] || fail "Claude did not link personal rules"
[ "$(readlink "$HOME/.codex/AGENTS.md")" = "$ROOT/codex/AGENTS.md" ] || fail "Codex did not link personal rules"
[ "$(readlink "$XDG_CONFIG_HOME/opencode/AGENTS.md")" = "$ROOT/opencode/AGENTS.md" ] || fail "OpenCode did not link personal rules"

HOME="$TMP/cursor/home"
XDG_CONFIG_HOME="$HOME/.config"
OS="linux"
export HOME XDG_CONFIG_HOME OS
mkdir -p "$HOME/.cursor/rules" "$HOME/.cursor/skills-cursor/example"
printf 'vendor skill\n' >"$HOME/.cursor/skills-cursor/example/SKILL.md"
printf 'unmanaged Cursor rule\n' >"$HOME/.cursor/rules/unmanaged.mdc"
printf 'colliding Cursor rule\n' >"$HOME/.cursor/rules/local-dev-environment.mdc"
setup_cursor >/dev/null
[ -L "$HOME/.cursor/rules/local-dev-environment.mdc" ] || fail "Cursor did not link personal rules"
[ -f "$HOME/.cursor/skills/troubleshoot-herdr/SKILL.md" ] || fail "Cursor omitted the shared skill"
[ "$(cat "$HOME/.cursor/skills-cursor/example/SKILL.md")" = "vendor skill" ] || fail "Cursor setup overwrote built-in skills"
[ "$(cat "$HOME/.cursor/rules/local-dev-environment.mdc.pre-dotfiles")" = "colliding Cursor rule" ] || fail "Cursor did not preserve a colliding unmanaged rule"
[ -f "$HOME/.cursor/rules/unmanaged.mdc" ] || fail "Cursor removed an unmanaged rule"

HOME="$TMP/switch/home"
XDG_CONFIG_HOME="$HOME/.config"
export HOME XDG_CONFIG_HOME
mkdir -p "$XDG_CONFIG_HOME/opencode/plugins"
printf 'unmanaged rules\n' >"$XDG_CONFIG_HOME/opencode/AGENTS.md"
setup_opencode_config >/dev/null
setup_opencode_config >/dev/null

[ "$(readlink "$XDG_CONFIG_HOME/opencode/AGENTS.md")" = "$ROOT/opencode/AGENTS.md" ] || fail "OpenCode did not link managed rules"
[ "$(cat "$XDG_CONFIG_HOME/opencode/AGENTS.md.pre-dotfiles")" = "unmanaged rules" ] || fail "OpenCode changed the preserved unmanaged backup"

for agent in claude codex; do
    HOME="$TMP/$agent-unmanaged/home"
    XDG_CONFIG_HOME="$HOME/.config"
    export HOME XDG_CONFIG_HOME
    if [ "$agent" = "claude" ]; then
        mkdir -p "$HOME/.claude"
        printf 'unmanaged instructions\n' >"$HOME/.claude/CLAUDE.md"
        setup_claude_config >/dev/null
        target="$HOME/.claude/CLAUDE.md"
    else
        mkdir -p "$HOME/.codex"
        printf 'unmanaged instructions\n' >"$HOME/.codex/AGENTS.md"
        mkdir -p "$HOME/.agents/skills/codex-session-control"
        printf 'custom skill\n' >"$HOME/.agents/skills/codex-session-control/SKILL.md"
        setup_codex_config >/dev/null
        [ "$(cat "$HOME/.agents/skills/codex-session-control/SKILL.md")" = "custom skill" ] || fail "Codex changed an unmanaged skill"
        target="$HOME/.codex/AGENTS.md"
    fi
    [ "$(cat "$target.pre-dotfiles")" = "unmanaged instructions" ] || fail "$agent did not preserve unmanaged instructions"
done

HOME="$TMP/claude-unmanaged-symlink/home"
XDG_CONFIG_HOME="$HOME/.config"
export HOME XDG_CONFIG_HOME
mkdir -p "$HOME/.claude"
ln -s "$ROOT/README.md" "$HOME/.claude/CLAUDE.md"
setup_claude_config >/dev/null
[ "$(readlink "$HOME/.claude/CLAUDE.md.pre-dotfiles")" = "$ROOT/README.md" ] || fail "Claude did not preserve an unmanaged Dotfiles symlink"
