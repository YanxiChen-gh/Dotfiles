# Local Dev Environment (Worktrees & Port Forwarding)

## Git worktrees

After creating a git worktree (any repo), provision it with `~/dotfiles/scripts/provision-worktree.sh <path>` - it hardlink-seeds `node_modules` and copies git-ignored local config (`.claude/settings.local.json`, `.env*`); idempotent, no-op for anything absent. Don't run a cold dependency install in a worktree unless you'll actually build there.

In Zed remote sessions, agent-created worktrees don't appear in the sidebar's "Open Worktrees" list, but they do show in the `git: worktree` picker (`cmd-shift-P`) - so `git worktree add` is fine; open it from there.

## Resolving browser URLs

Assume the user's automatic SSH port forwarder mirrors new remote listeners onto the same loopback port on their machine. Always run `~/dotfiles/scripts/expose-port.sh <local-port> [verify-path]` before giving the user a local-server URL, and return the single `http://127.0.0.1:<port>` URL it prints on stdout. Do not use an editor port-forward, Tailscale, or a public tunnel by default.

The script verifies the service from the host where the agent runs. On a remote host it cannot verify the laptop-side forward, so describe the URL as locally verified only when the browser actually reaches it. If it does not, keep the service running and ask the user to check the automatic forwarder rather than silently changing exposure methods.

Don't use a static share, publish, or export when you need a live server; it drops the interactive connection back to the agent.
