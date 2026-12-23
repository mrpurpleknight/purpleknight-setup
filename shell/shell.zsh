if [[ -n ${CODEX_HOME:-} && $CODEX_HOME -ef $HOME/.codex ]]; then
    unset CODEX_HOME
fi
if [[ -n ${CLAUDE_CONFIG_DIR:-} && $CLAUDE_CONFIG_DIR -ef $HOME/.claude ]]; then
    unset CLAUDE_CONFIG_DIR
fi

alias ct='"$HOME/.local/share/purpleknight-setup/venv/bin/python" "$HOME/.local/share/purpleknight-setup/cheatsheet.py"'
