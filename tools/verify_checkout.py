"""Rehearse a fresh HEAD checkout without changing the user's editor or index.

Run after git lfs pull with Godot 4.7. Uses the main repository's tracked
files, including bundled VFX runtime files in addons/. Packaging that needs
the separate art submodule and real network trials remain separate checks.
"""
import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
ISSUE = re.compile(r"^\s*(?:SCRIPT ERROR|ERROR|WARNING|USER ERROR|USER WARNING):", re.M)
PLUGINS = re.compile(rb"^\[editor_plugins\]\r?\n.*?(?=^\[|\Z)", re.M | re.S)


def run(args, work, *, env=None, limit=300):
    """Treat engine diagnostics as failures even when the console exits zero."""
    process = subprocess.run(args, cwd=work, env=env, stdout=subprocess.PIPE,
                             stderr=subprocess.STDOUT, timeout=limit)
    output = process.stdout.decode("utf-8", errors="replace")
    if process.returncode or ISSUE.search(output):
        lines = output.splitlines()
        problems = [line for line in lines if ISSUE.search(line)][:18]
        raise RuntimeError(" ".join(map(str, args)) + f" (exit {process.returncode})\n" +
                           "\n".join(problems + lines[-14:]))
    return output.strip()


def snapshot(folder):
    # Use a private index, never check out over a working tree or a staged change.
    target = folder / "game"
    target.mkdir()
    env = dict(os.environ, GIT_INDEX_FILE=str(folder / "index"))
    rev = run(["git", "rev-parse", "--verify", "HEAD"], ROOT, env=env)
    print(f"Checking committed HEAD {rev}", flush=True)
    run(["git", "read-tree", rev], ROOT, env=env)
    run(["git", "checkout-index", "--all", "--prefix=" + target.as_posix() + "/"], ROOT, env=env)
    return target


def verify(godot, project, quick):
    python = [sys.executable, "-B", "-X", "utf8"]
    print(run(python + ["tools/check_handoff.py"], project), flush=True)
    print(run(python + ["scripts/tools/sync_communitydragon_assets.py", "--verify"], project), flush=True)
    engine = [str(godot), "--headless", "--path", str(project)]
    # Even a recovery-mode import can initialize editor-only plug-ins. Exclude
    # the list for this one import. Runtime autoloads and gameplay stay intact.
    config = project / "project.godot"
    original = config.read_bytes()
    print("Importing tracked resources in a disposable project", flush=True)
    try:
        config.write_bytes(PLUGINS.sub(b"", original))
        run(engine + ["--recovery-mode", "--import"], project, limit=900)
    finally:
        config.write_bytes(original)
    print(run(engine + ["--script", "res://scripts/tools/build_combat_database.gd"], project),
          flush=True)
    run(engine + ["--quit-after", "35"], project)
    if quick:
        print("CHECKOUT_OK import, database, map (quick mode)")
        return
    cases = [project / "tests/test_scuttle_crab.gd", *sorted((project / "tests").glob("verify_*.gd"))]
    if len(cases) < 2 or not cases[0].is_file():
        raise ValueError("Missing test suite")
    failures = []
    for n, script in enumerate(cases, 1):
        print(f"[{n}/{len(cases)}] {script.stem}", flush=True)
        try:
            run(engine + ["--script", "res://tests/" + script.name], project)
        except (RuntimeError, subprocess.TimeoutExpired) as exc:
            failures.append(script.name)
            print(exc, file=sys.stderr, flush=True)
    if failures:
        raise RuntimeError("Failed checks: " + ", ".join(failures))
    print(f"CHECKOUT_OK import, database, map, {len(cases)} headless scene and gameplay tests")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, required=True, help="Godot 4.7 console executable")
    parser.add_argument("--quick", action="store_true", help="check data, import, database and startup only")
    args = parser.parse_args()
    godot = Path(shutil.which(str(args.godot)) or args.godot).resolve(strict=True)
    with tempfile.TemporaryDirectory(prefix="gemheart-check-") as directory:
        folder = Path(directory).resolve()
        if ROOT in folder.parents or folder == ROOT:
            raise ValueError("Choose a temporary directory outside this checkout")
        verify(godot, snapshot(folder), args.quick)


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, RuntimeError, subprocess.TimeoutExpired) as error:
        raise SystemExit(str(error)) from error
