"""Restore the editor from the repository's plugin and tool manifests."""

import json
import os
import platform
import subprocess
import sys
import tempfile
from pathlib import Path
from urllib.parse import unquote


def git(directory, *args):
    return subprocess.check_output(["git", "--no-optional-locks", "-C", directory, *args], text=True).strip()


def headless(commands, *, clean=False):
    args = ["nvim", "--headless", "-i", "NONE", "-n"]
    if clean:
        args += ["-u", "NONE"]
    for command in commands:
        args += ["-c", command]
    subprocess.run([*args, "-c", "qa!"], check=True, stdin=subprocess.DEVNULL)


def prepare_plugins(root, pins, rebuild):
    bootstrap = {"lazy.nvim": "folke", "LazyVim": "LazyVim", "mason.nvim": "mason-org",
                 "nvim-treesitter": "nvim-treesitter"}
    for name, pin in pins.items():
        target = root / name
        commit = pin["commit"]
        if not target.exists():
            if name in bootstrap:
                url = f"https://github.com/{bootstrap[name]}/{name}.git"
                with tempfile.TemporaryDirectory(dir=root) as tmp:
                    checkout = Path(tmp) / name
                    subprocess.run(["git", "clone", "--filter=blob:none", "--no-checkout", url, checkout], check=True)
                    git(checkout, "checkout", "--detach", commit)
                    checkout.rename(target)
            continue
        if git(target, "rev-parse", "HEAD") != commit:
            # Load only compatible versions, including the theme used at startup.
            # Keep the rebuild pending across a failed download or interrupted run.
            rebuild.mkdir(exist_ok=True, parents=True)
            (rebuild / name).touch()
            if subprocess.run(["git", "-C", target, "cat-file", "-e", commit], check=False, stderr=subprocess.DEVNULL).returncode:
                git(target, "fetch", "origin", commit)
            git(target, "checkout", "--detach", commit)


def check_plugin_files(root, pins):
    for name in pins:
        directory = root / name
        if directory.exists():
            changes = git(directory, "status", "--porcelain", "--untracked-files=no")
            if changes:
                raise ValueError(
                    f"File del plugin modificati in {directory}:\n{changes}\n"
                    "Salva le modifiche locali o ripristina i file del plugin prima di riprovare."
                )


def python_environment_works(package, source):
    if not source.startswith("pkg:pypi/"):
        return True
    interpreter = package / "venv/bin/python"
    try:
        version = subprocess.run([interpreter, "--version"], capture_output=True, check=False)
    except OSError:
        return False
    return version.returncode == 0


def restore_mason(mason, packages, registry):
    def missing_packages():
        result = []
        for name, version in packages.items():
            receipt = mason / name / "mason-receipt.json"
            content = json.loads(receipt.read_bytes()) if receipt.is_file() else {}
            source = content.get("source", {}).get("id", "")
            coordinates = source.split("#", 1)[0].split("?", 1)[0]
            installed = unquote(coordinates.rsplit("@", 1)[-1])
            if installed != version:
                result.append(f"{name}@{version}")
                continue
            if not python_environment_works(receipt.parent, source):
                print(f"Interprete Python inutilizzabile per {name}. Ripristino dal pin {version}.", flush=True)
                result.append(f"{name}@{version}")
                continue
            links = content.get("links", {})
            if content.get("name") != name or not links.get("bin"):
                raise ValueError(f"Ricevuta Mason incompleta per {name}: {receipt}")
            for directory, entries in links.items():
                for key in entries:
                    target = mason.parent / directory / key
                    if directory == "bin":
                        valid = target.is_file() and os.access(target, os.X_OK)
                    else:
                        valid = target.exists()
                    if not valid:
                        raise ValueError(
                            f"Verifica il file e i permessi di {target}, oppure reinstalla {name} "
                            f"da Mason prima di riprovare."
                        )
        return result

    # Load Mason alone so LazyVim cannot start an unversioned installation
    # concurrently. A fixed registry also preserves the package recipes.
    needed = missing_packages()
    if needed:
        print("Installazione strumenti di sviluppo: " + ", ".join(needed), flush=True)
        setup = ("lua vim.opt.rtp:prepend(vim.fn.stdpath('data')..'/lazy/mason.nvim'); "
                 f"require('mason').setup({{registries={{'github:mason-org/mason-registry@{registry}'}}}})")
        headless([setup, "MasonUpdate", "MasonInstall --quiet " + " ".join(needed)], clean=True)
        remaining = missing_packages()
        if remaining:
            raise ValueError("Ripristino Mason incompleto. Controlla :MasonLog e riprova per " + ", ".join(remaining))


def restore_parsers(repo, languages):
    print(f"Verifica di {len(languages)} parser di sintassi…", flush=True)
    os.environ["PURPLEKNIGHT_PARSERS"] = json.dumps(languages)
    os.environ["PURPLEKNIGHT_PARSER_SCRIPT"] = str(repo / "scripts/restore-parsers.lua")
    restore = ("lua local ok, err = pcall(dofile, vim.env.PURPLEKNIGHT_PARSER_SCRIPT); "
               "if not ok then print(err); vim.cmd('cquit 1') end")
    headless([restore], clean=True)


def restore_plugins(root, pins, lock_path, original, repo, rebuild):
    print(f"Ripristino delle {len(pins)} revisioni dei plugin Neovim…", flush=True)

    def mismatches():
        return [name for name, pin in pins.items()
                if not (root / name).is_dir() or git(root / name, "rev-parse", "HEAD") != pin["commit"]]

    os.environ["PURPLEKNIGHT_PLUGIN_LOCK"] = str(repo / "nvim/lazy-lock.json")
    os.environ["PURPLEKNIGHT_CHECK_EDITOR"] = str(repo / "scripts/check-editor.lua")
    inspect = ("lua local ok, err = pcall(dofile, vim.env.PURPLEKNIGHT_CHECK_EDITOR); "
               "if not ok then print(err); vim.cmd('cquit 1') end")
    try:
        # Lazy installs missing plugins during startup. A second pass also handles
        # existing checkouts and restores pins rewritten during partial installs.
        pending = [name for name in pins if (rebuild / name).is_file()]
        commands = ["Lazy! build " + " ".join(pending)] if pending else []
        headless([*commands, inspect])
        changed = mismatches()
        if changed:
            lock_path.write_bytes(original)
            headless(["Lazy! restore " + " ".join(changed), inspect])
        remaining = mismatches()
        if remaining:
            raise ValueError("Plugin revisions differ from the lockfile: " + ", ".join(remaining))
        for name in pending:
            (rebuild / name).unlink()
    finally:
        if lock_path.read_bytes() != original:
            lock_path.write_bytes(original)


def restore_markdown_preview(preview):
    # The upstream Markdown preview build launches a terminal job that can be
    # interrupted when headless Neovim exits. Wait for the native asset here.
    version = json.loads((preview / "package.json").read_bytes())["version"]
    binary = preview / "app/bin" / ("markdown-preview-macos-arm64" if platform.machine() == "arm64"
                                    else "markdown-preview-macos")

    def preview_ready():
        if not os.access(binary, os.X_OK):
            return False
        run = subprocess.run([binary, "--version"], capture_output=True, text=True, check=False)
        return run.returncode == 0 and run.stdout.strip() == version

    if not preview_ready():
        subprocess.run(["bash", preview / "app/install.sh", "v" + version], check=True)
        if not preview_ready():
            raise ValueError(f"Could not start Markdown preview {version} at {binary}")


def restore():
    os.environ["NVIM_APPNAME"] = "nvim"
    repo = Path(__file__).resolve().parents[1]
    config = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "nvim"
    data = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share") / "nvim"
    lock_path = config / "lazy-lock.json"
    original = lock_path.read_bytes()
    pins = json.loads((repo / "nvim/lazy-lock.json").read_bytes())
    if json.loads(original) != pins:
        raise ValueError(f"Deploy the repository's plugin lockfile to {lock_path} before restoring.")
    root = data / "lazy"
    root.mkdir(exist_ok=True, parents=True)
    check_plugin_files(root, pins)
    rebuild = data / "purpleknight-setup/pending-build"
    prepare_plugins(root, pins, rebuild)

    tools = json.loads((repo / "nvim/editor-tools.json").read_bytes())
    restore_mason(data / "mason/packages", tools["mason"], tools["mason_registry"])
    restore_parsers(repo, tools["parsers"])
    restore_plugins(root, pins, lock_path, original, repo, rebuild)
    restore_markdown_preview(root / "markdown-preview.nvim")
    check_plugin_files(root, pins)
    print(f"Verificati {len(pins)} plugin, {len(tools['mason'])} strumenti di sviluppo e "
          f"{len(tools['parsers'])} parser di sintassi.")


if __name__ == "__main__":
    try:
        restore()
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        sys.exit(f"Editor restore failed: {error}")
