# purpleknight-setup

A reproducible macOS desktop environment built around tiling window management, a modern terminal, a dedicated Neovim/LazyVim IDE workspace, IntelliJ IDEA, and the command-line dev tooling that runs inside them.

## Overview

| Component | Purpose | Version on this Mac |
|-----------|---------|---------|
| [AeroSpace](https://github.com/nikitabobko/AeroSpace) | Tiling window manager | 0.21.3-Beta |
| [JankyBorders](https://github.com/FelixKratz/JankyBorders) | Focused window border highlight (Macchiato Mauve `#c6a0f6`) | 1.9.0 |
| [Ghostty](https://ghostty.org) | Primary terminal (workspace **T**) | 1.4.0 |
| [Kitty](https://sw.kovidgoyal.net/kitty/) | Dedicated LazyVim host (workspace **V**) | 0.51.1 |
| [Neovim](https://neovim.io) / [LazyVim](https://www.lazyvim.org) | Catppuccin-themed editor running inside Kitty | Neovim 0.13.0 / LazyVim 16.0.3 |
| [Codex](https://developers.openai.com/codex/) | Coding agent with Macchiato syntax | 0.177.1 |
| [Claude Code](https://code.claude.com/) | Alternative agent with a shared custom Macchiato theme | 2.1.345 |
| [OpenCode](https://opencode.ai) | Default agent in Agent of Empires with the Macchiato theme and built-in goals | 2.7.0 |
| [IntelliJ IDEA](https://www.jetbrains.com/idea/) | Optional editor installed through JetBrains Toolbox | — |
| [Logic Pro](https://www.apple.com/logic-pro/) | DAW (workspace **X**) — launched on demand, not at startup | — |
| [Agent of Empires](https://github.com/agent-of-empires/agent-of-empires) | tmux-backed session manager for AI coding agents (`aoe`) — profile config only | 1.26.0 |
| `cheatsheet.py` | Keyboard shortcuts displayed by the `ct` command | — |

## Install on a Mac

Start on a Mac supported by the Homebrew packages in the [Brewfile](Brewfile). Apple command-line developer tools and an internet connection are required. The installer checks for Homebrew and guides you through installing it when needed.

```bash
git clone https://github.com/mrpurpleknight/purpleknight-setup.git
cd purpleknight-setup
./install.sh
```

The installer also downloads the private [AgentKit](https://github.com/mrpurpleknight/agentkit) repository to `~/agentkit`, or uses the one in `AGENTKIT_DIR`. It asks you to sign in to GitHub first. AgentKit holds the plugins and the files that must not be public: global rules, skills, `.zshrc`, `.zshenv` and the OpenCode connections. Without it the installer sets up everything else and says what is missing.

You can clone the repository in a directory of your choice. Run `./install.sh --plan` to preview the changes. Run `./install.sh --yes` to accept the plan without an interactive prompt. Use `./install.sh --help` for the available options.

For an existing Mac where you only want the editor, run `./install.sh --editor-only --plan` to see the dependencies, then `./install.sh --editor-only`. This mode installs Kitty, its font, Neovim and the language tools. The desktop and agent setup have a separate installation path.

### OpenCode files and backup check

Run `./scripts/check-opencode.sh` before moving to another Mac. It compares OpenCode settings, shared skills (except `synced` and `.trash`) and browser-control files (except `README.md`, `artifacts` and installed dependencies) with both local checkouts. It checks the four AgentKit plugins and reports missing, changed or unmanaged paths without printing file contents or changing anything. Exit code 1 means something differs or could not be checked. Use `AGENTKIT_DIR` for a non-default checkout.

The [shared file list](scripts/opencode.sh) controls installation, removal and the check. Keep personal client plugins here and private settings in AgentKit. Never copy the whole live directory: sign-ins, service credentials, caches and temporary files do not belong in Git. The check compares working copies, not published revisions. Save and publish the intended changes before restoring elsewhere.

OpenCode downloads the pinned Slim package on first start. After it finishes, `opencode plugin list` should show Slim, four AgentKit plugins and five client plugins. The [local links plugin](opencode/plugins/local-links/tui.js) accepts links in your home folder and on `/Volumes/P7`. After confirmation it opens supported media and documents in QuickTime Player or Preview, and reveals other files and `.app` bundles in Finder without launching them. It uses an internal mouse handler tested on OpenCode 2.7.0; check a `file://` link again after upgrading.

### OpenCode effort

- Every model that offers a `high` level [starts there](opencode/plugins/default-effort/server.ts), including models added later.
- Every new session [starts at `high` too](opencode/plugins/default-effort/tui.ts), whatever level you used last. Open and resumed sessions keep their own level.
- `⇧ ↑` and `⇧ ↓` [raise or lower the level](opencode/plugins/effort-keys/tui.ts). The choice lasts for that session.
- Writing `ultrathink` in a message runs that request at `max`, or at the highest level up to it that the model offers. This keyword, Usage and Activity come from AgentKit. Without it the sidebar shows no context usage, which stays in the footer.

### OpenCode agent team

[oh-my-opencode-slim](https://github.com/alvinunreal/oh-my-opencode-slim) 3.0.10 adds an Orchestrator, which leads, decides and writes most code, and seven specialists:

| Agent | Job |
|---|---|
| `explore` | Handles parallel searches, documentation and multi-step code tracing |
| `explore-fast` | Finds a specific fact when the next step cannot proceed without it |
| Fixer | Writes large, clear changes |
| Designer | Designs and writes how pages and components look, then checks them in the browser |
| [Gamedev](opencode/oh-my-opencode-slim/gamedev.md) | Owns how a game looks, moves, sounds and feels. Compares its work in the running game with what you approved before |
| Oracle | Reviews finished changes that carry risk |
| [Professor](opencode/oh-my-opencode-slim/professor.md) | Assesses structure and plans refactors, when you name it or before a large refactor |

- [`oh-my-opencode-slim.json`](opencode/oh-my-opencode-slim.json) defines two teams. Prime (`prime`) is the default for new chats: Astra leads, designs and assesses structure; Sol implements large changes and reviews code. Fusion (`fusion`) adds Claude for visual work, reviews and structural analysis. Both use DeepSeek V4.1 Flash and Flash Fast for searches.
- Use `/preset fusion` or `/preset prime` to switch the specialists in the current chat. Existing chats keep their saved team until you reapply a preset. `/preset` also lets you change the global default in the terminal. The current chat's own model is separate: change it with `/models`.
- [`orchestrator_append.md`](opencode/oh-my-opencode-slim/orchestrator_append.md) decides what is handed over.
- Delegate searches to `explore` and `explore-fast`. Slim registers these names through `displayName` and keeps `explorer` and `explorer-fast` hidden for saved teams. Keep the read-only rules on both names: OpenCode has its own built-in `explore` agent.
- Orchestrator can load every skill. Fixer loads the DevX test skills and the Dart ones, Designer the browser and Dart ones, Gamedev `devx:game-look`, Professor loads `devx:code-measure`, Oracle keeps `simplify` from the plugin. `opencode.json` sets these permissions.
- Use Orchestrator for everyday work. Press `⇧ Tab` to switch to Plan when you want to explore options without editing project files, then switch back to Orchestrator to make changes.
- Orchestrator delegates game visuals, sound and mechanics to Gamedev. Gamedev keeps one taste sheet per game, with captures of what you approved, and adds to it after each remark. The sheets and the `devx:game-look` skill come from AgentKit.
- Asking for a full analysis of the structure makes Professor measure and read the code, then Oracle tries to disprove its findings.
- The Activity sidebar from AgentKit shows the team, so the plugin's own sidebar is off. Build is hidden, and Plan uses Astra at `xhigh` in both teams.
- [`opencode.json`](opencode/opencode.json) loads the plugin and turns off the AgentKit skills and agents that do the same jobs. `opencode.jsonc`, with the connections and their permissions, comes from AgentKit and is loaded with it.
- Connect OpenAI and OpenCode Go with `/connect`. Claude is optional and only needed for Fusion.
- For GPT Image through your ChatGPT subscription, choose **OpenAI → Codex browser (legacy)** or **Codex device code (legacy)** in `/connect`. Orchestrator, Designer, Gamedev and Build [use `gpt_imagegen` by default](opencode/images.md). The plugin reads and writes images without the usual file prompts. OpenCode's separate `generate_image` tool is blocked even in automatic mode to avoid unexpected charges.

### First use

1. Open AeroSpace and grant Accessibility access in **System Settings → Privacy & Security → Accessibility**. If you use multiple displays, turn off **Displays have separate Spaces** in **Desktop & Dock → Mission Control** and log out and back in.
2. Open a new terminal for the personal agent environment. Sign into Codex, Claude Code and any editor integrations you use on this machine.
3. In OpenCode, connect ChatGPT and OpenCode Go with `/connect`. Add Claude only for Fusion. Then sign in to the Google and Higgsfield servers.
4. Add the keys that the installer lists at the end. They live in the macOS Keychain, never in a file. To read one on the old Mac, run `security find-generic-password -a <account> -s <service> -w`.
5. Install Google Chrome and run `browse install --agent none` to connect it.
6. Press `⌥ V` to open Kitty with Neovim. On first launch, macOS may ask you to confirm with **Open**. Run `ct` in a shell for the shortcut reference.
7. Open your projects from their new locations. For Agent of Empires, register each project with its real path and default branch, for example `aoe -p purpleknight project add ~/projects/my-app --name my-app --base-branch main`.
8. In a Flutter project with a `.fvmrc` file, run `fvm install` once from the project directory. This installs the Flutter and Dart version selected by that project for use by the editor.

The workspace table lists window routing rules. Install the applications you use in those workspaces. For Logic Pro, use the App Store account that owns it. If you use IntelliJ IDEA, install it through JetBrains Toolbox and select the Catppuccin Macchiato theme in the editor.

### Reproducing the editor

[Kitty](kitty/kitty.conf) starts Neovim directly. The installer writes the Homebrew path for the current machine into Kitty's configuration so it can find Neovim and its tools when launched from the Dock.

- [lazy-lock.json](nvim/lazy-lock.json) records the Git revision of each Neovim plugin.
- [editor-tools.json](nvim/editor-tools.json) lists the versions of Mason's language tools and the syntax parsers to install. The pinned Tree-sitter plugin supplies the parser revisions.
- [Brewfile.editor](Brewfile.editor) lists the editor and its system tools. The complete [Brewfile](Brewfile) includes that list and adds the desktop and agents. Homebrew resolves versions available for the machine. The overview lists versions observed on the original Mac.
- To use a different main directory for Neovim's project picker, set `NVIM_PROJECTS_DIR` in the environment where you launch Kitty. The default project roots are in [projects.lua](nvim/lua/plugins/projects.lua).

To change the setup, edit the corresponding manifest in this checkout. For an editor plugin, update its specification under `nvim/lua/plugins/` and save the tested plugin revision in `nvim/lazy-lock.json`. Record language-tool versions in `nvim/editor-tools.json` and system dependencies in `Brewfile.editor`. On another configured Mac, run `git pull --ff-only` from its checkout, then `./install.sh --editor-only` to apply the published editor update.

Installing replaces the Neovim configuration directory with the repository copy. The installer keeps diverging desktop files and the previous editor configuration under `~/.local/state/purpleknight-setup/backups/` and prints the backup path. The shortcut helper and its Python environment live in `~/.local/share/purpleknight-setup/`. Moving the checkout afterwards does not break `ct`.

### Language support

The editor keeps its existing Python, TypeScript, JavaScript, Dart and Flutter, shell, Lua, SQL, Docker, YAML, JSON, TOML and Markdown configuration. Additional integrations cover these workflows.

| Language | What the editor uses |
|---|---|
| GDScript and Godot shaders | Syntax parsers for scripts and shaders. For GDScript navigation and completion, open the same project in Godot so its language server is running. |
| Go | Go language server, formatting and Delve debugging. |
| Kotlin | Kotlin language server, ktlint formatting and debugging. For a Java 8 project, start the target in debug mode on localhost port 5005 with its Maven or Gradle wrapper, then choose **Attach to project JVM** in Neovim. The formatter uses the JDK supplied by the installer. |
| PHP | Phpactor for navigation and completion, Composer for project dependencies, PHPCBF for formatting and PHP_CodeSniffer for checking code style. |
| CSS and SCSS | CSS language server and syntax parsers alongside the existing Tailwind integration. |
| Make | Makefile syntax parser. |

Switching projects in the editor checks for unsaved buffers before closing the current project. Save or discard the changes and select the new project again.

## Workspace Layout

| WS | Purpose | Auto-routed apps |
|----|---------|------------------|
| 1 | Browser | Chrome |
| 2 | Chat | Discord |
| 3 | Passwords | Bitwarden |
| 4 | AI assistants | Claude, ChatGPT |
| 5 | Music | Spotify |
| 6 | Messaging | WhatsApp |
| 7 | Game development | Godot |
| 8–9 | General-purpose | — |
| **T** | Terminal (Ghostty) | Ghostty |
| **V** | Editor (Kitty/LazyVim) | Kitty |
| **X** | Logic Pro (DAW) | Logic Pro |

On **T**, **V**, and **X**, windows from other apps float. AeroSpace opens Ghostty and Kitty at startup. Press `⌥ X` to open Logic Pro on demand.

## Keybindings

### AeroSpace (⌥ Option)

| Shortcut | Action |
|----------|--------|
| `⌥ H J K L` | Focus window left / down / up / right |
| `⌥ ⇧ H J K L` | Move window left / down / up / right |
| `⌥ 1–9` | Switch to workspace 1–9 |
| `⌥ ⇧ 1–9` | Move focused window to workspace 1–9 |
| `⌥ T` / `⌥ V` / `⌥ X` | Switch to the Ghostty / Kitty / Logic Pro workspace and open the app if needed |
| `⌥ ⇧ T` / `⌥ ⇧ V` / `⌥ ⇧ X` | Move the focused window to T / V / X |
| `⌥ Tab` / `⌥ ⇧ Tab` | Next / previous workspace (wraps) |
| `⌥ F` | Toggle fullscreen |
| `⌥ ⇧ F` | Toggle floating ⇄ tiling |
| `⌥ /` | Toggle tiles ⇄ accordion |
| `⌥ ,` | Toggle horizontal ⇄ vertical split |
| `⌥ ⇧ R` | Reset workspace (flatten + balance) |
| `⌥ -` / `⌥ =` | Shrink / grow focused window |
| `⌥ Q` | Close window |
| `⌥ M` | Focus other monitor |
| `⌥ ⇧ M` | Move focused window to other monitor |
| `⌥ ⌃ M` | Move entire workspace to other monitor |

### Ghostty (⌘ Cmd)

Run `ct` in any terminal for the full cheatsheet — Ghostty shortcuts, LazyVim navigation, and LazyVim debug/test/tools are all there, laid out as a responsive 4-column TUI.

### Keybinding allocation

- **⌥ (Option)** is reserved for AeroSpace window/workspace management.
- **⌘ (Cmd)** is reserved for Ghostty terminal shortcuts.
- Do not assign conflicting keys across these groups.

## Cheatsheet

```bash
ct
```

A Python `rich` TUI that adapts to the terminal width:

- 4-column grid at ≥ 160 cols
- 2×2 grid at ≥ 80 cols
- Stacked on narrower terminals

Covers AeroSpace, Ghostty, LazyVim Navigate & Code, and LazyVim Debug/Test/Tools. To change a shortcut: update BOTH the relevant config file AND `cheatsheet.py`.

## Agent of Empires

[Agent of Empires](https://github.com/agent-of-empires/agent-of-empires) (`aoe`) is a tmux-backed session manager for AI coding agents — install it with `brew install aoe`.

The installer manages one personal profile, `purpleknight`, and its Catppuccin Macchiato theme. Local project paths, sessions and logins belong to the machine. The profile template lives in [agent-of-empires/profiles/purpleknight](agent-of-empires/profiles/purpleknight/config.toml).

Select a terminal session in the AoE list and press `a` to see a pending OpenCode request. Press `a` again to allow once or `d` to deny. For a question, use the arrows, Space and Enter. `Esc` leaves it pending. Keep permanent grants, long or multiline commands, multiple resources and non-question forms in OpenCode. No decision is automatic. If a running AoE window still uses the old shortcuts, reopen the list, not the agent sessions.

The full setup installs the [0.1.1 declaration](https://github.com/agent-of-empires/plugin-opencode/tree/v0.1.1) verified by AoE 1.30.0 (`session.integration`, machine-wide) without developer mode. The [terminal adapter](opencode/plugins/aoe-status/tui.js) reads the selected chat instead of listening to the shared OpenCode server. It uses the unmodified `index.ts` and `forms.ts` from [0.3.0](https://github.com/agent-of-empires/plugin-opencode/tree/c1491aa9f97d81fd622c2c8aeebba62289ef49f9/opencode-extension) under their [MIT license](opencode/plugins/aoe-status/upstream/LICENSE). Do not also install the server entrypoint. AoE stores status and pending prompts in its private per-session directory, not in this checkout.

Run `bash scripts/aoe-opencode.sh check` to check the AoE side and `bun test tests/aoe_status.test.js` to exercise routing. The installer leaves an existing plugin alone; a disabled or different version requires manual review. Uninstall removes the matching AoE plugin only if this setup installed it. Without a fresh report (for example on the home screen) this AoE version may not show the actual state. Answer in OpenCode if the dialog is unavailable.

Deliberate settings — everything else in the profile is an AoE default:

| Setting | Value | Why |
|---------|-------|-----|
| `worktree.path_template` | `./worktrees/{branch}` | Worktrees go **inside** the repo at `<repo>/worktrees/<branch>` instead of AoE's default `../<repo>-worktrees/<branch>`, matching the existing team convention |
| `worktree.workspace_path_template` | `../aoe-workspaces/{branch}-{session-id}` | Group multi-repository sessions under the primary repository’s parent directory |
| `worktree.enabled` | `true` | The TUI and web new-session forms default to isolated worktrees |
| `worktree.auto_cleanup` | `true` | AoE offers to remove its managed worktrees when their session is deleted |
| `session.tie_workdir_to_name` | `false` | The worktree directory name comes from the branch, not the session title |
| `session.smart_rename` | `false` | AoE never auto-renames sessions — titles stay exactly as set |
| `session.row_tag` | `branch` | The TUI row tag shows the git branch |
| `session.auto_stop_idle_secs` | `0` | Never auto-stop idle agents |
| `session.default_tool` | `opencode` | Default for new sessions. Codex and Claude Code remain selectable. |
| `theme.name` | `catppuccin-macchiato` | Personal theme preference; the installer also selects it globally for the AoE dashboard |
| `theme.color_mode` | `truecolor` | Preserve the official 24-bit Catppuccin colors instead of reducing them to xterm-256 |

For a single repository, add `worktrees/` to that project's Git ignore list if you use the default path template. For a session spanning several repositories, choose the primary project, open **Worktree** with `Ctrl+P` and select **Extra Repos** with `Ctrl+R`. Leaving **Base** empty uses the registered branch for each project. To run an independent agent in each repository, create separate sessions and give them a common group.

### Personal agent settings

New terminal sessions default to `~/.codex` for Codex and `~/.claude` for Claude Code. For a separate profile, set `CODEX_HOME` to `~/.codex-<name>` or `CLAUDE_CONFIG_DIR` to `~/.claude-<name>` for that command only. To reapply their appearance settings separately, use the following command.

```bash
"$HOME/.local/share/purpleknight-setup/venv/bin/python" scripts/apply-agent-themes.py
```

See the [Claude theme details](claude/README.md) for color choices and restart instructions.

AoE uses Surface 1 (`#494d64`) for both selection slots and Subtext 1 (`#b8c0e0`) for hints/dimmed/idle text. Text contrasts with that surface at 5.59:1 and Subtext 1 at 4.61:1. The selected surface contrasts with Base at 1.77:1, so this is a moderate-contrast theme, not a claim of high-contrast accessibility. Keep visible focus cues in addition to the fill. Mapping a particular mouse hover to these slots still requires verification in the running AoE version.

## Architecture

- **AeroSpace** tiles every window by default; `on-window-detected` rules pin specific apps to their workspaces.
- **Ghostty**, **Kitty**, **LazyVim**, **Codex**, **Claude Code**, **OpenCode**, **AoE**, **JankyBorders**, and the `ct` cheatsheet share one Catppuccin Macchiato semantic contract. Base (`#24273a`) is the primary background; Mantle/Crust are secondary surfaces; Text is body copy; Subtext1 is secondary UI text on selectable surfaces; Overlay2 remains suitable for comments; Mauve is interactive focus; Blue is navigation; Pink is unread attention; Green/Yellow/Red are success/warning/error; Rosewater is the cursor.
- **Ghostty and Kitty** use versioned theme files rather than bundled presets. Their background, foreground, cursor, selection and ANSI 0–15 colors are byte-for-byte equivalent. The selection is the style-guide Overlay2 composite over Base (`#3a3e53`), and Kitty's focus border deliberately uses Mauve to match AoE/OpenCode/JankyBorders.
- **LazyVim** explicitly selects `catppuccin-macchiato`; its Catppuccin integration supplies the matching syntax semantics (Mauve keywords, Green strings, Peach numbers, Blue functions, Yellow types, Sky operators, Overlay2 comments) and themed plugin integrations. Floating borders and Markdown headings use Mauve, as in OpenCode. It remains opaque so Kitty and Neovim render the same Base background.
- **Codex** selects its built-in Macchiato syntax theme in the personal profile; **Claude Code** uses the versioned custom Macchiato UI theme in the personal profile. These applications expose different theming scopes; shared palette and readable roles do not imply pixel-identical UI or control over every syntax/external-output color. **AoE** uses the shared palette with Surface 1 selections and the Macchiato Shiki theme. **OpenCode** uses the versioned [theme](opencode/themes/catppuccin-macchiato.json), which replaces the built-in one of the same name: Subtext0 for secondary text, Mauve as the only accent and Text for bold. The small [thinking-color plugin](opencode/plugins/thinking-color/tui.ts) draws reasoning in `#d793d1`, a color outside the official palette, because OpenCode themes have no setting for it. Terminal-default regions inherit Base from Ghostty.
- **JankyBorders** paints a 5px Mauve (`#c6a0f6`) border around the focused window; inactive windows have no border. The cheatsheet uses the same focus, text, muted, navigation and surface roles.
- **Starship**, **fzf**, **LazyGit**, and AoE's tmux layer do not define a competing hard-coded theme in this setup; their terminal colors inherit the shared Ghostty/Kitty ANSI palette. [tmux.conf](tmux/tmux.conf) only tells programs inside tmux the real Text and Base colors, and lets Claude Code use 24-bit color there.
- **Kitty** is configured with `shell nvim` — it boots straight into LazyVim, behaving like a native editor window.

## Uninstall

```bash
./uninstall.sh
```

The script previews desktop removal and asks for confirmation. It checks managed desktop files against the repository before removing them and keeps edited files. A separate prompt covers removing the four desktop packages. Neovim, agent profiles, AgentKit plugins, logins and backups are preserved. Open a new terminal to reload your shell settings.

## Known Limitations

- If `resize smart` disrupts the layout, press `⌥ ⇧ R` to flatten and rebalance the current workspace.
- Apps enforce their own minimum window size; tiles cannot be resized below those constraints.
- The AoE project registry (`projects.json`) is machine-local and never committed — on a new machine, repos must be registered before they appear in native multi-repo pickers.
- Homebrew core can lag behind a new upstream AoE release; verify both `aoe --version` and `brew info aoe` before expecting `brew upgrade aoe` to install it.
- IntelliJ's UI/editor theme is plugin-managed and is not deployed by `install.sh`; install the official Catppuccin Theme plugin and select Macchiato in both settings panes after each fresh IDE installation.
- In AoE 1.14.1, `aoe -p purpleknight settings explain ...` reports only the global/schema layers for several profile keys. A disposable-session probe verified that creation still applies the profile (`opencode`, worktree enabled, and `./worktrees/{branch}`); use an actual new-session preview rather than that command to audit these keys until upgrading.
- In AoE 1.15.0, the TUI Help overlay renders shortcut keys with the `waiting` color instead of `help_key`. Keeping waiting/warning states semantically Yellow therefore also leaves those Help keys Yellow; this is an upstream rendering limitation, not a palette mismatch.

## License

Personal configuration. Not licensed for redistribution.
