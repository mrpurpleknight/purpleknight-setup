#!/bin/bash
set -euo pipefail

# Plugins are machine-wide, even when the CLI selects a profile.
unset AOE_DAEMON_URL AOE_DAEMON_TOKEN AOE_DAEMON_PASSPHRASE
id=agent-of-empires.opencode
version=0.1.1
source="gh:agent-of-empires/plugin-opencode@v$version"
marker="$HOME/.local/share/purpleknight-setup/aoe-opencode"

plugin() { aoe plugin "$1" -p purpleknight "${@:2}"; }
installed() {
    local list
    list=$(plugin list) || return 1
    awk -v id="$id" '$1 == id {print $2, $3, $4}' <<< "$list"
}
check() {
    local info
    if [[ "$1" == "$version featured enabled" ]]; then
        info=$(plugin info "$id") || return 1
        if grep -Eq '^[[:space:]]*caps: +session\.integration \(granted\)$' <<< "$info"; then return 0; fi
    fi
    echo "Controlla $id con aoe plugin info $id: serve la versione $version verificata e attiva." >&2
    return 1
}

case ${1:-} in
    install)
        current=$(installed)
        [[ ! -L "$marker" ]] || exit 1
        if [[ -n "$current" ]]; then check "$current"; exit; fi
        # AoE checks this reserved ID and exact release against its embedded featured index.
        plugin install --yes "$source"
        current=$(installed)
        check "$current"
        mkdir -p "$(dirname "$marker")"
        printf '%s\n' "$source" > "$marker"
        ;;
    check)
        current=$(installed)
        check "$current"
        ;;
    uninstall)
        [[ -f "$marker" && ! -L "$marker" && $(<"$marker") == "$source" ]] || exit 0
        current=$(installed)
        if [[ "$current" == "$version featured enabled" ]]; then
            info=$(plugin info "$id")
            awk -v expected="$source" '$1 == "source:" && $2 == expected {found=1} END {exit !found}' <<< "$info" || exit 1
            plugin uninstall "$id"
        elif [[ -n "$current" ]]; then
            echo "Conservo $id: configurazione diversa da quella installata."
        fi
        rm -- "$marker"
        ;;
    *) echo "Uso: $0 install|check|uninstall" >&2; exit 2 ;;
esac
