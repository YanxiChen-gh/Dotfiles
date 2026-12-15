# shellcheck shell=sh
# Sourced by ../install.sh - function definitions only.

# Configure Codex defaults, global instructions, RTK reference, and shared skills.
setup_codex_config() {
    script_dir=$(resolve_script_dir) || return 1
    codex_dir="$HOME/.codex"
    mkdir -p "$codex_dir"

    codex_config_dir="${CODEX_HOME:-$codex_dir}"
    mkdir -p "$codex_config_dir"
    link_dotfiles_file "$script_dir/codex/config.toml" "$codex_config_dir/config.toml" || return 1
    echo "✅ Codex config.toml linked"

    if [ -f "$script_dir/codex/AGENTS.md" ]; then
        link_dotfiles_file "$script_dir/codex/AGENTS.md" "$codex_dir/AGENTS.md" || return 1
        echo "✅ Codex AGENTS.md linked"
    fi

    rtk_source="$script_dir/codex/RTK.md"
    if [ ! -f "$rtk_source" ]; then
        rtk_source="$script_dir/claude/RTK.md"
    fi
    if [ -f "$rtk_source" ]; then
        link_dotfiles_file "$rtk_source" "$codex_dir/RTK.md" || return 1
        echo "✅ Codex RTK.md linked"
    fi

    if [ -d "$script_dir/codex/skills" ]; then
        agent_skills_dir="$HOME/.agents/skills"
        mkdir -p "$agent_skills_dir"
        for skill_dir in "$script_dir/codex/skills"/*/; do
            [ -f "$skill_dir/SKILL.md" ] || continue
            target="$agent_skills_dir/$(basename "$skill_dir")"
            if [ -e "$target" ] || [ -L "$target" ]; then
                if [ -L "$target" ] && [ "$(readlink "$target")" = "$skill_dir" ]; then
                    continue
                fi
                echo "⚠️  Preserving unmanaged Codex skill: $target"
                continue
            fi
            ln -s "$skill_dir" "$target"
        done
        echo "✅ Codex skills linked"
    fi

    # Shared skills: use Codex's documented user-level Agent Skills path.
    if [ -d "$script_dir/shared-skills" ]; then
        agent_skills_dir="$HOME/.agents/skills"
        mkdir -p "$agent_skills_dir"
        for skill_dir in "$script_dir/shared-skills"/*/; do
            [ -d "$skill_dir" ] || continue
            name=$(basename "$skill_dir")
            target="$agent_skills_dir/$name"
            if [ -e "$target" ] || [ -L "$target" ]; then
                if [ -L "$target" ] && [ "$(readlink "$target")" = "$skill_dir" ]; then
                    continue
                fi
                echo "⚠️  Preserving unmanaged Codex skill: $target"
                continue
            fi
            ln -s "$skill_dir" "$target"
        done
        echo "✅ Codex shared skills linked"
    fi
}
