#!/bin/bash
set -euo pipefail
shopt -s nullglob dotglob

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
config=${XDG_CONFIG_HOME:-$HOME/.config}
if [[ -d "$config" ]]; then config=$(cd "$config" && pwd -P); fi
live=$config/opencode
kit=${AGENTKIT_DIR:-$HOME/agentkit}
private=$kit/personal/home/.config/opencode
# shellcheck source=scripts/opencode.sh
source "$repo/scripts/opencode.sh"

status=0
report() {
    local path=${2#"$live"/}
    if [[ "$path" == *[[:cntrl:]]* ]]; then printf -v path '%q' "$path"; fi
    printf '%s: %s\n' "$1" "$path" >&2
    status=1
}

compare() {
    local src=$1 dest=$2 parent=$2
    expected+=("$dest")
    while [[ "$parent" == "$live/"* || "$parent" == "$HOME/"* ]]; do
        if [[ -L "$parent" ]]; then report "Collegamento non verificato" "$parent"; return; fi
        parent=${parent%/*}
    done
    if [[ -L "$src" || -L "$dest" ]]; then
        report "Collegamento non verificato" "$dest"
    elif [[ ! -f "$src" ]]; then
        report "Manca nel repository" "$src"
    elif [[ ! -f "$dest" ]]; then
        report "Manca sul Mac" "$dest"
    elif ! cmp -s "$src" "$dest"; then
        report "Diverso dal repository" "$dest"
    fi
}

# With a destination, compare the private mirror. Otherwise flag unmanaged files.
scan() {
    local dir=$1 dest=${2:-} path name managed
    if [[ -L "$dir" ]]; then report "Collegamento non verificato" "$dir"; return; fi
    if [[ ! -r "$dir" || ! -x "$dir" ]]; then
        report "Cartella non accessibile" "$dir"
        return
    fi
    for path in "$dir"/*; do
        name=${path##*/}
        case "$name" in
            .DS_Store|.git|node_modules|__pycache__|.cache|*.bak*|*.tmp|*.log) continue ;;
            service.json|auth.json|credentials.json|.env|.env.*|*.pem|*.key) continue ;;
            cache|logs|tmp) [[ "$dir" == "$live/plugins" ]] || continue ;;
        esac
        case "$path" in
            "$HOME/.agents/skills/synced"|"$HOME/.agents/skills/.trash") continue ;;
            "$HOME/.local/share/opencode/browser-control/artifacts"|"$HOME/.local/share/opencode/browser-control/README.md") continue ;;
        esac
        for managed in "${expected[@]}"; do
            [[ "$path" != "$managed" ]] || continue 2
        done
        if [[ -d "$path" && ! -L "$path" ]]; then
            scan "$path" "${dest:+$dest/$name}"
        elif [[ -n "$dest" ]]; then
            compare "$path" "$dest/$name"
        else
            report "Non gestito" "$path"
        fi
    done
}

expected=()
if [[ -L "$live" ]]; then report "Collegamento non verificato" "$live"; exit 1; fi
opencode_files "$repo" "$config" compare
for plugin in "${agentkit_plugins[@]}"; do
    expected+=("$live/plugins/agentkit-$plugin")
done
if [[ -d "$private" && ! -L "$private" && -f "$kit/tools/opencode.py" ]]; then
    scan "$private" "$live"
    for folder in .agents/skills .local/share/opencode/browser-control; do
        scan "$kit/personal/home/$folder" "$HOME/$folder"
        scan "$HOME/$folder"
    done
    if ! command -v python3.12 >/dev/null; then report "Manca Python 3.12" "$kit/tools/opencode.py"; fi
    for plugin in "${agentkit_plugins[@]}"; do
        if ! reason=$(python3.12 -IB "$kit/tools/opencode.py" check --plugin "$plugin" \
                --config-dir "$live" 2>&1 >/dev/null); then
            case "$reason" in
                "opencode: different release") report "Versione AgentKit diversa" "$plugin" ;;
                "opencode: missing plugin") report "Plugin AgentKit mancante" "$plugin" ;;
                *) report "Plugin AgentKit non verificato" "$plugin" ;;
            esac
        fi
    done
else
    report "AgentKit mancante o incompleto" "$kit"
fi
scan "$live"
if (( status == 0 )); then echo "OpenCode: configurazione e plugin locali allineati ai due repository."; fi
exit "$status"
