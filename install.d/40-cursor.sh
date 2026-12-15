# shellcheck shell=sh
# Sourced by ../install.sh - function definitions only.

# Setup Cursor IDE configuration
# Symlinks settings, keybindings, snippets, and skills from Dotfiles
setup_cursor() {
    echo "Setting up Cursor IDE configuration..."

    # Skip if Cursor is not installed
    if ! command -v cursor >/dev/null 2>&1 && [ ! -d "/Applications/Cursor.app" ] && [ ! -d "$HOME/.cursor" ]; then
        echo "ℹ️  Cursor not installed, skipping Cursor setup."
        return 0
    fi

    script_dir=$(resolve_script_dir) || return 1
    cursor_dotfiles="$script_dir/cursor"

    if [ ! -d "$cursor_dotfiles" ]; then
        echo "⚠️  Warning: cursor/ directory not found in Dotfiles. Skipping Cursor setup."
        return 1
    fi

    # Determine Cursor config paths based on OS
    if [ "$OS" = "macos" ]; then
        cursor_user_dir="$HOME/Library/Application Support/Cursor/User"
        cursor_home_dir="$HOME/.cursor"
    else
        cursor_user_dir="$HOME/.config/Cursor/User"
        cursor_home_dir="$HOME/.cursor"
    fi

    # Create directories if they don't exist
    mkdir -p "$cursor_user_dir"
    mkdir -p "$cursor_home_dir"

    if [ -f "$cursor_dotfiles/settings.json" ]; then
        echo "Setting up Cursor settings.json..."
        rm -f "$cursor_user_dir/settings.json"
        ln -s "$cursor_dotfiles/settings.json" "$cursor_user_dir/settings.json"
        echo "✅ settings.json linked"
    fi

    # Symlink keybindings.json
    if [ -f "$cursor_dotfiles/keybindings.json" ]; then
        echo "Linking Cursor keybindings.json..."
        rm -f "$cursor_user_dir/keybindings.json"
        ln -s "$cursor_dotfiles/keybindings.json" "$cursor_user_dir/keybindings.json"
        echo "✅ keybindings.json linked"
    fi

    # Symlink snippets directory
    if [ -d "$cursor_dotfiles/snippets" ]; then
        echo "Linking Cursor snippets..."
        rm -rf "$cursor_user_dir/snippets"
        ln -s "$cursor_dotfiles/snippets" "$cursor_user_dir/snippets"
        echo "✅ snippets linked"
    fi

    for skill_dir in "$script_dir/shared-skills"/*; do
        [ -f "$skill_dir/SKILL.md" ] || continue
        target="$cursor_home_dir/skills/${skill_dir##*/}"
        [ ! -e "$target" ] && [ ! -L "$target" ] || continue
        mkdir -p "$cursor_home_dir/skills" && ln -s "$skill_dir" "$target" || return 1
    done

    # Agent hooks (RTK shell rewrite for Cursor Agent)
    if [ -f "$cursor_dotfiles/hooks.json" ]; then
        echo "Linking Cursor hooks.json..."
        rm -f "$cursor_home_dir/hooks.json"
        ln -s "$cursor_dotfiles/hooks.json" "$cursor_home_dir/hooks.json"
        echo "✅ hooks.json linked (RTK preToolUse)"
    fi

    # Symlink personal rules
    if [ -d "$cursor_dotfiles/rules" ]; then
        echo "Linking Cursor rules..."
        mkdir -p "$cursor_home_dir/rules"
        for rule in "$cursor_home_dir/rules"/*.mdc; do
            [ -L "$rule" ] || continue
            case "$(readlink "$rule")" in
                "$cursor_dotfiles/rules/"*) rm -f "$rule" ;;
            esac
        done
        for rule in "$cursor_dotfiles/rules"/*.mdc; do
            [ -f "$rule" ] || continue
            name=$(basename "$rule")
            link_dotfiles_file "$rule" "$cursor_home_dir/rules/$name" || return 1
        done
        for backup in "$cursor_home_dir/rules"/*.mdc.pre-dotfiles; do
            [ -e "$backup" ] || [ -L "$backup" ] || continue
            target=${backup%.pre-dotfiles}
            if [ ! -e "$target" ] && [ ! -L "$target" ]; then
                mv "$backup" "$target"
            fi
        done
        echo "✅ rules linked"
    fi

    echo "✅ Cursor configuration setup complete"
}

# Install extensions from a file
# Usage: install_extensions_from_file <file_path>
install_extensions_from_file() {
    extensions_file="$1"
    
    [ -f "$extensions_file" ] || return 1

    installed=0
    failed=0
    while IFS= read -r extension || [ -n "$extension" ]; do
        # Skip empty lines and comments
        [ -z "$extension" ] && continue
        case "$extension" in \#*) continue ;; esac

        echo "  Installing $extension..."
        if cursor --install-extension "$extension" 2>/dev/null; then
            installed=$((installed + 1))
        else
            echo "    ⚠️  Failed to install $extension"
            failed=$((failed + 1))
        fi
    done < "$extensions_file"

    echo "  Installed: $installed, failed: $failed"
}

# Install Cursor extensions from extensions.txt
install_cursor_extensions() {
    echo "Installing Cursor extensions..."
    script_dir=$(resolve_script_dir) || return 1

    # Check if cursor CLI is available
    if ! command -v cursor >/dev/null 2>&1; then
        echo "⚠️  Warning: 'cursor' command not found. Skipping extension installation."
        echo "   Extensions can be installed manually or after adding cursor to PATH."
        echo "   On macOS: Add /Applications/Cursor.app/Contents/Resources/app/bin to PATH"
        return 1
    fi

    # Install extensions
    if [ -f "$script_dir/cursor/extensions.txt" ]; then
        echo "Installing personal extensions..."
        install_extensions_from_file "$script_dir/cursor/extensions.txt"
    fi

    echo "✅ Extension installation complete"
}
