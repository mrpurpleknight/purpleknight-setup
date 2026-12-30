#!/bin/bash

# Shared by the installer and the read-only check.
# shellcheck disable=SC2034
agentkit_plugins=(devx statusline activity ultrathink)

# Public files only. AgentKit restores private settings and builds its own plugins.
opencode_files() {
    local repo=$1 config=$2 action=$3 file
    local state=${XDG_STATE_HOME:-$HOME/.local/state}/opencode/latest/tui
    file=plugin.opencode.sidebar.mcp.view.json
    "$action" "$repo/opencode/state/$file" "$state/$file"
    "$action" "$repo/opencode/images.md" "$HOME/.local/share/purpleknight-setup/opencode-images.md"
    for file in cli.json opencode.json themes/catppuccin-macchiato.json \
        plugins/aoe-status/upstream/{LICENSE,index.ts,forms.ts} plugins/aoe-status/tui.js \
        plugins/thinking-color/tui.ts plugins/default-effort/server.ts plugins/default-effort/tui.ts \
        plugins/effort-keys/tui.ts plugins/local-links/tui.js \
        oh-my-opencode-slim.json oh-my-opencode-slim/orchestrator_append.md \
        oh-my-opencode-slim/professor.md oh-my-opencode-slim/designer_append.md \
        oh-my-opencode-slim/gamedev.md; do
        "$action" "$repo/opencode/$file" "$config/opencode/$file"
    done
}
