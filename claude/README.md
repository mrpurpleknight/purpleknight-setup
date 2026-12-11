# Catppuccin Macchiato for Claude Code

`themes/catppuccin-macchiato.json` adapts the official Macchiato palette to
Claude Code's custom theme tokens. It is our integration, not an official
Catppuccin Claude port. Verified against the 72 theme tokens in Claude Code
2.1.266, including shimmer colors, subagents, fullscreen surfaces and diffs.

- Text: Text; secondary text (`inactive`): Subtext 0; de-emphasized text
  (`subtle`): Overlay 2; inverse text on accents: Base. The inactive shimmer
  uses Subtext 1. Claude uses this hierarchy independently of AoE: applying
  AoE's brighter selected-row metadata color throughout Claude makes hints
  and incidental text compete with the main content.
- Focus/assistant: Mauve; navigation: Blue; warnings/errors/success:
  Yellow/Red/Green. Plan mode remains Teal and shell mode Pink so modes differ.
- Message and sidebar surfaces: Mantle; message hover: Surface 1.
- Mouse text selection: `#3a3e53`, matching Ghostty/Kitty (Overlay 2 at 20%
  over Base, rounded per sRGB channel). This differs from an active list row.
- Diff line backgrounds copy OpenCode 1.18.30's built-in Macchiato values:
  added `#29342b`, removed `#3a2a31`. Rejected lines use the same backgrounds
  with Claude's renderer dimming. Word highlights use Green/Red at 20% over
  Base (`#3e4b4c` / `#4c3a4c`); Claude's word-background tokens have no direct
  equivalent to OpenCode's foreground highlight tokens.
- The `background` token is an accent in the built-in theme (cyan); it maps
  to Teal. It is not the terminal background. Ghostty/Kitty supply Base.

After installation, run the helper from the repository root.

```sh
"$HOME/.local/share/purpleknight-setup/venv/bin/python" scripts/apply-agent-themes.py
```

The installer configures the personal `claude` command to use
`~/.claude-me` and the personal `codex` command to use `~/.codex-me`.
The helper creates both directories on first use and selects Macchiato in each.
Sign in to each agent on the new machine. Agent of Empires uses the same
directories through its `purpleknight` profile. The helper backs up existing
files before changing them and preserves other agent preferences.

Restart the AoE dashboard to load its TOML. Existing Claude sessions should
select **Catppuccin Macchiato** via `/theme`, or restart/resume; because this
is the first themes directory, a restart may be needed for its watcher.
No running sessions are stopped by deployment.

## Syntax limitation verified in Claude Code 2.1.266

Use `base: "dark-ansi"`. With `dark`, Claude's embedded renderer picks
**Monokai Extended** for syntax, independently of the 72 UI overrides.
That was the cause of the initial mismatch: checking those overrides alone
was insufficient. ANSI syntax draws from the terminal's Macchiato palette.

This is palette alignment, not an identical OpenCode syntax theme. Claude
hardcodes ANSI scopes: keywords use slot 13 (Pink), functions slot 11
(Yellow), numbers slot 12 (Blue), comments slot 8 (Surface 2). OpenCode's
Macchiato maps those to Mauve, Blue, Peach and Overlay 2 respectively.
Some token classes share ANSI slots, so remapping the terminal palette
cannot reproduce all OpenCode assignments and would also affect other apps.
The ANSI diff renderer can quantize RGB background overrides to xterm-256;
matching configured hex values does not guarantee identical rendered pixels.
Full parity needs upstream support for custom syntax scopes. Do not patch
vendor binaries or change the shared Ghostty/Kitty palette to hide this limit.

References:
- https://catppuccin.com/palette/
- https://github.com/catppuccin/catppuccin/blob/main/docs/style-guide.md
- https://code.claude.com/docs/en/terminal-config#create-a-custom-theme
- https://learn.chatgpt.com/docs/config-file/config-reference
