# purpleknight-setup

macOS desktop environment configuration: AeroSpace tiling window manager, JankyBorders, Ghostty terminal, Kitty (LazyVim host), and CLI dev tooling config.

## Project Structure

```
purpleknight-setup/
├── CLAUDE.md              # This file — project conventions and context
├── README.md              # Setup and usage documentation
├── install.sh             # Automated install script
├── Brewfile               # Desktop and agents, including the editor manifest
├── Brewfile.editor        # Kitty, Neovim and their system dependencies
├── uninstall.sh           # Automated uninstall script
├── cheatsheet.py          # Keyboard cheatsheet (TUI, runs in any terminal via `rich`)
├── aerospace/
│   └── aerospace.toml     # AeroSpace tiling WM config → deployed to ~/.aerospace.toml
├── agent-of-empires/
│   ├── profiles/purpleknight/
│   │   └── config.toml    # Personal AoE workflow → deployed to ~/.agent-of-empires/profiles/purpleknight/
│   └── themes/
│       └── catppuccin-macchiato.toml # Official palette mapped to AoE semantic roles
├── scripts/               # Editor restore and personal agent settings
├── claude/themes/catppuccin-macchiato.json # Personal Claude theme
├── opencode/
│   ├── cli.json           # Theme, session view and AgentKit Usage sidebar → deployed to ~/.config/opencode/
│   ├── themes/catppuccin-macchiato.json # Replaces the built-in theme of the same name
│   ├── state/             # Starts with the MCP sidebar section closed → deployed to ~/.local/state/opencode/latest/tui/
│   └── plugins/
│       ├── thinking-color/tui.ts        # Reasoning text color
│       ├── default-effort/              # Starts every model (server.ts) and new session (tui.ts) at high
│       ├── effort-keys/tui.ts           # Shift+Up and Shift+Down change the level
│       └── local-links/tui.js           # Confirm before opening local file links on macOS
├── tmux/
│   └── tmux.conf          # Exact colors inside tmux → deployed to ~/.tmux.conf
├── ghostty/
│   ├── config             # Ghostty terminal config → deployed to ~/.config/ghostty/config
│   └── themes/catppuccin-macchiato.conf
├── kitty/
│   ├── kitty.conf         # Kitty config (LazyVim host) → deployed to ~/.config/kitty/kitty.conf
│   └── themes/catppuccin-macchiato.conf
└── nvim/                  # Neovim / LazyVim config → deployed to ~/.config/nvim/
```

## Key Decisions

### AeroSpace
- **Config version 2** — latest config format
- **Tiles layout by default** — not accordion
- **Workspace T** is reserved for Ghostty — non-Ghostty windows that open on T are forced to floating layout
- **Workspace V** is reserved for Kitty running LazyVim
- **Numbered workspaces** have app assignments listed in the [workspace layout](README.md#workspace-layout).
- **IntelliJ theming is manual** — install the official `catppuccin/jetbrains` plugin and select `Catppuccin Macchiato` for both the UI and editor; plugin binaries and versioned JetBrains settings directories are not copied by this repo
- **Workspace X** is reserved for Logic Pro (`/Applications/Logic Pro.app`, app-id `com.apple.logic10`) — launched **on demand** via `⌥ X`, deliberately **not** auto-started at login (the DAW is heavy and opened per-session)
- **JankyBorders** uses Macchiato Mauve (`#c6a0f6`) for the active border
- **Normalizations enabled** — flatten containers and opposite orientation for nested containers
- **8px gaps** on all sides
- **Keybindings use `alt` (Option/⌥)** — no conflicts with Ghostty (⌘) or VimR

### Ghostty
- Theme: versioned `catppuccin-macchiato.conf`, with Base background, Text foreground, Rosewater cursor and the shared ANSI palette
- Font: JetBrains Mono, size 14
- Shell integration: zsh (auto-injected)
- Config at `~/.config/ghostty/config`

### Kitty (LazyVim host)
- Dedicated Kitty instance that launches nvim directly (`shell nvim` in config)
- Versioned Catppuccin Macchiato theme; its core terminal colors and ANSI 0–15 palette exactly match Ghostty
- Separate app ID (`net.kovidgoyal.kitty`) for clean AeroSpace workspace routing
- Tab bar hidden, titlebar-only decorations removed — behaves as a pure nvim window
- Config at `~/.config/kitty/kitty.conf`

### LazyVim theme
- `nvim/lua/plugins/colorscheme.lua` explicitly selects opaque `catppuccin-macchiato`; do not rely on Kitty alone because Neovim paints its own editor surfaces and syntax groups
- Keep Catppuccin's official editor semantics and integrations: Mauve keywords/focus, Green strings/success, Peach numbers/diff headers, Blue functions/navigation, Yellow types/warnings, Sky operators/info, Teal hints, Red errors, and Overlay2 comments
- `custom_highlights` in the same file aligns the rest with OpenCode: Mauve floating borders and Markdown headings, Text bold, Yellow italics, Overlay0 line numbers and Surface1 window separators
- `nvim/lazy-lock.json` can still contain `tokyonight.nvim` because LazyVim ships it as an inactive fallback dependency; `vim.g.colors_name` is the authority for the active theme

### Agent of Empires
- **`purpleknight` is the personal profile.** Its session and worktree settings live in `agent-of-empires/profiles/purpleknight/config.toml`. Each machine keeps its own project registry and global preferences.
- **The installer makes `purpleknight` the AoE default profile**, so plain `aoe` uses it; `-p purpleknight` remains useful in scripts for explicitness.
- **`worktree.path_template = "./worktrees/{branch}"`** — worktrees are created *inside* the repo at `<repo>/worktrees/<branch>` rather than in AoE's default sibling directory `../<repo>-worktrees/<branch>`, matching the existing team convention. **Consequence: every repo driven by this profile needs `worktrees/` in its `.gitignore`.**
- **`worktree.workspace_path_template = "../aoe-workspaces/{branch}-{session-id}"`** groups multi-repo workspaces under the primary repository's parent.
- **`worktree.enabled = true`** — worktrees default on in the TUI and web session forms. The CLI still needs an explicit `--worktree <branch>`.
- **`worktree.auto_cleanup = true`** — deleting an AoE-managed session offers to remove its worktree; branches are kept because `delete_branch_on_cleanup = false`.
- **`session.tie_workdir_to_name = false`** — the worktree directory name is derived from the branch, not the session title, so the two can be named independently
- **`session.smart_rename = false`** — AoE does not auto-rename sessions; ticket-based titles stay exactly as set
- **`session.row_tag = "branch"`** — the TUI row tag shows the git branch
- **`session.auto_stop_idle_secs = 0`** — idle agents are never auto-stopped; sessions stay alive until closed by hand
- **`session.default_tool = "opencode"`** — new sessions use OpenCode. The setup script reads this value from the tracked profile and applies it to the global and personal settings.
- **Catppuccin Macchiato** is selected globally for the dashboard and in its personal profile. Codex uses its built-in Macchiato syntax theme. Claude uses `claude/themes/catppuccin-macchiato.json`. OpenCode uses `opencode/themes/catppuccin-macchiato.json`, a copy of the 2.6.7 built-in theme with three changes: `textMuted` is Subtext0, `accent` is Mauve and `markdownStrong` is Text. Built-in theme updates do not reach this copy. Reasoning is `#d793d1`, set in the `thinking-color` plugin because themes have no reasoning color.
- **Native multi-repo workflow** — register repos once, then in the TUI use `n` → Worktree → `Ctrl+P` → Extra Repos → `Ctrl+R`. This creates one session/agent at a shared non-Git workspace root; every selected repo is a sibling Git worktree. To get one agent per repo and retain `<repo>/worktrees/<branch>`, create separate sessions with Extra Repos empty and assign them the same AoE group.

### Cheatsheet
- TUI cheatsheet rendered by Python's `rich` library and available through the `ct` shell command.
- 4 columns: AeroSpace, Ghostty, LazyVim Navigate & Code, LazyVim Debug/Test/Tools
- Adapts layout to terminal width (4-col at 160+, 2×2 at 80+, stacked on narrow)
- The managed shell fragment makes `ct` available from any checkout location.

### macOS Requirements
- "Displays have separate Spaces" must be **disabled** (System Settings → Desktop & Dock → Mission Control)
- AeroSpace requires **Accessibility** permission

## Conventions

### Config Changes
Configs live under version control in this repo and are **copied** into `~/` (not symlinked). After editing a source file, redeploy the specific one or re-run `./install.sh` (idempotent).

- **AeroSpace config**: Edit `aerospace/aerospace.toml`, copy to `~/.aerospace.toml`, run `aerospace reload-config`.
- **Ghostty config/theme**: Edit `ghostty/config` or `ghostty/themes/catppuccin-macchiato.conf`, copy both to their matching paths under `~/.config/ghostty/`. Ghostty hot-reloads on save.
- **Kitty and Neovim** use `./install.sh --editor-only`. It generates Kitty's Homebrew paths for the machine, backs up the previous configuration and restores Neovim. Edit plugin specifications under `nvim/` and save their tested commits in `nvim/lazy-lock.json`. Update `nvim/editor-tools.json` for language tools and parsers, and `Brewfile.editor` for system dependencies.
- Run `scripts/apply-agent-themes.py` with the Python interpreter in the managed virtual environment to update the personal agent preferences. The personal profile uses the default directories `~/.codex` and `~/.claude`. Existing files receive backups before edits.
- **AoE profile**: Edit `agent-of-empires/profiles/purpleknight/config.toml`, copy to `~/.agent-of-empires/profiles/purpleknight/config.toml`. Back the live file up first (`.bak-$(date +%Y%m%d)`) — AoE rewrites it when settings are changed from the TUI, so the machine copy can be ahead of the repo. Restart the TUI to pick up changes. Never commit `projects.json` or the global `~/.agent-of-empires/config.toml`.
- **AoE/OpenCode themes**: Edit the versioned theme files, copy them to `~/.agent-of-empires/themes/` and the matching paths under `~/.config/opencode/`, then restart the TUIs. Keep the AoE color values tied to Catppuccin's official Macchiato palette and its `[syntax]` theme set to `catppuccin-macchiato`.
- **OpenCode agent team**: Edit `opencode/opencode.json`, `opencode/oh-my-opencode-slim.json` or the prompts in `opencode/oh-my-opencode-slim/`, copy them to the matching paths under `~/.config/opencode/`, then run `opencode reload`. The plugin version is pinned; check its changelog before raising it.
- **OpenCode effort**: Models start at `high` through `opencode/plugins/default-effort`, not through per-model entries in `opencode.jsonc`. AgentKit owns the `ultrathink` plugin; `install.sh` only installs it from a local checkout.
- **OpenCode files**: List public client files in `scripts/opencode.sh`. Run `./scripts/check-opencode.sh` to compare both checkouts with the installed configuration.
- **Personal files**: This repository is public. Global rules, skills, `.zshrc`, `.zshenv` and `opencode.jsonc` live in `personal/` of the private AgentKit repository. Edit them there and re-run `./install.sh`. Keys stay in the macOS Keychain.
- **Cheatsheet**: When adding/changing shortcuts, update BOTH the relevant config file AND `cheatsheet.py`.

### Keybinding Allocation
- **⌥ (Option)** — reserved for AeroSpace window/workspace management
- **⌘ (Cmd)** — reserved for Ghostty terminal shortcuts
- Do not assign conflicting keys across these groups

### Known Limitations
- AeroSpace is in beta — `resize smart` can occasionally cause layout glitches. Use `aerospace flatten-workspace-tree` to reset.
- Apps enforce their own minimum window size — tiles cannot be resized below app constraints.
