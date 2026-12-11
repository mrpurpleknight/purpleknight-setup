"""Regression cases for personal profile migration and desktop removal."""

import os
import shutil
import subprocess
import sys
import tempfile
import tomllib
import unittest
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

    def test_invalid_theme_directory_stops_before_creating_codex_settings(self):
        root = self.root / ".claude-me"
        root.mkdir()
        (root / "themes").write_text("personal file")
        result = apply_settings(self.root)
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse((self.root / ".codex-me").exists())
        self.assertEqual((root / "themes").read_text(), "personal file")

    def test_account_links_refused_before_any_file_changes(self):
        for index, relative in enumerate((
            ".codex-me", ".claude-me", ".codex-me/config.toml", ".claude-me/settings.json",
            ".claude-me/themes", f".claude-me/themes/{THEME}.json",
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

    def test_toml_forms_and_unmanaged_settings_survive_reinstall(self):
        for index, config in enumerate((
            'tui.extra = 1\ntui.theme = "old"', '"tui" . "extra" = 1',
            '[  tui  ]\nextra = 1', 'tui = { extra = 1, theme = "old" }',
        )):
            with self.subTest(config=config):
                home = self.root / str(index)
                codex = home / ".codex-me/config.toml"
                codex.parent.mkdir(parents=True)
                codex.write_text(config + ' # keep me\n')
                aoe = home / ".config/agent-of-empires/profiles/purpleknight/config.toml"
                aoe.parent.mkdir(parents=True)
                aoe.write_text('environment = [\n"OTHER=value", # keep variable\n"CODEX_HOME=old",\n]\n'
                               '"session"."custom" = true\ntheme = { color_mode = "old" } # keep theme\n')
                apply_settings(home).check_returncode()
                self.assertEqual(tomllib.loads(codex.read_text()), {"tui": {"extra": 1, "theme": THEME}})
                self.assertIn("# keep me", codex.read_text())
                self.assertIn("# keep variable", aoe.read_text())
                self.assertIn("# keep theme", aoe.read_text())
                self.assertEqual(tomllib.loads(aoe.read_text()), {
                    "session": {"custom": True, "default_tool": "codex"},
                    "theme": {"color_mode": "truecolor", "name": THEME},
                    "environment": ["OTHER=value", f"CODEX_HOME={home}/.codex-me",
                                    f"CLAUDE_CONFIG_DIR={home}/.claude-me"],
                })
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
        subprocess.run(["/bin/bash", str(REPO / "uninstall.sh")], check=True, input="y\nn\n",
                       text=True, capture_output=True, cwd=home,
                       env={"HOME": str(home), "PATH": f"{fakebin}:/bin:/usr/bin"})
        self.assertEqual({p: p.read_bytes() for p in config.rglob("*") if p.is_file()}, before)


if __name__ == "__main__":
    unittest.main()
