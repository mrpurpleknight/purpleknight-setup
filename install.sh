#!/bin/bash
set -Eeuo pipefail

# Versions of the tools that Homebrew does not install.
FLUTTER=3.50.4
NODE_FOR_PROJECTS=24.14.0
BROWSE=0.5.2

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
usage() {
    cat <<'HELP'
Uso: ./install.sh [--editor-only] [--plan | --yes | --help]
  --editor-only     Prepara Kitty, Neovim e gli strumenti di sviluppo.
  nessuna opzione   Mostra il piano e chiede conferma.
  --plan            Mostra il piano senza modificare il Mac.
  --yes             Applica il piano senza la conferma iniziale.
HELP
}
fail() { printf 'Errore: %s\n' "$*" >&2; exit 1; }
stage=Preparazione
on_error() {
    printf '\nFase interrotta: %s (codice %s). Risolvi il problema indicato sopra e rilancia lo script.\n' "$stage" "$1" >&2
    exit "$1"
}
trap 'on_error $?' ERR
step() { stage=$1; printf '\n[%s] %s\n' "$2" "$stage"; }
mode=guided
editor_only=false
for arg in "$@"; do
    case "$arg" in
        --help|-h) usage; exit 0 ;;
        --editor-only) editor_only=true ;;
        --plan|--yes) [[ "$mode" == guided ]] || { usage >&2; exit 2; }; mode=$arg ;;
        *) usage >&2; exit 2 ;;
    esac
done
manifests=("$repo/Brewfile.editor")
if "$editor_only"; then
    brewfile="$repo/Brewfile.editor"
    steps=3
    cat <<'PLAN'
Kitty e Neovim per macOS

  1. Homebrew e strumenti di sviluppo
  2. Kitty, font e colori
  3. Neovim, plugin e strumenti alle revisioni salvate
PLAN
else
    brewfile="$repo/Brewfile"
    manifests+=("$brewfile")
    steps=5
    cat <<'PLAN'
Ambiente personale per macOS

  1. Homebrew e pacchetti del Brewfile (desktop, editor, carattere e agenti)
  2. AeroSpace, Ghostty, Kitty, OpenCode e tmux
  3. Neovim e plugin alle revisioni salvate nel repository
  4. Agent of Empires, Codex e Claude nel profilo personale
     Con il repository privato AgentKit: regole, skill, shell, OpenCode e plugin
  5. Comando ct e verifica finale

Al primo avvio dovrai autorizzare AeroSpace e accedere agli agenti.
Le app assegnate agli spazi, come WhatsApp, Godot e Logic Pro, si installano separatamente.
PLAN
fi
cat <<'PLAN'

I file gestiti che differiscono vengono salvati prima della sostituzione.
L'installazione aggiorna Neovim, Node, Python, Go o PHP se la versione è incompatibile.
Per riprodurre i plugin viene sostituita anche la cartella di configurazione di Neovim.

Servono macOS supportato dai pacchetti, una connessione Internet e gli strumenti
da riga di comando di Xcode. Se manca Homebrew viene avviato il suo installatore
ufficiale, che può richiedere privilegi amministrativi.
PLAN
awk -F '"' '/^# / { group=substr($0,3); next }
    /^(brew|cask|uv|npm) "/ { if (group) { printf "\n  %s\n    ", group; group=""; sep="" }
                     printf "%s%s", sep, $2; sep=", " }
    END { print "\n" }' "${manifests[@]}"
[[ "$mode" != --plan ]] || exit 0
[[ "$(uname -s)" == Darwin ]] || fail "Questo setup richiede macOS."
if [[ "$mode" == guided ]]; then
    [[ -t 0 ]] || fail "Per eseguire senza terminale usa --yes. Per leggere il piano usa --plan."
    read -r -p "Procedere con l'installazione? [S/n] " answer
    case "$answer" in ""|s|S|si|sì|y|Y) ;; *) echo "Installazione annullata."; exit 0 ;; esac
fi

config=${XDG_CONFIG_HOME:-$HOME/.config}
runtime="$HOME/.local/share/purpleknight-setup"
backup_root="$HOME/.local/state/purpleknight-setup/backups"
backup_dir=
physical_home=$(cd "$HOME" && pwd -P)
work=$(mktemp -d "${TMPDIR:-/tmp}/purpleknight-setup.XXXXXX")
trap 'rm -rf "$work"' EXIT
[[ "$config" == /* ]] || fail "XDG_CONFIG_HOME deve essere un percorso assoluto."
if ! "$editor_only"; then
    [[ "${ZDOTDIR:-$HOME}" == /* ]] || fail "ZDOTDIR deve essere un percorso assoluto."
fi

# Stage on the destination filesystem. Save a diverged item before replacing it.
deploy() {
    local src=$1 dest=$2 parent staged relative saved=
    if [[ -d "$src" && -d "$dest" ]] && diff -qr "$src" "$dest" >/dev/null; then return; fi
    if [[ -f "$src" && -f "$dest" ]] && cmp -s "$src" "$dest"; then return; fi
    parent=$(dirname "$dest")
    mkdir -p "$parent"
    staged=$(mktemp -d "$parent/.purpleknight-setup.XXXXXX")
    if ! cp -Rp "$src" "$staged/new"; then rm -rf "$staged"; return 1; fi
    if [[ -e "$dest" || -L "$dest" ]]; then
        if [[ -z "$backup_dir" ]]; then
            mkdir -p "$backup_root"
            backup_dir=$(mktemp -d "$backup_root/$(date +%Y%m%d-%H%M%S).XXXXXX")
            printf 'Backup di questa esecuzione: %s\n' "$backup_dir"
        fi
        case "$dest" in
            "$HOME"/*) relative=${dest#"$HOME"/} ;;
            "$physical_home"/*) relative=${dest#"$physical_home"/} ;;
            *) relative="external/${dest#/}" ;;
        esac
        saved="$backup_dir/$relative"
        mkdir -p "$(dirname "$saved")"
        mv "$dest" "$saved"
    fi
    if ! mv "$staged/new" "$dest"; then
        [[ -z "$saved" ]] || mv "$saved" "$dest"
        return 1
    fi
    rmdir "$staged"
}

# home/ mirrors the home directory. seed/ holds files that programs also change, so it only fills gaps.
restore_personal() {
    local source=$1 path
    [[ -d "$source" ]] || { todo+=("$source manca: aggiorna AgentKit con git pull"); return; }
    while IFS= read -r -d '' path; do
        deploy "$source/home/${path#./}" "$HOME/${path#./}"
    done < <(cd "$source/home" && find . \( -type f -o -type l \) ! -name .DS_Store -print0)
    while IFS= read -r -d '' path; do
        path=${path#./}
        [[ -e "$HOME/$path" || -L "$HOME/$path" ]] || deploy "$source/seed/$path" "$HOME/$path"
    done < <(cd "$source/seed" && find . -type f ! -name .DS_Store -print0)
}

lock="$HOME/.local/state/purpleknight-setup/install.lock"
mkdir -p "$(dirname "$lock")"
/usr/bin/shlock -p "$$" -f "$lock" || fail "Un’altra installazione sta già modificando questa home."
trap 'rm -rf "$work"; rm -f "$lock"' EXIT

step "Installazione delle dipendenze" "1/$steps"
find_brew() {
    local path
    if type -P brew; then return; fi
    for path in /opt/homebrew/bin/brew /usr/local/bin/brew; do
        if [[ -x "$path" ]]; then printf '%s\n' "$path"; return; fi
    done
    return 1
}
if ! brew_cmd=$(find_brew); then
    echo "Installazione di Homebrew tramite il programma ufficiale. macOS può richiedere privilegi amministrativi."
    curl --fail --show-error --silent --location --proto '=https' https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh -o "$work/homebrew.sh"
    if [[ "$mode" == --yes ]]; then NONINTERACTIVE=1 /bin/bash "$work/homebrew.sh"; else /bin/bash "$work/homebrew.sh"; fi
    brew_cmd=$(find_brew) || fail "Homebrew non è disponibile. Verifica i requisiti su https://brew.sh e riprova."
fi
if ! xcrun --find clang >/dev/null 2>&1; then
    fail "Installa gli strumenti di Xcode con xcode-select --install e rilancia lo script."
fi
brew_prefix=$("$brew_cmd" --prefix)
export PATH="$brew_prefix/bin:$brew_prefix/sbin:$HOME/.local/bin:$PATH"
"$brew_cmd" bundle install --no-upgrade --file "$brewfile"
"$brew_cmd" bundle check --no-upgrade --file "$brewfile"
python="$brew_prefix/bin/python3"
ensure_runtime() {
    local formula=$1
    shift
    if "$@" >/dev/null 2>&1; then return; fi
    printf 'Aggiorno %s per soddisfare i requisiti del setup.\n' "$formula"
    "$brew_cmd" upgrade "$formula"
    "$@" || fail "La versione disponibile di $formula è incompatibile con questo setup."
}
ensure_runtime python "$python" -c 'import tomllib'
ensure_runtime neovim "$brew_prefix/bin/nvim" --headless -u NONE -i NONE -n \
    -c "if !has('nvim-0.12') | cquit 1 | endif" -c 'qa!'
ensure_runtime node "$brew_prefix/bin/node" -e '
    const [major, minor] = process.versions.node.split(".").map(Number);
    process.exit(major > 22 || (major === 22 && minor >= 13) ? 0 : 1);
'
go_supports_gopls() {
    local version
    version=$(GOTOOLCHAIN=local "$brew_prefix/bin/go" env GOVERSION) || return 1
    [[ "$version" =~ ^go([0-9]+)\.([0-9]+)(\.|$) ]] || return 1
    (( BASH_REMATCH[1] > 1 || (BASH_REMATCH[1] == 1 && BASH_REMATCH[2] >= 27) ))
}
ensure_runtime go go_supports_gopls
ensure_runtime php "$brew_prefix/bin/php" -r 'exit(PHP_VERSION_ID >= 80200 && PHP_VERSION_ID < 90000 ? 0 : 1);'
# shellcheck source=/dev/null
source "$repo/scripts/kitty-homebrew.sh"
PURPLEKNIGHT_JAVA_HOME=$(homebrew_jdk_home "$brew_prefix")
export PURPLEKNIGHT_JAVA_HOME
java_path=$(type -P java || true)
if [[ "$java_path" == /usr/bin/java ]] && ! /usr/libexec/java_home -F >/dev/null 2>&1; then
    java_path=
fi
if [[ -z "${JAVA_HOME:-}" && -z "$java_path" ]]; then
    export JAVA_HOME="$PURPLEKNIGHT_JAVA_HOME"
fi
if [[ -n "${JAVA_HOME:-}" ]]; then
    [[ -x "$JAVA_HOME/bin/java" ]] || fail "JAVA_HOME non contiene bin/java: $JAVA_HOME"
    export PATH="$JAVA_HOME/bin:$PATH"
fi
commands=(nvim node npm go php composer java fd rg tree-sitter basedpyright-langserver)
if ! "$editor_only"; then commands+=(aoe codex claude opencode); fi
for cmd in "${commands[@]}"; do
    command -v "$cmd" >/dev/null || fail "Homebrew ha terminato, ma manca il comando $cmd."
done

optional() { "$@" || todo+=("Non riuscito, da ripetere: $*"); }
todo=()
if ! "$editor_only"; then
    # AgentKit is a private repository. It holds the plugins and the personal files that must not be public.
    agentkit="${AGENTKIT_DIR:-$HOME/agentkit}"
    if [[ ! -e "$agentkit" ]]; then
        if ! gh auth status --hostname github.com >/dev/null 2>&1 && [[ -t 0 ]]; then
            echo "Accedi a GitHub per scaricare AgentKit, che è privato."
            gh auth login --hostname github.com --git-protocol https --web || true
        fi
        gh repo clone mrpurpleknight/agentkit "$agentkit" || true
        new_checkout=true
    fi
    if [[ -f "$agentkit/tools/opencode.py" ]]; then
        command -v python3.12 >/dev/null || uv python install 3.12
        [[ -e "$HOME/fvm/default" ]] || { optional fvm install "$FLUTTER"; optional fvm global "$FLUTTER"; }
        optional fnm install "$NODE_FOR_PROJECTS"
        # Fixed at the published version that this setup was tested with. It updates itself afterwards.
        [[ -x "$HOME/.local/bin/browse" ]] || optional npm install --global --prefix "$HOME/.local" "@opencode/browse@$BROWSE"
    else
        todo+=("AgentKit manca in $agentkit: esegui gh auth login e rilancia lo script. Senza, mancano regole, skill, shell e plugin")
    fi
fi

config=$("$python" -c 'from pathlib import Path; import sys; print(Path(sys.argv[1]).resolve())' "$config")
case "$repo/" in
    "$config/nvim/"*) fail "Sposta il checkout fuori da $config/nvim prima del ripristino." ;;
esac
if ! "$editor_only"; then
    mkdir -p "$runtime"
    venv_python="$runtime/venv/bin/python"
    if ! "$venv_python" -V >/dev/null 2>&1; then
        # Rebuild a venv whose Homebrew interpreter disappeared after an upgrade.
        mkdir "$work/empty-venv"
        deploy "$work/empty-venv" "$runtime/venv"
        "$python" -m venv "$runtime/venv"
    fi
    "$venv_python" -m pip install --disable-pip-version-check 'rich==14.3.3' 'tomlkit==0.13.3'
    aoe_root=$("$venv_python" "$repo/scripts/apply-agent-themes.py" --preflight)
fi

if "$editor_only"; then
    step "Configurazione di Kitty" "2/$steps"
else
    step "Configurazione desktop" "2/$steps"
    deploy "$repo/aerospace/aerospace.toml" "$HOME/.aerospace.toml"
    deploy "$repo/tmux/tmux.conf" "$HOME/.tmux.conf"
    deploy "$repo/opencode/state/plugin.opencode.sidebar.mcp.view.json" \
        "${XDG_STATE_HOME:-$HOME/.local/state}/opencode/latest/tui/plugin.opencode.sidebar.mcp.view.json"
    for file in ghostty/config ghostty/themes/catppuccin-macchiato.conf opencode/cli.json \
        opencode/themes/catppuccin-macchiato.json opencode/plugins/thinking-color/tui.ts \
        opencode/plugins/default-effort/server.ts opencode/plugins/default-effort/tui.ts \
        opencode/plugins/effort-keys/tui.ts opencode/opencode.json opencode/oh-my-opencode-slim.json \
        opencode/oh-my-opencode-slim/orchestrator_append.md opencode/oh-my-opencode-slim/professor.md \
        opencode/oh-my-opencode-slim/designer_append.md \
        opencode/oh-my-opencode-slim/gamedev.md; do
        deploy "$repo/$file" "$config/$file"
    done
    if [[ -f "$agentkit/tools/opencode.py" ]]; then
        restore_personal "$agentkit/personal"
        if [[ -n "${new_checkout:-}" ]]; then optional gh auth setup-git --hostname github.com; fi
        for plugin in devx statusline activity ultrathink; do
            optional python3.12 -IB "$agentkit/tools/opencode.py" install --plugin "$plugin" --config-dir "$config/opencode"
        done
        browser="$HOME/.local/share/opencode/browser-control"
        [[ ! -f "$browser/package-lock.json" || -d "$browser/node_modules/@playwright/mcp" ]] ||
            optional npm ci --prefix "$browser"
    fi
fi
for file in kitty/kitty.conf kitty/themes/catppuccin-macchiato.conf; do
    deploy "$repo/$file" "$config/$file"
done
kitty_homebrew_config "$brew_prefix" > "$work/homebrew.conf"
deploy "$work/homebrew.conf" "$config/kitty/homebrew.conf"

step "Ripristino di Neovim e verifica dei plugin" "3/$steps"
deploy "$repo/nvim" "$config/nvim"
"$python" "$repo/scripts/restore-editor.py"
if "$editor_only"; then
    printf '\nKitty e Neovim sono pronti. Apri una nuova finestra di Kitty. Al primo avvio macOS può chiederti di confermare con «Apri».\n'
    exit 0
fi

step "Configurazione del profilo personale" 4/5
# Profile changes belong to this Mac, including when the caller uses a remote AoE daemon.
unset AOE_DAEMON_URL AOE_DAEMON_TOKEN AOE_DAEMON_PASSPHRASE
profile="$aoe_root/profiles/purpleknight"
if [[ ! -d "$profile" ]]; then
    aoe profile create purpleknight
    deploy "$repo/agent-of-empires/profiles/purpleknight/config.toml" "$profile/config.toml"
elif [[ ! -f "$profile/config.toml" ]]; then
    deploy "$repo/agent-of-empires/profiles/purpleknight/config.toml" "$profile/config.toml"
fi
"$venv_python" "$repo/scripts/apply-agent-themes.py"
aoe profile default purpleknight
if [[ -f "$agentkit/tools/setup.py" ]]; then
    optional python3.12 "$agentkit/tools/setup.py" --clients claude,codex --with statusline
fi

step "Configurazione del terminale e verifica finale" 5/5
deploy "$repo/cheatsheet.py" "$runtime/cheatsheet.py"
{
    # The command substitution is evaluated by zsh in the generated file.
    # shellcheck disable=SC2016
    printf '# Generated by purpleknight-setup\nif ! command -v brew >/dev/null; then eval "$(%q shellenv)"; fi\n' "$brew_cmd"
    cat "$repo/shell/shell.zsh"
} > "$work/shell.zsh"
deploy "$work/shell.zsh" "$runtime/shell.zsh"
zshrc="${ZDOTDIR:-$HOME}/.zshrc"
if [[ -L "$zshrc" ]]; then
    zshrc=$("$python" -c 'from pathlib import Path; import sys; print(Path(sys.argv[1]).resolve())' "$zshrc")
fi
source_line="source \"\$HOME/.local/share/purpleknight-setup/shell.zsh\""
if [[ ! -f "$zshrc" ]] || ! grep -Fxq "$source_line" "$zshrc"; then
    if [[ -f "$zshrc" ]]; then cp -p "$zshrc" "$work/zshrc"; else (umask 077; touch "$work/zshrc"); fi
    printf '\n# purpleknight-setup shell\n%s\n' "$source_line" >> "$work/zshrc"
    deploy "$work/zshrc" "$zshrc"
fi
"$venv_python" "$runtime/cheatsheet.py" >/dev/null
"$python" -c 'import sys,tomllib; tomllib.load(open(sys.argv[1],"rb"))' "$HOME/.aerospace.toml"
printf '\nInstallazione completata.\n'
printf '  • Apri un nuovo terminale e digita ct per le scorciatoie.\n'
printf '  • Avvia AeroSpace e concedi Accessibilità. Se è già aperto, esegui aerospace reload-config.\n'
printf '  • In Mission Control disattiva gli spazi separati per monitor e accedi di nuovo a macOS.\n'
printf '  • Apri Kitty per usare Neovim e completa i login personali per gli agenti e Copilot.\n'
printf '  • Per progetti Flutter con .fvmrc, esegui fvm install nella cartella del progetto.\n'
printf '  • Accedi a Claude, ChatGPT e OpenCode Go con /connect in OpenCode, e ai server Google e Higgsfield dal menu MCP.\n'
printf '  • Per il browser: installa Google Chrome ed esegui browse install --agent none.\n'
if [[ -f "$HOME/.zshenv" ]]; then
    while read -r _ name account service; do
        security find-generic-password -a "$account" -s "$service" >/dev/null 2>&1 ||
            todo+=("Manca la chiave $name: security add-generic-password -U -a $account -s $service -w")
    done < <(grep '^keychain_export ' "$HOME/.zshenv")
fi
if (( ${#todo[@]} )); then printf '\nDa completare:\n'; printf '  • %s\n' "${todo[@]}"; fi
