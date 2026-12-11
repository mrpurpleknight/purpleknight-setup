"""Configure the personal Codex, Claude Code and Agent of Empires setup."""

import argparse
import json
import os
import shutil
import tempfile
import tomllib
from collections.abc import MutableMapping
from datetime import UTC, datetime
from pathlib import Path

import tomlkit

REPO = Path(__file__).resolve().parents[1]
THEME = "catppuccin-macchiato"


def aoe_root(home):
    # Match the macOS precedence used by Agent of Empires for existing installs.
    configured = Path(os.environ.get("XDG_CONFIG_HOME", "")) if home == Path.home().resolve() else Path()
    xdg = (configured if configured.is_absolute() else home / ".config") / "agent-of-empires"
    legacy = home / ".agent-of-empires"
    if xdg.exists() or (configured.is_absolute() and not legacy.exists()):
        return xdg
    return legacy


def update_settings(text, sections, homes=None):
    doc = tomlkit.parse(text)
    for name, values in sections.items():
        if name not in doc:
            doc[name] = values
        else:
            if not isinstance(doc[name], MutableMapping):
                raise ValueError(f"Expected a table for {name}")
            for key, value in values.items():
                if doc[name].get(key) != value:
                    doc[name][key] = value

    if homes:
        if "environment" not in doc:
            doc["environment"] = []
        env = doc["environment"]
        if not isinstance(env, list) or not all(isinstance(item, str) for item in env):
            raise ValueError("Expected an array of strings for the AoE environment")
        for key, path in homes.items():
            value = f"{key}={path}"
            matches = [i for i, item in enumerate(env) if item.partition("=")[0] == key]
            if not matches:
                env.append(value)
            else:
                first, *duplicates = matches
                if env[first] != value:
                    env[first] = value
                for index in reversed(duplicates):
                    del env[index]
    return doc.as_string()


def check_destination(path, home):
    boundary = home if path.is_relative_to(home) else aoe_root(home).parent
    for component in (path, *path.parents):
        if component == boundary:
            break
        if component.is_symlink():
            raise SystemExit(f"Agent settings point through a symbolic link at {component}. "
                             "Use separate personal directories and regular config files.")
        if component != path and component.exists() and not component.is_dir():
            raise SystemExit(f"Expected a directory at {component}.")


def plan_changes(home):
    changes = []
    homes = {"CODEX_HOME": home / ".codex-me", "CLAUDE_CONFIG_DIR": home / ".claude-me"}

    def plan(path, transform):
        check_destination(path, home)
        before = path.read_bytes() if path.exists() else None
        after = transform(before.decode() if before is not None else "").encode()
        if before != after:
            changes.append((path, before, after))

    plan(homes["CODEX_HOME"] / "config.toml",
         lambda text: update_settings(text, {"tui": {"theme": THEME}}))

    claude_theme = (REPO / "claude/themes" / f"{THEME}.json").read_text()
    json.loads(claude_theme)

    def claude_settings(text):
        settings = json.loads(text) if text else {}
        if settings.get("theme") == f"custom:{THEME}":
            return text
        settings["theme"] = f"custom:{THEME}"
        return json.dumps(settings, indent=2, ensure_ascii=False) + "\n"

    root = homes["CLAUDE_CONFIG_DIR"]
    plan(root / "themes" / f"{THEME}.json", lambda _: claude_theme)
    plan(root / "settings.json", claude_settings)

    aoe = aoe_root(home)
    check_destination(aoe, home)
    if aoe.is_dir():
        source = (REPO / "agent-of-empires/themes" / f"{THEME}.toml").read_text()
        tomllib.loads(source)
        plan(aoe / "themes" / f"{THEME}.toml", lambda _: source)

        theme = {"theme": {"name": THEME, "color_mode": "truecolor"}}
        plan(aoe / "config.toml", lambda text: update_settings(text, theme))
        profile = aoe / "profiles/purpleknight/config.toml"
        check_destination(profile, home)
        if profile.is_file():
            settings = {**theme, "session": {"default_tool": "codex"}}
            plan(profile, lambda text: update_settings(text, settings, homes))
    return changes


def apply(home):
    changes = plan_changes(home)
    stamp = datetime.now(UTC).strftime("%Y%m%d-%H%M%S-%f")
    for path, before, after in changes:
        # Do not overwrite a config changed by a running app since it was read.
        check_destination(path, home)
        current = path.read_bytes() if path.exists() else None
        if current != before:
            raise RuntimeError(f"{path} changed during deployment; rerun to retry")
        path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
        mode = path.stat().st_mode & 0o777 if path.exists() else 0o600
        if before is not None:
            backup = path.with_name(path.name + f".bak-{stamp}")
            shutil.copy2(path, backup)
            print(f"Backup: {backup}")
        fd, temp = tempfile.mkstemp(prefix=f".{path.name}.", dir=path.parent)
        try:
            with os.fdopen(fd, "wb") as stream:
                stream.write(after)
                os.fchmod(stream.fileno(), mode)
            os.replace(temp, path)
        finally:
            if os.path.exists(temp):
                os.unlink(temp)
        print(f"Updated: {path}")
    if not changes:
        print("Agent themes already aligned; no files changed.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--home", type=Path, default=Path.home(), help="Target home directory")
    parser.add_argument("--preflight", action="store_true", help="Validate existing agent settings and print the AoE directory")
    args = parser.parse_args()
    home = args.home.expanduser().resolve()
    if args.preflight:
        check_destination(aoe_root(home) / "profiles/purpleknight/config.toml", home)
        plan_changes(home)
        print(aoe_root(home))
    else:
        apply(home)
