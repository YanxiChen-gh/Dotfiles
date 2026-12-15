#!/bin/sh

# Detect OS
case "$(uname -s)" in
    Darwin*) OS="macos" ;;
    Linux*)  OS="linux" ;;
    *)       OS="unknown" ;;
esac

SCRIPT_DIR=""

# Resolve the directory containing this installer without relying on GNU readlink.
resolve_script_dir() {
    if [ -n "$SCRIPT_DIR" ]; then
        printf '%s\n' "$SCRIPT_DIR"
        return 0
    fi

    script_path=$0
    case "$script_path" in
        */*) ;;
        *)
            resolved=$(command -v -- "$script_path" 2>/dev/null || true)
            if [ -n "$resolved" ]; then
                script_path=$resolved
            fi
            ;;
    esac

    script_dir=$(dirname -- "$script_path")
    SCRIPT_DIR=$(cd -- "$script_dir" 2>/dev/null && pwd -P)
    if [ -z "$SCRIPT_DIR" ]; then
        echo "⚠️  Warning: could not resolve script directory" >&2
        return 1
    fi
    printf '%s\n' "$SCRIPT_DIR"
}


# Load function definitions from install.d/ (order among definitions does not matter; all are defined before the orchestration below runs).
SCRIPT_DIR=$(resolve_script_dir) || exit 1
for _module in "$SCRIPT_DIR"/install.d/*.sh; do
    [ -f "$_module" ] && . "$_module"
done
# Install packages (Linux only)
if [ "$OS" = "linux" ]; then
    install_from_apt "lua5.4"
    install_from_apt "gh"
fi
install_python_if_missing
install_node_if_missing || exit 1
install_typescript_language_service

create_symlinks
install_neovim
setup_nvim_config
setup_cloudev_tasks
install_fzf || exit 1
setup_herdr_config
setup_treehouse_config
setup_wezterm_config
setup_herdr_opener_client
# Install tools from URLs
install_from_url "uv" "uv" "https://astral.sh/uv/install.sh"
install_from_url "Claude Code" "claude" "https://claude.ai/install.sh"
install_opencode
install_agent_browser || exit 1
install_orca || exit 1
install_from_url "herdr" "herdr" "https://herdr.dev/install.sh"
setup_herdr_opener_plugin
install_from_url "treehouse" "treehouse" "https://kunchenguid.github.io/treehouse/install.sh"
install_langsmith_cli

# Setup Cursor IDE
setup_cursor
install_cursor_extensions

# Setup MCP servers
setup_langsmith_mcp
setup_figma_mcp_cli || exit 1

install_agent_skill "vercel-labs/agent-browser" "agent-browser" || exit 1
remove_chrome_devtools_axi || exit 1
install_agent_skill "ogulcancelik/herdr" "herdr"

# Setup Claude Code config and commands
setup_claude_config
setup_opencode_config
install_herdr_opencode_integration
setup_codex_config || exit 1
setup_advisors
setup_rtk
setup_omp_integration || exit 1
setup_session_hub || exit 1
# Align Cursor MCP with Claude Code user config (after all claude mcp add steps)
sync_cursor_mcp_from_claude || true
setup_omp_rtk || true
