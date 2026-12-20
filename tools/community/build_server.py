"""Assemble a simulation-only Godot 4.7 project outside the game workspace.

Usage: python tools/community/build_server.py <output_dir> [--godot <executable>]
The target may be a previous output of this command. User saves live in
Godot's user:// directory. No editor assets or client data are copied.
"""
import argparse
from pathlib import Path
import shutil
import subprocess
import zipfile

BASE = Path(__file__).resolve().parents[2]
SIM = Path("scripts/adventure/campaign")
FILES = [
    Path("assets/stages/marches/routes.res"),
    Path("scripts/adventure/marches_terrain.gd"),
    *(SIM / f"{name}.gd" for name in (
        "overland_routes", "overland_world", "incident_book", "campaign_messages",
        "campaign_session", "campaign_store", "community_server",
        "trade_charter", "company_books", "border_affairs", "company_charter", "company_roster",
        "road_atlas", "roadside",
    )),
]
MANIFEST = {
    "project.godot": """; Community simulation, no graphical game autoloads.
config_version=5

[application]
config/name="GemheartCommunity"
config/features=PackedStringArray("4.7", "GL Compatibility")
run/main_scene="res://server.tscn"
run/low_processor_mode=true
run/low_processor_mode_sleep_usec=50000

; The world is serial. Avoid a worker for every hardware thread on large hosts.
[threading]
worker_pool/max_threads=2

[rendering]
renderer/rendering_method="gl_compatibility"
""",
    "server.tscn": """[gd_scene format=3]

[ext_resource type="Script" path="res://scripts/adventure/campaign/community_server.gd" id="host"]

[node name="Community" type="Node"]
script = ExtResource("host")
""",
    "export_presets.cfg": """[preset.0]

name="Windows"
platform="Windows Desktop"
runnable=true
dedicated_server=false
export_filter="all_resources"
include_filter=""
exclude_filter=""
export_path=""
script_export_mode=2

[preset.0.options]

binary_format/architecture="x86_64"
binary_format/embed_pck=false
debug/export_console_wrapper=2
application/modify_resources=false

[preset.1]

name="Linux"
platform="Linux"
runnable=true
dedicated_server=false
export_filter="all_resources"
include_filter=""
exclude_filter=""
export_path=""
script_export_mode=2

[preset.1.options]

binary_format/architecture="x86_64"
binary_format/embed_pck=false
debug/export_console_wrapper=0
""",
    ".server-build": "gemheart.community\n",
}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--godot", type=Path)
    parser.add_argument("--release", choices=("Windows", "Linux"), action="append", default=[])
    args = parser.parse_args()
    if args.release and not args.godot:
        parser.error("set --godot when exporting a native server")
    target = args.directory.resolve()
    if target == BASE or BASE in target.parents or target in BASE.parents:
        parser.error("choose a separate build directory outside the game project")
    if target.exists() and any(target.iterdir()) and not (target / ".server-build").is_file():
        parser.error("use an empty directory or a previous server build")
    target.mkdir(parents=True, exist_ok=True)
    paths = list(FILES)
    for rel in FILES:
        uid = Path(str(rel) + ".uid")
        if (BASE / uid).is_file():
            paths.append(uid)
    for rel in paths:
        dest = target / rel
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(BASE / rel, dest)
    for name, text in MANIFEST.items():
        (target / name).write_text(text, encoding="utf-8")
        paths.append(Path(name))
    for name in ("start.ps1", "README.md"):
        shutil.copyfile(Path(__file__).with_name(name), target / name)
        paths.append(Path(name))
    if args.godot:
        subprocess.run([str(args.godot.resolve()), "--headless", "--path", str(target),
                        "--import"], check=True, timeout=90)
        subprocess.run([str(args.godot.resolve()), "--headless", "--path", str(target),
                        "--script", str(Path(__file__).with_name("pack_navigation.gd").resolve())],
                       check=True, timeout=60)
    for platform in args.release:
        out = target.with_name(target.name + "-" + platform)
        out.mkdir(parents=True, exist_ok=True)
        exe = "Community.exe" if platform == "Windows" else "Community.x86_64"
        subprocess.run([str(args.godot.resolve()), "--headless", "--path", str(target),
                        "--export-release", platform, str(out / exe)], check=True, timeout=150)
        subprocess.run([str(args.godot.resolve()), "--headless", "--path", str(target),
                        "--script", str(Path(__file__).with_name("notices.gd").resolve()), "--",
                        str(out.resolve() / "Godot-NOTICES.txt")], check=True, timeout=60)
        shutil.copyfile(target / "README.md", out / "README.md")
        if platform == "Windows":
            (out / "LocalTest.cmd").write_text(
                '@echo off\ncd /d "%~dp0"\nCommunity.console.exe --headless -- --world-server=127.0.0.1:32271\npause\n',
                encoding="ascii")
            (out / "StopLocal.cmd").write_text(
                '@echo off\ncd /d "%~dp0"\nCommunity.console.exe --headless -- --world-stop=32271\npause\n',
                encoding="ascii")
        files = [out / exe, out / "Community.pck", out / "README.md", out / "Godot-NOTICES.txt"]
        if platform == "Windows":
            files.extend([out / "LocalTest.cmd", out / "StopLocal.cmd", out / "Community.console.exe"])
        with zipfile.ZipFile(out.with_name(out.name + ".zip"), "w", zipfile.ZIP_DEFLATED) as z:
            for f in files:
                if platform == "Linux" and f.name == exe:
                    # Windows files do not carry the Unix execute bit. Record
                    # a regular file with mode 0755 for Linux unzip clients.
                    info = zipfile.ZipInfo.from_file(f, f.name)
                    info.create_system = 3
                    info.external_attr = 0o100755 << 16
                    info.compress_type = zipfile.ZIP_DEFLATED
                    with f.open("rb") as source, z.open(info, "w") as packed:
                        shutil.copyfileobj(source, packed)
                else:
                    z.write(f, f.name)
    archive = target.with_name(target.name + ".zip")
    with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as z:
        for rel in paths:
            z.write(target / rel, str(rel))
    print(f"Community package {archive} · {len(paths)} files · {archive.stat().st_size} bytes")


if __name__ == "__main__":
    main()
