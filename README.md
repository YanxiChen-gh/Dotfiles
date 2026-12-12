# Dotfiles

Personal shell and agent configuration for Claude Code, omp, OpenCode, Codex, and Cursor.

## Install layout

`install.sh` is a thin dispatcher: it resolves its own directory, sources every function module under `install.d/*.sh`, then runs the orchestration sequence at the bottom. Each module holds the setup functions for one concern (`10-helpers`, `20-mcp`, `30-system`, `35-agent-helpers`, `36-herdr-opener`, `40-cursor`, `50-claude`, `60-codex`, `65-opencode`, `66-omp`, `67-session-hub`, `70-rtk`, `80-tools`, `90-work`); definition order among modules doesn't matter since everything is sourced before the orchestration calls run. `verify-dotfiles.sh` `sh -n`s and shellchecks every module.

## Shared agent style guides

[PR authoring](agent-rules/guides/pr-authoring.md) is the substantive style standard for code, tests,
comments, and PR descriptions. [Review voice](agent-rules/guides/review-tone.md) governs review feedback.
The `agent-rules/` sources embed instructions to read these guides in Claude, Codex, and OpenCode's
generated main prompts; OMP reuses the OpenCode prompt. Cursor loads the same task-guide pointer and applies the review voice when drafting feedback. Skills, hooks, and evaluation tools
reference the same guides. Repository requirements and publishing permissions remain separate.

Run `python3 agent-rules/build.py` after changing prompt sources or the manifest.

## Orca agent control

`install.sh` reuses a working `orca` or `orca-ide` CLI, including the CLI supplied by a managed remote Orca runtime, and exposes it as `~/.local/bin/orca`. On Linux hosts without one, it downloads the official stable AppImage and extracts it under `~/.local/share/orca`, without FUSE or root access. On other platforms, install Orca and register its CLI in Settings > General > Orca CLI first.

Each installer run installs or refreshes the bundled `orca-cli`, `orchestration`, and `orca-per-workspace-env` skills for Claude, Codex, Cursor, OpenCode, and OMP. The shared copies live under `~/.agents/skills`; Orca preserves modified or unrelated skills and reports skipped placements. Guides stay matched to the installed CLI through `orca skills get <name>`. This uses Orca's [headless skill installer](https://www.onorca.dev/docs/cli/skills).

Check `orca --version`, `orca skills installed`, and `orca status --json`. Skills can install without a running runtime; controlling workspaces and agents requires a reachable Orca runtime. On a fresh CDE, connect or start Orca separately using its [remote server setup](https://www.onorca.dev/docs/remote-servers). Credentials, pairing links, and running services are managed outside Dotfiles. New agent sessions discover the installed skills.

## Repositories on Ona

On Ona (`IS_ON_ONA=true`), `install.sh` clones `YanxiChen-gh/Dotfiles` into `/workspaces/Dotfiles` and `VantaInc/langsmith_custom_apps` into `/workspaces/langsmith_custom_apps` after the work GitHub authentication step. Existing checkouts are preserved without pulling; conflicting destinations or clone failures stop installation. Set `ONA_REPOSITORIES_DIR` to use another parent directory.

## Default shell on Ona

In Vanta's Ona remote dev env (detected via `IS_ON_ONA`), interactive shells default to zsh. `install.sh` adds a runtime-gated guard to `~/.bashrc` that hands interactive bash sessions over to zsh, and best-effort `chsh`'s the login shell when run inside Ona. The guard is a no-op on a personal machine (where `IS_ON_ONA` is unset) - `chsh` alone isn't enough because Ona SSHs in via `exec -l $SHELL -i` with `$SHELL=/bin/bash` and a container's `/etc/passwd` can reset on rebuild.

## Workline activity

On work installs (`WORK_MACHINE=1`), Dotfiles starts the Workline reporter for linked Codex sessions. It uses the host's existing Workline access and waits for a Codex app-server control socket. It resolves the host ID from the local organizer configuration or verified linked sessions. Set `WORKLINE_CODEX_HOST_ID` at install time when multiple host identities match.

On macOS, launchd starts the reporter at login. On Linux, the installer uses the user systemd service when available. On CDEs without a user service manager, the installer starts it in the background and the next zsh login or interactive shell restarts it if it has stopped. Reporter files and fallback logs are under `~/.local/share/workline-activity`.

## Herdr remote browser opening

Herdr resolves Ctrl-clicked pane URLs on its server, so `herdr --remote` otherwise launches the browser on the remote machine. Use `herdr-remote <ssh-target>` instead to create a fail-closed, loopback-only SSH relay. On macOS, a link pairs the originating full-screen **WezTerm** window on the left with a dedicated **Google Chrome** window on the right in native macOS Split View. Subsequent links open tabs in that window without rebuilding the layout. Closing that browser restores the terminal's full width; the next link creates a new partner. Normal browser windows, the browser profile, system URL handlers, and local Herdr sessions are unchanged.

The macOS installer compiles `herdr/split-view.swift` with Apple's Command Line Tools and installs `~/.local/libexec/dotfiles/herdr-split-view`. No window manager or persistent automation service is required. Existing `opener` services are not stopped or reconfigured; this macOS workflow no longer uses them. To install only this integration from the checkout:

```sh
(
    DOTFILES_SOURCE=$(pwd -P)
    resolve_script_dir() { printf '%s\n' "$DOTFILES_SOURCE"; }
    . ./install.d/10-helpers.sh
    . ./install.d/36-herdr-opener.sh
    OS=macos setup_herdr_opener_client
)
```

Keep Google Chrome as the default HTTP(S) browser and start from an unpaired native full-screen WezTerm window. Allow the launching terminal **WezTerm** under **System Settings > Privacy & Security > Accessibility**, and allow it to control **Google Chrome** under **Automation** when macOS prompts. Accessibility supplies the focused terminal identity and Mission Control controls; Automation creates and navigates only the dedicated Chrome window. Screen Recording is not required. Do not interact with Mission Control or switch windows during pairing. The operation refuses ambiguous terminal Spaces, another existing terminal partner, or missing permissions rather than accepting a picker or substituting desktop tiling. Errors return to Herdr's plugin action.

The helper captures the focused terminal and its display before activating Chrome, then uses native Mission Control drag-and-drop to join that terminal's full-screen Space. Read-only SkyLight queries match native Space membership to window IDs, including when several terminals have duplicate or changing titles. Native tile membership and visible left/right geometry are checked before success is returned. Window identifiers are stored privately in `~/.local/state/herdr-split-view/windows.json`; URLs are not stored there. The association lasts for the terminal and Chrome processes; restarting either may create a new dedicated browser window.

macOS has no public Split View automation API. This implementation depends on private, read-only SkyLight metadata and Mission Control's Accessibility hierarchy, so OS changes can require an update. It does not use private APIs to move windows, disable SIP, or bypass permissions. The UI expects English `Mission Control`, `Spaces Bar`, and `WezTerm & Google Chrome` labels. It respects macOS's native divider ratio rather than forcing equal widths. Multiple terminal windows on one display are supported; multi-display operation requires separate hardware verification.

Update the remote checkout's `herdr/remote-opener/open_url.py` as well as the Mac wrapper when deploying this change. Native transitions exceed the old two-second reply timeout; the updated plugin allows 90 seconds while keeping connection and malformed-request timeouts short. Preserve any remote uncommitted work when transferring the patch. An already-running Mac relay keeps its previous backend until its `herdr-remote` client reconnects. Reconnect only the client; remote agents and the Herdr server do not need restarting. For an already-installed plugin linked to the updated checkout, each click launches the Python script again. If the plugin has not been linked, run the existing targeted setup on the Linux host:

```sh
(
    DOTFILES_SOURCE=$(pwd -P)
    resolve_script_dir() { printf '%s\n' "$DOTFILES_SOURCE"; }
    . ./install.d/36-herdr-opener.sh
    OS=linux HERDR_REMOTE_OPENER_SERVER=1 setup_herdr_opener_plugin
)
```

The relay trusts the remote account: while attached, a process on that account can request an HTTP(S) URL. The Mac validates it again and passes it as a process argument, never as executable source. Query strings, percent encoding, and fragments are forwarded unchanged. The remote host must provide `ss`; the wrapper refuses to start Herdr unless it confirms that the forwarded port is bound only to `127.0.0.1`. One relay can own a remote target at a time. The non-macOS wrapper retains its existing Unix-socket opener backend.

## Herdr task workspaces

`prefix+a` opens a repository-first task-workspace picker with a stable inventory independent of the invoking checkout. `HERDR_REPO_HOME` sets the canonical repo home; Ona and Cursor Cloud default to `/workspaces`, while other environments default to `$HOME/workspaces`. The picker lists the current repository first, then direct child Git repositories under that home, followed by direct children under optional colon-delimited `HERDR_REPO_ROOTS` migration roots. Linked and Treehouse worktrees collapse into their canonical primary repository entry. `Open local path...` accepts any existing Git checkout, while `Clone GitHub repository...` creates the canonical home if needed, clones there by default, and continues through the same checkout setup.

In the option lists, **Left** (or **Alt+Left**) returns to the previous selection; at the repository list it stays there. Repository-path and GitHub-repository text fields use **Alt+Left** for back, leaving Left available for cursor movement. **Esc** cancels setup. Back navigation is available through the editor choice, before the initial-prompt screen.

Fresh checkout mode keeps Treehouse as the exclusive worktree owner. Shared mode can use a selected repository's primary checkout or the current unmanaged linked checkout. A Treehouse-managed current checkout cannot back a second workspace; use `prefix+c` for another tab in its owning workspace. `prefix+shift+a` remains the no-picker shortcut for a fresh current-repository worktree with an agent and nvim.

The default Agent sidebar layout gives the workspace title its own line, with the tab and agent type underneath. OpenCode retains its custom subagent layout. After syncing the config, use Herdr's `reload config` menu action to apply the layout without restarting panes.

## Phone session hub

The installer adds [omp-session-hub](https://github.com/YanxiChen-gh/omp-session-hub) after OMP. `install.d/67-session-hub.sh` pins an immutable app commit and verifies the downloaded codeload archive's SHA-256 before running its installer. The app installs dependency-free versions under `~/.local/share/omp-session-hub` and exposes `~/.local/bin/omp-session-hub`; user state is not replaced. To select another immutable version, provide both `OMP_SESSION_HUB_REVISION` (40-character commit) and `OMP_SESSION_HUB_SHA256` (matching archive checksum). `OMP_SESSION_HUB_PREFIX` changes the app prefix. `OMP_EXPERIMENT=0` skips both OMP and hub installation.

On Ona or Cursor Cloud, the installer installs and ensures the loopback hub service on port **4317**, using this checkout's `herdr/session-hub-adapter.py`. The app's durable supervisor restarts failed children. Interactive zsh startup and task launches also ensure it is running after an environment restart. On macOS, the installer installs and ensures a per-user launchd gateway on port **8787**, which binds the active private LAN address and proxies only to `127.0.0.1:4317`.

The dashboard sorts sessions by **Input required**, **Working**, **Idle**, then **Activity unknown**, with amber input-required accents, blue working accents, and text labels. Idle means no turn is running, not that the task is finished; OMP's registry does not publish task completion.

Forward the CDE's hub port **4317** to the Mac's local port **4317** in the IDE, then open `http://<Mac-LAN-address>:8787` on a phone connected to the same trusted LAN. This is a separate local port forward, not the remote browser-opener relay. The gateway does not discover or substitute other upstream ports. Without the forward, the dashboard reports an upstream connection failure. Set `OMP_SESSION_HUB_PORT` or `OMP_SESSION_HUB_GATEWAY_PORT` before setup to change the corresponding ports, and keep the IDE forward aligned.

There is **no application login or TLS**. Every device able to reach the gateway can discover and control published OMP sessions and create workspaces. Use a trusted private LAN only; do not expose either port publicly or through an internet-sharing service. OMP collaboration links are control capabilities and must not be shared or logged.

The phone and desktop share the launcher's canonical repository inventory, GitHub clone handling, and workspace creation. Fresh checkouts remain owned by Treehouse until their workspace closes, even if the HTTP request or hub exits. A new tab in an existing workspace preserves its pane working directory, including a Treehouse-owned checkout, without starting another Treehouse owner. Phone-created agent sessions always use OMP; shell-only workspaces report readiness without requiring a collaboration host. OMP setup manages `collab.autoStart=control`, so newly started sessions publish a control host.

**Close session** stops the selected live OMP agent by closing its exact Herdr pane, like `prefix+x`; saved session history is kept. The confirmation previews whether this also closes the last pane's tab or workspace. Other panes, sibling sessions, and editor splits stay open. Herdr handles last-pane cleanup, including the normal Treehouse checkout owner lifecycle. Closing is unavailable for view-only sessions or sessions without one exact foreground Herdr match.

The adapter's `close-preview` command accepts `{"host":{"instanceId":"…","generation":1,"pid":123,"sessionId":"…","access":"control"}}` and returns a `target` containing `paneId`, `terminalId`, `tabId`, `workspaceId`, `closesTab`, and `closesWorkspace`. Its `close` command requires the same host and exact preview `target`. Both recheck the OMP registry using the inherited configuration and target the configured Herdr server, including from a background hub service. Matching uses native OMP session metadata and the registry PID in the pane's foreground processes, never its directory or title. Close rechecks identity and last-pane impacts before explicit native pane closure; changed or ambiguous selections are refused. If close fails or times out, refresh the dashboard and inspect Herdr before trying again.

OMP can publish an empty session before writing its history file. For that documented lazy state, the adapter validates the UUID in OMP's canonical `<timestamp>_<sessionId>.jsonl` resume reference against the live registry, in addition to foreground PID and terminal checks. Arbitrary missing paths, conflicting saved headers, and stale identities are refused; closing does not create a history file. See [OMP session storage](https://github.com/can1357/oh-my-pi/blob/v18.12.5/docs/session.md#on-disk-layout).

Inspect services with `omp-session-hub service status hub` in the CDE or `omp-session-hub service status gateway` on the Mac. `service ensure hub` / `service ensure gateway` recover installed services; `service stop hub` / `service stop gateway` stop them. Creation failures return a bounded diagnostic and retain a private temporary launcher log, never its contents in HTTP output. If creation times out, inspect Herdr before retrying because the detached Treehouse owner may still be provisioning the workspace.

## Herdr troubleshooting

`prefix+t` (`Ctrl+G`, then `T`) asks for permission, whether to include the originating session's history, and an optional problem note. It opens a separate `troubleshoot` workspace in the existing Dotfiles checkout and uses the same OMP/OpenCode selection as `prefix+a`, without Treehouse, a new worktree, or an editor split. `prefix+a` is unchanged.

Choose **Diagnose** for read-only investigation, **Fix locally** for scoped repairs without publishing, or **Fix, ship, and sync** to additionally authorize the relevant Dotfiles fix on `main` and this machine's targeted sync. The last confirmed choice appears first but must be selected again. These are agent instructions, not a security sandbox; disruptive actions still require specific permission.

**Include current session history** is selected by default. The launcher captures a bounded recent excerpt from the exact OMP or OpenCode session before creating the workspace, with a native source reference for older context. It follows persisted conversation state, excludes structured reasoning and binary attachments, and does not resume the original agent. When native history is unavailable, recent terminal output is attached as clearly labelled partial context. **Start without session history** skips history discovery and capture entirely. With usable context, submit a blank note with `Ctrl+S` to investigate the latest evidenced failure; otherwise a note is required. `Ctrl+C` cancels the note without launching, and cancelling either picker opens nothing.

The launcher passes the original machine, workspace, pane, working directory, and source/installed Dotfiles paths to the [troubleshooting skill](shared-skills/troubleshoot-herdr/SKILL.md). `setup_herdr_config` links the launcher directory at `~/.config/herdr/launchers` to the same checkout as the config, so a stale `DOTFILES_DIR` cannot redirect troubleshooting to an older copy. It also links the skill for agent discovery on both personal and work machines. An existing agent can read the same skill if the shortcut cannot launch.

Problem text and the context snapshot live in private temporary files until the launched agent exits. An unconfirmed submission retains those files and its workspace for inspection; do not blindly retry. Mode preferences contain no conversation data. History and terminal output are not secret-sanitized: exclude history for sensitive sessions, and do not put secrets in the problem note.

## Editor (Vim / Neovim)

`.vimrc` at the repo root is symlinked to `~/.vimrc` by `create_symlinks` (vim-plug installs any missing plugins on startup). Neovim reads `~/.config/nvim/init.vim` rather than `~/.vimrc`, so `setup_nvim_config` links `nvim/init.vim` (which sources `~/.vimrc`) and `nvim/lsp.lua` there. Neovim uses its native LSP client with project-local TypeScript 7 `tsgo` when available and Mason's `typescript-language-server` with a pinned TypeScript 6 language-service fallback otherwise. Mason also installs and configures Bash and Go language servers; Java and OCaml servers are included when Java 21+ and opam are available.

For TypeScript navigation in Neovim, `gd` prefers the source implementation, `gD` requests the protocol definition, `Ctrl-w ]` opens a definition in a split, `gy` opens the type definition, `gi` opens implementations, `gr` lists references, and `K` shows documentation. Use `Ctrl-o` and `Ctrl-i` to move backward and forward through the jump list. Run `:checkhealth vim.lsp` when a server does not attach.

Run `:Mason` to inspect managed language servers. In that window, `U` updates every installed tool; `:MasonUpdate` refreshes the package registry. Use `:checkhealth mason` for installation problems and `:checkhealth vim.lsp` for server attachment or root-detection problems.

If you already keep a hand-managed `~/.config/nvim/init.vim`, note that `install.sh` replaces it with this symlink (same declarative-clobber behavior as the other dotfile links).

## Terminal colors (iTerm2)

`terminal/gruvbox-dark.itermcolors` is the iTerm2 color preset. iTerm imports presets through its GUI, not a symlink: **Settings → Profiles → Colors → Color Presets → Import…**, pick the file, then select it from the same menu.

## Tinycast search shortcuts

Use the existing [GitHub extension](https://www.raycast.com/raycast/github) for inline PR search:

1. In Tinycast **Settings > Extensions > Install > Search Registries**, install **GitHub** from the **Raycast Store** (prebuilt).
2. Open **Search Pull Requests** and complete GitHub sign-in in the browser when prompted.
3. In **Settings > Extensions**, choose GitHub's **Configure** and set **Default Search Terms** to `author:@me in:title,body`. This preference also affects its issue and discussion searches.
4. In **Settings > Extensions**, set the **Search Pull Requests** command's alias to `pr`.

Summon Tinycast, type `pr`, open **Search Pull Requests**, and append search text to the prefilled qualifiers. Keep `author:@me in:title,body` in the search field to search your PR titles and descriptions. The upstream command supplies `is:pr archived:false` without an open/closed state filter, so it includes open, closed, and merged PRs in non-archived repositories. Inline results and sign-in still need verification in Tinycast 0.12.1.

Restore Glean browser search from [tinycast/quicklinks.json](tinycast/quicklinks.json):

1. In Tinycast **Settings > Quicklinks**, enable quicklinks and **Show in launcher**.
2. Run **Import Quicklinks** and select this checkout's `tinycast/quicklinks.json`.
3. In **Search Glean**'s Settings row, manually set alias `gl`. Leave the PR browser fallback's alias empty so `pr` belongs to the extension.

Summon Tinycast, type `gl`, select **Search Glean**, press **Tab** to focus **Query**, enter search text, and press **Enter**. It opens Glean in the browser using the signed-in Glean account; Tinycast URL-encodes the query automatically.

The import also includes **Search My PRs (Browser)** as a fallback, using `is:pr author:@me in:title,body` and the browser's signed-in GitHub user, across open, closed, and merged PRs. Search for it by name and fill **Query** with **Tab** as above.

Import skips quicklinks whose name or URL already exists; edit an existing entry to update it. `install.sh` does not import these definitions.

References: [Tinycast extension installation](https://tinycast.dev/docs/extensions/installing/), [configuration](https://tinycast.dev/docs/extensions/customising/), [compatibility and sign-in](https://tinycast.dev/docs/extensions/compatibility/), [GitHub search command](https://github.com/raycast/extensions/blob/main/extensions/github/src/search-pull-requests.tsx), [GitHub preferences](https://github.com/raycast/extensions/blob/main/extensions/github/package.json), [Tinycast quicklinks](https://tinycast.dev/docs/launcher/quicklinks/), [aliases](https://tinycast.dev/docs/launcher/aliases/).

## Claude Code → Cursor workspace skill sync

`sync-claude-skills-to-repo.sh` copies skills from a repository’s `.claude/skills` and `.claude/plugins/*/skills` into that repo’s `.cursor/skills/_cc_sync/`, rewriting Claude `@file` include lines into explicit “read these paths” instructions for Cursor.

This is **not** `sync-cursor-app-to-dotfiles.sh`, which exports your local Cursor app settings **into** this Dotfiles repo.

### Usage

```sh
# Script resolves its own directory when run via PATH (command -v); README in _cc_sync embeds that path.
sync-claude-skills-to-repo.sh /path/to/work/repo

# Preview
sync-claude-skills-to-repo.sh --dry-run /path/to/obsidian

# Also copy plugin agents to `.cursor/commands/`
sync-claude-skills-to-repo.sh --agents /path/to/obsidian

# Optional JSON at repo root or --config FILE: { "ignore_targets": ["skills-noisy-thing"] }
```

After pulling changes under `.claude/` in a work repo, re-run the script so Cursor sees updated skills.

### Hooks and settings

Claude Code hooks (`PostToolUse`, etc.) and Cursor hooks (`postToolUse`, etc.) are different systems. See [cursor/HOOKS_AND_CLAUDE_SETTINGS.md](cursor/HOOKS_AND_CLAUDE_SETTINGS.md).

### RTK (token-optimized shell output)

[RTK](https://github.com/rtk-ai/rtk) rewrites agent shell commands (`git status`, `cargo test`, `rg`, etc.) to compact output - typically 60–90% fewer tokens on dev workflows. `install.sh` installs the binary and enables it for all five agents:

- **Claude Code** - `PreToolUse` hook in `~/.claude/settings.json` (automatic bash rewrite)
- **OpenCode** - `tool.execute.before` plugin in `~/.config/opencode/plugins/rtk.ts`
- **omp** - native `rtk init --agent omp` integration when supported
- **OpenAI Codex (GPT)** - [`codex/AGENTS.md`](codex/AGENTS.md) + [`codex/RTK.md`](codex/RTK.md) symlinked to `~/.codex/AGENTS.md` and `RTK.md`
- **Cursor** - `preToolUse` hook in [`cursor/hooks.json`](cursor/hooks.json) (symlinked to `~/.cursor/hooks.json`)

Check savings anytime: `rtk gain`. Telemetry is disabled by default (`RTK_TELEMETRY_DISABLED=1` during install).

**Headroom** ([headroom-ai](https://github.com/chopratejas/headroom)) is not installed by default: it already bundles RTK for shell output, and its Cursor integration routes all model traffic through a local proxy (override API base URL). That conflicts with Cursor’s hosted billing and cloud agents. Install manually if you want MCP/proxy-level compression: `uv tool install 'headroom-ai[proxy,mcp]'`.

### Shared agent rules (single source)

Rules that more than one tool shares live once under `agent-rules/`: a tool-agnostic body (`<name>.md`) plus per-tool settings in `rules.json`. Each rule's canonical `scope` is `personal`, `work`, or `both` (the default). `agent-rules/build.py` compiles scoped aggregates for Claude, Codex, and OpenCode plus Cursor `.mdc` files under `cursor/rules/` and `cursor/rules-work/`. The installer selects work aggregates only when `WORK_MACHINE=1`. Edit the source and re-run `python3 agent-rules/build.py`; never hand-edit generated instructions. `verify-dotfiles.sh` runs `build.py --check` and fails on drift, so the copies can't diverge. Adding a tool is a new emitter in `build.py`; adding a rule is a new source file plus a `rules.json` entry.

### OpenCode

`install.sh` installs OpenCode with the official installer, links [`opencode/opencode.jsonc`](opencode/opencode.jsonc) into `$XDG_CONFIG_HOME/opencode/` (default `~/.config/opencode/`), and selects GPT-6.3 Astra with High reasoning for all four configured agents. Existing unmanaged files are moved once to a `.pre-dotfiles` backup rather than deleted. [`opencode-claude-auth`](https://github.com/griffinmartin/opencode-claude-auth) is pinned and loaded as an npm plugin so Anthropic models can reuse Claude Code's SSO credentials without storing them in this repo. It is a community workaround that may be affected by Anthropic's terms or OAuth changes. On macOS it also copies credentials from Keychain into OpenCode's mode-`0600` `auth.json`; Linux already uses Claude Code's credentials file.

OpenCode uses the same generated global rules and discovers skills under `~/.claude/skills` and `~/.agents/skills`. On work machines the installer links the Obsidian AI Platform plugin's skills into the shared Agent Skills directory, so OpenCode, omp, and Codex use the same skill sources without copied snapshots. A wrapper in `~/.local/bin` enables OpenCode's official auto mode for TUI and `run` sessions while preserving explicit deny rules; Herdr resume launches are spaced by 15 seconds to avoid concurrent cold-start stalls. OpenCode also links a `vanta-doc-discovery` adapter that reads the current Obsidian worktree's repository skill and maps its Claude-specific behavior.

#### Slack attention notifications

OpenCode can notify a private Slack channel when a root session waits for permission or an answer, stops with an error, or returns idle after doing work. Permission alerts wait three seconds and are cancelled when auto mode resolves the exact request, so transient internal approvals do not page you. Child sessions, concurrent permission bursts, and duplicate idle events are suppressed. Messages include the escaped session title, workspace, agent, reason, and change summary when available; they never include prompts, error messages, or tool output. Delivery is best-effort with a five-second timeout and never blocks the agent.

The notifier uses a personal Slack app because Slack suppresses notifications for messages posted as yourself. Set it up once:

1. Create a private one-person notification channel in Slack and set its channel notifications to every new message.
2. At [api.slack.com/apps](https://api.slack.com/apps), create an app from scratch, request workspace approval if prompted, enable **Incoming Webhooks**, and add a webhook for the private channel.
3. Capture the copied webhook without putting it in chat, source control, or shell history. Run the command below in your own terminal, paste when prompted, and press Enter. It refuses to overwrite an existing credential.

   ```sh
   (file="$HOME/.claude/secrets/slack-webhook.txt"; mkdir -p "$(dirname "$file")"; chmod 700 "$(dirname "$file")"; test ! -e "$file" || { printf 'Webhook already exists: %s\n' "$file" >&2; exit 1; }; umask 177; printf 'Paste Slack webhook: ' >&2; IFS= read -r -s webhook; printf '\n' >&2; printf '%s\n' "$webhook" >"$file"; unset webhook)
   ```

4. Quit and restart OpenCode so it loads the updated harness plugin.
5. Test delivery with `printf 'OpenCode Slack notification test\n' >/tmp/slack-notify-test.txt && ~/.local/bin/slack-webhook-post.sh default /tmp/slack-notify-test.txt`.

The installer links the transport at `~/.local/bin/slack-webhook-post.sh` but never creates or modifies the secret. Set `AGENT_SLACK_NOTIFICATIONS=0` before launching OpenCode to disable delivery temporarily. Rotate a leaked webhook in the Slack app settings, then replace the local file using the same mode-600 boundary.

### Shared global skills (Claude + OpenCode + omp + Cursor + Codex)

Skills under `shared-skills/` are symlinked to `~/.claude/skills`, `~/.cursor/skills`, and the open Agent Skills path at `~/.agents/skills` when `WORK_MACHINE=1`, so one copy works across tools. The Obsidian AI Platform plugin uses the same shared path for OpenCode, omp, and Codex while Claude Code loads the plugin natively and Cursor receives its generated workspace copies. Managed AI Platform links follow the active Obsidian checkout; unrelated existing skills are preserved. Claude Code, Codex, OpenCode, omp, and Cursor discover their applicable paths natively. Cursor manages its built-in skills.

### Codex defaults and session control

The installer symlinks [`codex/config.toml`](codex/config.toml) to `${CODEX_HOME:-~/.codex}/config.toml`, setting `gpt-6.3-astra` with High reasoning and Auto-review (`on-request`, `auto_review`, `workspace-write`) on each host provisioned with Dotfiles. Existing configuration is preserved as `config.toml.pre-dotfiles`. Settings edited through the symlink also update the Dotfiles source. Project, profile, and existing-chat overrides can still take precedence. The desktop app remembers its permission-mode selection separately per host; its first-time UI selection may still require choosing Auto-review.

The installer links `codex/skills/` into `~/.agents/skills` on personal and work machines, preserving existing unmanaged skills. Invoke `$codex-session-control` in a Mac Codex conversation with desktop app tools to launch, inspect, follow up on, or open tasks in saved local and SSH projects. The skill guides existing capabilities; it does not configure remote connections or add tools to cloud conversations. Codex detects skill changes automatically; restart it if the skill does not appear.

Invoke `$ona-session-migration` from a Codex desktop chat on your current Ona host to resume selected work in a fresh owner environment. The skill can hand off the original chats or restore the work into fresh Codex chats.

The Codex sidebar organizer runs each pass in a fresh chat and archives that run after persisting its result. One internal launch-only chat receives the 30-minute heartbeat and local/remote lifecycle signals, then uses native `create_thread`; it never classifies work itself. The discussion stays outside background execution. The canonical policy and launcher protocol live in `~/.codex/chat-organizer/`, alongside the private event/run registry; the classification ledger stays at its configured persistent path.

Every run also reads [the shared requested-work and closure guide](codex/chat-organizer-pr-associations.md): track PRs that belong to the requested outcome, and retain contextual citations or upstream dependencies with separate provenance. A completed scoping answer does not inherit unrequested implementation work from a referenced PR. Delivered proposals can still await review; Done requires contextual evidence that the work item is closed.

[Run scope](codex/chat-organizer-run-scopes.md) keeps lifecycle passes focused on affected eligible chats and their tracked work. Scheduled or explicit full refreshes also reconcile quiet chats and PRs, with affected chats first. `begin` returns the authoritative scope; overlapping full requests survive pending launches, active runs and failures. Event passes do not advance full-scan checkpoints.

After creating the native launcher and policy, install its local hooks explicitly on the Mac:

```sh
python3 codex/chat-organizer.py install --dispatcher <launcher-uuid> --discussion <discussion-uuid> --ledger <ledger.json> --policy <policy.md> --exclude <internal-chat-uuid>
```

Review new or changed local hook definitions with `/hooks`. The four async handlers coalesce session starts, user prompts, turn completion and permission requests into one launcher wakeup. A reserved directory identifies each temporary run before its first lifecycle event. The shared writer permits one classification pass; events and scheduled requests during that pass produce one follow-up. Each run calls `begin`, persists its audit, calls `finish`, then uses native `set_thread_archived` on itself as its final action. Errors are recorded before archive and reported in the internal launcher without an immediate retry. Unknown launch outcomes and live writers are never replaced on a timer.

Inspect runtime state with `python3 codex/chat-organizer.py status`. Keep the heartbeat for missed signals, quiet PRs and remote-host scans. Existing loaded sessions may need their next normal reload to discover hooks; CLI 0.165.0 cannot guarantee waking an unloaded launcher. Run `python3 codex/chat-organizer.py uninstall` to disable only the local event handlers, including already-loaded copies; the schedule, ledger and unrelated hooks are preserved.

Remote hosts enroll automatically through fresh native saved-project discovery in full-scope launches. Enable the reviewed implementation once on the Mac, then pass each actual `list_projects` result to the enrollment helper after launching/binding the worker or recording deferred full intent:

```sh
python3 codex/chat-organizer-enroll.py enable
python3 codex/chat-organizer-enroll.py run < fresh-native-projects.json
```

Enrollment resolves only an unambiguous declared SSH route, verifies the pinned helper source and exact four handler definitions, then uses the native `/hooks` approval operation for those server-reported fingerprints. It preserves unrelated trust/configuration and disabled-host overrides. Unknown or modified code/definitions are deferred for review. A private per-host Mac LaunchAgent streams only host/thread/turn/event metadata over authenticated SSH stdio; prompts, transcripts and credentials never enter the payload. The Mac acknowledges events after durable ingestion, so disconnects retain pending metadata safely.

Ona bootstrap stages the helper before app-managed Codex is available. Enrollment completes after the normal SSH/app connection and a compatible native Codex API (0.169.0 or newer) are ready; it never installs another CLI or repairs PATH/auth. The existing Ona importer checks every 60 seconds. First enrollment waits for the next full organizer discovery pass, at most its normal 30-minute cadence after import/readiness or an earlier explicit full refresh. Subsequent lifecycle signals stream immediately. Saved hosts with ambiguous routes or unavailable prerequisites remain on the scheduled fallback, and already-loaded sessions may need their next normal load. No per-CDE hook toggle is required for the same reviewed implementation.

Inspect `enrollment-status.json` and per-host `remote-*.json` beside the Mac config, or use the remote helper's `status` for its pending count. Run `python3 codex/chat-organizer-enroll.py disable` to stop future automatic enrollment. To disable one enrolled host, run the Mac remote helper's `uninstall-relay --config <Mac-config.json> --host-id <host-id>`, then the remote helper's `uninstall`. The disabled-host override is preserved; pending metadata, local behavior, the 30-minute fallback and other hooks/connections remain intact.

### Work agent authentication

On work machines, run `auth-vanta-agents --status` to check the OMP Glean MCP
and `slack-vanta` read-only credentials. To repair missing auth, run
`auth-vanta-agents` yourself in a private interactive terminal. The helper
opens only the missing OAuth flow, supports `--profile <name>` for named OMP
profiles, and never prints or copies credential payloads. Agents may run only
the status command.

### Buildkite CLI

On work machines (`WORK_MACHINE=1`), `install.sh` configures an existing [`bk` installation](https://buildkite.com/docs/platform/cli/installation) for `VantaInc` when `BUILDKITE_API_TOKEN` is set:

```sh
bk configure --org VantaInc --token "$BUILDKITE_API_TOKEN" --force
```

Keep the token available in the environment for hosts without a credential store. Work-only agent instructions use `bk` for Buildkite pipelines, builds, job logs, and artifacts; personal instructions and setup are unchanged.

### Google Workspace CLI

On work machines, `install.sh` pins and installs [`gws`](https://github.com/googleworkspace/cli). Run `gws-work-auth` once per fresh machine to authorize Docs, Sheets, Slides, and the Drive operations used for comments, permissions, and file metadata. The helper is idempotent, accepts only a valid `@vanta.com` account, and deliberately uses explicit scopes so `gws` does not add `cloud-platform` access.

The OAuth client is shared configuration, not a per-machine Cloud project. Supply `GOOGLE_WORKSPACE_CLI_CLIENT_ID` and `GOOGLE_WORKSPACE_CLI_CLIENT_SECRET` through work secrets; Dotfiles syncs only those two Google Workspace values from Ona to Cursor Cloud. Alternatively, place the existing desktop client at `~/.config/gws/client_secret.json`. Never commit that file, `credentials.enc`, `.encryption_key`, or an exported refresh token. The helper rejects access-token and external-credentials-file overrides. Cursor's hybrid port forwarding normally handles the random localhost OAuth callback in a remote environment; if it does not, forward the printed port in the Ports panel before opening the URL.

### Google Cloud CLI

On work machines, `install.sh` installs `gcloud` without authenticating or setting a default project. Sign in with your Vanta account using `gcloud auth login --no-launch-browser` in a private interactive terminal, never through an agent transcript. To inspect Vertex errors, use `gcloud logging read 'severity>=ERROR AND protoPayload.serviceName="aiplatform.googleapis.com"' --project=prod-500617 --freshness=1h --limit=50`; Cloud Logging access requires the appropriate project IAM grant. Keep Google Cloud credentials out of Dotfiles.

### Vanta data apps

On a work machine, provision [`VantaInc/data-apps`](https://github.com/VantaInc/data-apps) and its no-secret Snowflake profile with:

```sh
setup-vanta-data-apps --user <your-name>@vanta.com
```

The helper clones to `/workspaces/data-apps` by default, follows the repository's `venv` and `requirements.txt` setup, and configures `JYFRXUC-VANTA` as the connector default. Python 3.11 or newer is required for safe TOML parsing. It enables temporary credential caching and enforces the file modes Snowflake requires. Existing unrelated profiles are preserved; conflicting managed values must be resolved explicitly.

Refresh Snowflake SSO yourself in a private terminal with `auth-vanta-data-apps-snowflake`; the helper rejects non-interactive agent execution so authorization URLs cannot enter a transcript. In an Ona CDE, it opens a creator-only callback bridge and prints the exact foreground command to run on the Mac. Keep both terminals open until authentication and the read-only traces-table probe complete. The helper never captures the authorization URL, redirect, code, or token.

Run Streamlit on port `8501`, then use `scripts/expose-port.sh 8501 /_stcore/health` to verify it and return `http://127.0.0.1:8501/_stcore/health`. The automatic SSH forwarder makes the same port available on the Mac. If Streamlit already cached an expired or failed Snowflake connection, restart Streamlit after refreshing SSO.

### Work monorepo clone

Point the script at your local checkout (no repo changes required there): `sync-claude-skills-to-repo.sh ~/path/to/obsidian`. Generated files under that clone’s `.cursor/skills/_cc_sync/` are local-only unless you choose to commit them later as a team decision.

## Verifying changes

From the repo root:

```sh
./scripts/verify-dotfiles.sh
```

This runs:

1. **`sh -n`** on `install.sh`, `install.d/*.sh`, `sync-claude-skills-to-repo.sh`, `sync-cursor-app-to-dotfiles.sh`, `shell/work.sh`, and the verify script itself.
2. **`node --check`** on OpenCode plugins when Node.js is installed.
3. **`python3 -m py_compile`** on MCP sync scripts, the agent-rules generator, and the Herdr prompt helper.
4. **`shellcheck -S error`** on those shell files when `shellcheck` is installed (warnings are ignored so existing style nits do not fail the run).
5. **Integration:** copies [`test-fixtures/minimal-claude-workspace/`](test-fixtures/minimal-claude-workspace/) to a temp directory, runs `sync-claude-skills-to-repo.sh` on it, and checks that `SKILL.md` was rewritten (`## Required context` and the former `@` path). **Requires `python3`** for that transform.
6. **E2E:** [`tests/e2e/run.sh`](tests/e2e/run.sh) covers MCP sync and isolated OpenCode config/harness linking without touching real user config. **Requires `python3`.**

Fast check without integration or e2e:

```sh
./scripts/verify-dotfiles.sh --quick
```

Use this before pushing or when editing shell scripts. Full `install.sh` with a throwaway `HOME` is still useful for release-style validation but is slow and can touch MCP/network; the verify script is the default loop.

### CI

[GitHub Actions](.github/workflows/ci.yml) runs `./scripts/verify-dotfiles.sh` on every push and pull request to `main` / `master`. See [CONTRIBUTING.md](CONTRIBUTING.md) for expectations on changes to this repo.
