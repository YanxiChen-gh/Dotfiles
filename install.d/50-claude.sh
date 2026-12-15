# shellcheck shell=sh
# Sourced by ../install.sh - function definitions only.

# Setup Claude Code config: user-level CLAUDE.md and skills
setup_claude_config() {
    script_dir=$(resolve_script_dir) || return 1
    claude_dir="$HOME/.claude"
    mkdir -p "$claude_dir"

    if [ -f "$script_dir/claude/CLAUDE.md" ]; then
        link_dotfiles_file "$script_dir/claude/CLAUDE.md" "$claude_dir/CLAUDE.md" || return 1
        echo "✅ Claude Code CLAUDE.md linked"
    fi
    if [ -f "$script_dir/claude/RTK.md" ]; then
        link_dotfiles_file "$script_dir/claude/RTK.md" "$claude_dir/RTK.md" || return 1
        echo "✅ Claude Code RTK.md linked"
    fi

    # Symlink skills: claude/skills + shared-skills
    mkdir -p "$claude_dir/skills"
    for source_skills in "$script_dir/claude/skills" "$script_dir/shared-skills"; do
        if [ ! -d "$source_skills" ]; then
            continue
        fi
        for skill_dir in "$source_skills"/*/; do
            [ -d "$skill_dir" ] || continue
            name=$(basename "$skill_dir")
            rm -rf "$claude_dir/skills/$name"
            ln -s "$skill_dir" "$claude_dir/skills/$name"
        done
    done
    echo "✅ Claude Code skills linked"

    # Earlier installations registered hooks for scripts that are no longer installed.
    if [ -f "$claude_dir/settings.json" ]; then
        python3 - "$claude_dir/settings.json" "$script_dir" <<'PY'
import json
from pathlib import Path
import shlex
import sys

path = Path(sys.argv[1])
with path.open() as f:
    config = json.load(f)
hooks = config.get("hooks", {})
changed = False
for event, script in (
    ("PreToolUse", "verify-gate-pretooluse.sh"),
    ("PreToolUse", "pr-authoring-gate-pretooluse.sh"),
    ("PostToolUse", "comment-self-check.sh"),
):
    target = Path(sys.argv[2], "claude/hooks", script).resolve()
    groups = []
    for group in hooks.get(event, []):
        remaining = []
        for hook in group.get("hooks", []):
            try:
                words = shlex.split(hook.get("command", ""))
            except ValueError:
                words = []
            if words and words[-1].endswith("/" + script) and Path(words[-1]).expanduser().resolve() == target:
                changed = True
            else:
                remaining.append(hook)
        if remaining or "hooks" not in group:
            groups.append({**group, "hooks": remaining} if "hooks" in group else group)
    if event in hooks:
        hooks[event] = groups
if changed:
    path.write_text(json.dumps(config, indent=2) + "\n")
PY
    fi
}

# Advisor system (github.com/YanxiChen-gh/advisors): clone the context/skill repo and
# link the /advisor + /advisor-setup skills.
setup_advisors() {
    advisors_clone_or_pull() {
        # GIT_TERMINAL_PROMPT=0: on an unauthenticated machine, fail into the warning
        # path instead of stalling the install on a credential prompt.
        if [ -d "$2/.git" ]; then
            GIT_TERMINAL_PROMPT=0 git -C "$2" pull --ff-only --quiet 2>/dev/null || true
        else
            GIT_TERMINAL_PROMPT=0 git clone --quiet "$1" "$2" 2>/dev/null
        fi
    }

    if ! advisors_clone_or_pull https://github.com/YanxiChen-gh/advisors.git "$HOME/advisors"; then
        echo "⚠️  advisors repo not accessible - skipping advisor setup"
        return 0
    fi
    mkdir -p "$HOME/.claude/skills"
    for skill_dir in "$HOME/advisors/skills"/*/; do
        [ -d "$skill_dir" ] || continue
        name=$(basename "$skill_dir")
        rm -rf "$HOME/.claude/skills/$name"
        ln -s "$skill_dir" "$HOME/.claude/skills/$name"
    done
    echo "✅ advisor skills linked"
}
