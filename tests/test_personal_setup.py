"""Regression cases for personal profile migration and desktop removal."""

import json
import os
import shutil
import subprocess
import sys
import tempfile
import tomllib
import unittest
from fnmatch import fnmatchcase
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
HELPER = REPO / "scripts/apply-agent-themes.py"
THEME = "catppuccin-macchiato"


def apply_settings(home):
    return subprocess.run(
        [sys.executable, "-B", str(HELPER)], cwd=home, capture_output=True, text=True, check=False,
        env={**os.environ, "HOME": str(home), "XDG_CONFIG_HOME": str(home / ".config")},
    )


class PersonalSetup(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve()

    @unittest.skipUnless(shutil.which("zsh"), "requires zsh")
    def test_shell_drops_aliases_of_default_profiles_and_keeps_separate_profiles(self):
        for name in (".codex", ".claude"):
            (self.root / name).mkdir()
            (self.root / f"{name}-me").symlink_to(name)
            (self.root / f"{name}-other").mkdir()
        for suffix in ("", "-me", "-other"):
            with self.subTest(suffix=suffix):
                profiles = {"CODEX_HOME": str(self.root / f".codex{suffix}"),
                            "CLAUDE_CONFIG_DIR": str(self.root / f".claude{suffix}")}
                result = subprocess.run(
                    ["zsh", "-fc", 'source "$1"; echo "$CODEX_HOME|$CLAUDE_CONFIG_DIR"',
                     "zsh", str(REPO / "shell/shell.zsh")],
                    env={**os.environ, "HOME": str(self.root), **profiles},
                    text=True, capture_output=True, check=True,
                )
                expected = "|".join(profiles.values()) if suffix == "-other" else "|"
                self.assertEqual(result.stdout.strip(), expected)

    def test_invalid_theme_directory_stops_before_creating_codex_settings(self):
        root = self.root / ".claude"
        root.mkdir()
        (root / "themes").write_text("personal file")
        result = apply_settings(self.root)
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse((self.root / ".codex").exists())
        self.assertEqual((root / "themes").read_text(), "personal file")

    def test_account_links_refused_before_any_file_changes(self):
        for index, relative in enumerate((
            ".codex", ".claude", ".codex/config.toml", ".claude/settings.json",
            ".claude/themes", f".claude/themes/{THEME}.json",
        )):
            with self.subTest(relative=relative):
                home = self.root / str(index)
                other = home / "other-account"
                other.mkdir(parents=True)
                for name, contents in (("config.toml", b'[tui]\ntheme = "original"\n'),
                                       ("settings.json", b'{"theme": "original"}\n')):
                    (other / name).write_bytes(contents)
                link = home / relative
                link.parent.mkdir(parents=True, exist_ok=True)
                target = other / link.name if link.suffix in (".json", ".toml") else other
                link.symlink_to(target)

                def snapshot(home):
                    entries = {}
                    for path in home.rglob("*"):
                        value = None
                        if path.is_symlink():
                            value = path.readlink()
                        elif path.is_file():
                            value = path.read_bytes()
                        entries[path.relative_to(home)] = value
                    return entries

                before = snapshot(home)
                result = apply_settings(home)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("symbolic link", result.stderr)
                self.assertEqual(snapshot(home), before)

    def test_first_install_uses_personal_profile_without_changing_the_view(self):
        relative = Path("profiles/purpleknight/config.toml")
        root = self.root / ".agent-of-empires"
        profile = root / relative
        profile.parent.mkdir(parents=True)
        template = REPO / "agent-of-empires" / relative
        shutil.copyfile(template, profile)
        apply_settings(self.root).check_returncode()
        self.assertEqual(profile.read_bytes(), template.read_bytes())
        settings = tomllib.loads(profile.read_text())
        self.assertEqual(settings["session"]["default_tool"], "opencode")
        self.assertEqual(settings["session"]["row_tag"], "branch")
        self.assertTrue(settings["worktree"]["enabled"])
        global_settings = tomllib.loads((root / "config.toml").read_text())
        self.assertEqual(global_settings["session"], {"default_tool": "opencode"})

    def test_toml_forms_and_unmanaged_settings_survive_reinstall(self):
        for index, config in enumerate((
            'tui.extra = 1\ntui.theme = "old"', '"tui" . "extra" = 1',
            '[  tui  ]\nextra = 1', 'tui = { extra = 1, theme = "old" }',
        )):
            with self.subTest(config=config):
                home = self.root / str(index)
                codex = home / ".codex/config.toml"
                codex.parent.mkdir(parents=True)
                codex.write_text(config + ' # keep me\n')
                aoe_root = home / ".config/agent-of-empires"
                aoe = aoe_root / "profiles/purpleknight/config.toml"
                aoe.parent.mkdir(parents=True)
                global_config = aoe_root / "config.toml"
                global_config.write_text('[session]\ndefault_tool = "codex"\nagent_status_hooks = true\n')
                previous_tool = 'session.default_tool = "codex"\n' if index % 2 else ""
                aoe.write_text('environment = [\n"OTHER=value", # keep variable\n'
                               '"CODEX_HOME=old",\n"CLAUDE_CONFIG_DIR=old",\n]\n'
                               f'{previous_tool}'
                               '"session"."custom" = true\ntheme = { color_mode = "old" } # keep theme\n')
                apply_settings(home).check_returncode()
                self.assertEqual(tomllib.loads(codex.read_text()), {"tui": {"extra": 1, "theme": THEME}})
                self.assertIn("# keep me", codex.read_text())
                self.assertIn("# keep variable", aoe.read_text())
                self.assertIn("# keep theme", aoe.read_text())
                self.assertEqual(tomllib.loads(global_config.read_text())["session"],
                                 {"default_tool": "opencode", "agent_status_hooks": True})
                self.assertEqual(tomllib.loads(aoe.read_text()), {
                    "session": {"custom": True, "default_tool": "opencode"},
                    "theme": {"color_mode": "truecolor", "name": THEME},
                    "environment": ["OTHER=value"],
                })
                self.assertTrue((home / ".claude/settings.json").is_file())
                self.assertFalse((home / ".codex-me").exists())
                self.assertFalse((home / ".claude-me").exists())
                again = apply_settings(home)
                again.check_returncode()
                self.assertIn("no files changed", again.stdout)

    @unittest.skipUnless(sys.platform == "darwin", "macOS desktop uninstaller")
    def test_custom_terminal_configs_keep_their_dependencies(self):
        home = self.root
        config = home / ".config"
        fakebin = home / "bin"
        fakebin.mkdir()
        for name, body in (("pkill", "exit 1"), ("brew", 'echo "$HOME"')):
            stub = fakebin / name
            stub.write_text("#!/bin/sh\n" + body + "\n")
            stub.chmod(0o755)
        for terminal, main in (("ghostty", "config"), ("kitty", "kitty.conf")):
            directory = config / terminal
            (directory / "themes").mkdir(parents=True)
            relative_theme = Path("themes") / (THEME + ".conf")
            shutil.copyfile(REPO / terminal / relative_theme, directory / relative_theme)
            (directory / main).write_text((REPO / terminal / main).read_text() + "\n# Custom setting\n")
        include = config / "kitty/homebrew.conf"
        generated = subprocess.check_output(
            ["/bin/bash", "-c", 'source "$1"; kitty_homebrew_config "$2"',
             "generate", str(REPO / "scripts/kitty-homebrew.sh"), str(home)],
        )
        include.write_bytes(generated)
        before = {p: p.read_bytes() for p in config.rglob("*") if p.is_file()}
        opencode = config / "opencode"
        opencode.mkdir()
        local = opencode / "opencode.jsonc"
        local.write_text('{"model": "local/custom"}')
        before[local] = local.read_bytes()
        cli = REPO / "opencode/cli.json"
        self.assertEqual(json.loads(cli.read_text())["theme"], {"name": THEME})
        shutil.copytree(cli.parent, opencode, dirs_exist_ok=True)
        state = home / ".local/state/opencode/latest/tui"
        shutil.move(opencode / "state", state)
        images = home / ".local/share/purpleknight-setup/opencode-images.md"
        images.parent.mkdir(parents=True)
        shutil.move(opencode / "images.md", images)
        # AoE may have been removed before uninstalling the rest of the desktop.
        marker = images.parent / "aoe-opencode"
        marker.write_text("gh:agent-of-empires/plugin-opencode@v0.1.1\n")
        self.assertEqual([json.loads(p.read_text()) for p in state.iterdir()], [{"open": False}])
        tmux = home / ".tmux.conf"
        shutil.copyfile(REPO / "tmux/tmux.conf", tmux)
        subprocess.run(["/bin/bash", str(REPO / "uninstall.sh")], check=True, input="y\nn\n",
                       text=True, capture_output=True, cwd=home,
                       env={"HOME": str(home), "PATH": f"{fakebin}:/bin:/usr/bin"})
        self.assertEqual({p: p.read_bytes() for p in config.rglob("*") if p.is_file()}, before)
        self.assertEqual(list(opencode.iterdir()), [local])
        self.assertFalse(tmux.exists())
        self.assertEqual(list(state.iterdir()), [])
        self.assertFalse(images.exists())
        self.assertTrue(marker.exists())

    def test_opencode_restore_and_read_only_audit(self):
        config = self.root / "custom config"
        state = self.root / "state"
        kit = self.root / "kit"
        env = {**os.environ, "HOME": str(self.root), "XDG_CONFIG_HOME": str(config),
               "XDG_STATE_HOME": str(state), "AGENTKIT_DIR": str(kit)}
        live = config / "opencode"
        links = live / "plugins/local-links/tui.js"
        # Exercise the installer's file selection without provisioning the whole desktop.
        subprocess.run(["/bin/bash", "-ec", '''
            source scripts/opencode.sh
            copy() { mkdir -p "$(dirname "$2")"; cp "$1" "$2"; }
            opencode_files "$PWD" "$XDG_CONFIG_HOME" copy
        '''], cwd=REPO, env=env, check=True)
        self.assertEqual(links.read_bytes(), (REPO / "opencode/plugins/local-links/tui.js").read_bytes())
        for name in ("tui.js", "upstream/index.ts", "upstream/forms.ts", "upstream/LICENSE"):
            part = Path("plugins/aoe-status") / name
            self.assertTrue((live / part).is_file(), part)
            self.assertEqual((live / part).read_bytes(), (REPO / "opencode" / part).read_bytes())
        self.assertEqual((live / "opencode.json").read_bytes(), (REPO / "opencode/opencode.json").read_bytes())
        settings = json.loads((live / "opencode.json").read_text())
        artists = {"orchestrator", "designer", "gamedev", "build"}
        for agent in artists | settings["agents"].keys() | {"new-agent"}:
            rules = settings["permissions"] + settings["agents"].get(agent, {}).get("permissions", [])
            for tool in ("gpt_imagegen", "generate_image"):
                with self.subTest(agent=agent, tool=tool):
                    effect = next((r["effect"] for r in reversed(rules)
                                   if fnmatchcase(tool, r["action"]) and r["resource"] == "*"), None)
                    self.assertEqual(effect, "allow" if tool == "gpt_imagegen" and agent in artists else "deny")
        instructions = "~/.local/share/purpleknight-setup/opencode-images.md"
        self.assertIn(instructions, settings.get("instructions", []))
        self.assertEqual((self.root / instructions.removeprefix("~/")).read_bytes(),
                         (REPO / "opencode/images.md").read_bytes())

        def audit(status):
            run = subprocess.run(["/bin/bash", "scripts/check-opencode.sh"], cwd=REPO,
                                 env=env, text=True, capture_output=True)
            self.assertEqual(run.returncode, status, run.stdout + run.stderr)
            return run.stdout + run.stderr

        self.assertIn("AgentKit", audit(1))
        private = kit / "personal/home/.config/opencode"
        private.mkdir(parents=True)
        (private / "opencode.jsonc").write_text("{}")
        (live / "opencode.jsonc").write_text("{}")
        (kit / "tools").mkdir()
        (kit / "tools/opencode.py").write_text(
            'import sys\nassert sys.argv[1] == "check"\n'
            'assert sys.argv[3] in ("devx", "activity", "statusline", "ultrathink")\n'
            'assert sys.argv[5].endswith("/custom config/opencode")\n')
        (live / "service.json").write_text("private-marker")
        (live / "plugins/local-links/node_modules").mkdir()
        (live / "plugins/local-links/node_modules/ignored.js").touch()
        for root in (self.root, kit / "personal/home"):
            for name in (".agents/skills/example/SKILL.md", ".local/share/opencode/browser-control/package.json"):
                path = root / name
                path.parent.mkdir(parents=True)
                path.write_text("{}")
        (self.root / ".agents/skills/synced").mkdir()
        (self.root / ".agents/skills/synced/ignored").touch()
        alias = self.root / "config-alias"
        alias.symlink_to(config)
        env["XDG_CONFIG_HOME"] = str(alias)
        audit(0)
        (kit / "tools/opencode.py").write_text(
            'import sys\nsys.exit(sys.argv[3] == "statusline")\n')
        self.assertIn("statusline", audit(1))
        links.write_text("private-marker")
        (live / "plugins/aoe-status/upstream/forms.ts").unlink()
        (live / "opencode.jsonc").write_text("private-marker")
        (live / "cli.json").unlink()
        extra = live / "plugins/new plugin/tui.ts"
        extra.parent.mkdir()
        extra.write_text("private-marker")
        (live / "oh-my-opencode-slim/new.md").touch()
        (live / "plugins/cache").mkdir()
        (live / "plugins/cache/tui.ts").touch()
        (self.root / ".agents/skills/example/SKILL.md").write_text("private-marker")
        (self.root / ".local/share/opencode/browser-control/package.json").unlink()
        report = audit(1)
        for path in ("local-links/tui.js", "aoe-status/upstream/forms.ts", "opencode.jsonc", "cli.json", "new plugin", "new.md",
                     "plugins/cache/tui.ts", "example/SKILL.md", "browser-control/package.json"):
            self.assertIn(path, report)
        self.assertNotIn("private-marker", report)
        self.assertNotIn("service.json", report)
        self.assertEqual(links.read_text(), "private-marker")
        self.assertFalse((live / "cli.json").exists())


if __name__ == "__main__":
    unittest.main()
