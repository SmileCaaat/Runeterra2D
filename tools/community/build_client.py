"""Build a private Windows playtest from a clean, allow-listed staging project.

Run at the repository root after building the combat database. No local
credentials, editor add-ons, project logs or user data are copied.
"""
import argparse
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import zipfile

BASE = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
# Runtime classes can be referenced by class_name. All other add-on files are
# followed as explicit, transitive dependencies of the game scenes and scripts.
CLASSES = ("scripts", "data/definitions", "assets/Starter_Vfx/scripts", "assets/BinbunVFX_Vol2/shared/script")
TYPES = {".gd", ".gdshader", ".gdshaderinc", ".tscn", ".tres", ".res",
         ".svg", ".png", ".jpg", ".webp", ".wav", ".mp3", ".ogg", ".glb",
         ".ttf", ".otf", ".csv", ".json"}
TEXT = {".gd", ".gdshader", ".gdshaderinc", ".tscn", ".tres"}
RUNTIME = ("assets/", "scripts/", "data/definitions/", "data/generated/",
           "scenes/", "addons/vfx_library/effects/", "addons/vfx_library/assets/")
ROOTS = {"DNF_Style_Prototype.tscn", "default_bus_layout.tres", "icon.svg",
         "data/source/stage_layout_profiles.csv", "data/generated/combat_database.tres"}
IGNORE = ("scenes/tests/", "scripts/tools/", "scripts/data/", "scripts/adventure/campaign/community_server.gd")
PRESET = """[preset.0]
name="Windows"
platform="Windows Desktop"
runnable=true
export_filter="all_resources"
include_filter="*.json,*.csv"
exclude_filter=""
export_path=""
script_export_mode=2

[preset.0.options]
binary_format/architecture="x86_64"
binary_format/embed_pck=false
debug/export_console_wrapper=0
application/modify_resources=false
"""


def stage(work):
    """Copy gameplay files and their import metadata. Never reuse an editor cache."""
    project = (BASE / "project.godot").read_text(encoding="utf-8")
    project = re.sub(r"(?ms)^\[editor_plugins\].*?(?=^\[|\Z)", "", project)
    project = re.sub(r"(?m)^(?:DialogueManager|PhantomCameraManager|VFX|EnvVFX|_mcp_game_helper)=.*\n", "", project)
    if "godot_ai" in project or "res://addons/" in project:
        raise ValueError("Inspect unexpected runtime plugins before exporting")
    # Preserve the development project's data by isolating playtest saves.
    project = project.replace('[application]\n', '[application]\nconfig/use_custom_user_dir=true\nconfig/custom_user_dir_name="GemheartPlaytest"\n')
    project = project.replace("window/size/window_width_override=1920","window/size/window_width_override=1280")
    project = project.replace("window/size/window_height_override=1080","window/size/window_height_override=720")
    (work / "project.godot").write_text(project, encoding="utf-8")
    (work / "export_presets.cfg").write_text(PRESET, encoding="utf-8")
    pending = set(ROOTS)
    for group in CLASSES:
        for p in (BASE / group).rglob("*.gd"):
            rel = p.relative_to(BASE).as_posix()
            if not rel.startswith(IGNORE):
                pending.add(rel)
    for scene in (BASE / "scenes").rglob("*.tscn"):
        rel = scene.relative_to(BASE).as_posix()
        if not rel.startswith(IGNORE):
            pending.add(rel)
    # Recursively loaded particles, atlas metadata, GLB textures and embedded
    # database paths are needed at runtime even if a scene has no ext_resource.
    for pat in ("assets/vfx/ryze_replicas/textures/*.png", "assets/vfx/ryze_replicas/meshes/*.json",
                "assets/vfx/**/spritesheet.json", "assets/characters/**/*.png",
                "assets/monsters/**/*.png", "assets/stages/marches/*.res", "assets/audio/**/*.ogg"):
        pending.update(p.relative_to(BASE).as_posix() for p in BASE.glob(pat))
    done = set()
    while pending:
        rel = pending.pop()
        if rel in done:
            continue
        path = BASE / rel
        if (rel not in ROOTS and not rel.startswith(RUNTIME) or rel.startswith(IGNORE)
                or path.suffix.lower() not in TYPES or ".." in Path(rel).parts
                or not path.resolve().is_relative_to(BASE) or not path.is_file()):
            raise ValueError(f"Missing or unexpected gameplay resource: {rel}")
        dest = work / rel
        dest.parent.mkdir(parents=True, exist_ok=True)
        if rel.startswith("assets/vfx/ryze_replicas/meshes/"):
            # Runtime needs only faces and positions. The original mesh name
            # may contain an absolute path from a source art tool.
            raw = json.loads(path.read_text(encoding="utf-8"))
            data = {"positions": raw["positions"],
                    "faces": [{k: f[k] for k in ("uvs", "indices")} for f in raw["faces"]]}
            dest.write_text(json.dumps(data, separators=(",",":")), encoding="utf-8")
        else:
            shutil.copyfile(path, dest)
        done.add(rel)
        for suffix in (".uid", ".import"):
            sidecar = Path(str(path) + suffix)
            if sidecar.is_file() and sidecar.resolve().is_relative_to(BASE):
                shutil.copyfile(sidecar, Path(str(dest) + suffix))
        if path.suffix in TEXT:
            text = path.read_text(encoding="utf-8-sig")
            for name in re.findall(r"""["']res://([^"\n']+)["']""", text):
                if Path(name).suffix.lower() in TYPES and "%" not in name:
                    pending.add(name)
    for f in work.rglob("*"):
        if f.suffix in TEXT | {".csv", ".json", ".import", ".godot"}:
            text = f.read_text(encoding="utf-8-sig")
            if re.search(r"\b[A-Za-z]:[\\/]|/Users/|/home/|godot_ai", text):
                raise ValueError("Private trace in runtime file " + f.relative_to(work).as_posix())
    print(f"Runtime inventory: {len(done)} assets plus sidecars")


def run(godot, cwd, *args):
    proc = subprocess.run([str(godot), "--headless", *map(str, args)], cwd=cwd,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                          encoding="utf-8", errors="replace", timeout=240)
    if proc.returncode or re.search(r"(?m)^(?:SCRIPT ERROR|ERROR|WARNING):", proc.stdout):
        raise RuntimeError(proc.stdout)
    return proc.stdout


def prepare_guild_tour(godot, work):
    """Build the campaign in a fresh solo simulation. Never copy a personal save."""
    source = HERE.parent / "journey_capture"
    result = run(godot, BASE, "--path", BASE, "--script",
                 "res://tools/journey_capture/guild_checkpoint.gd", "--", work / "opening")
    if "GUILD_CHECKPOINT members=12 at=halls" not in result or not (work / "opening-1.bin").is_file():
        raise RuntimeError(result)
    project = work / "project.godot"
    config = project.read_text(encoding="utf-8")
    marker = 'GameFlow="*res://scenes/adventure/game_flow.tscn"'
    if config.count(marker) != 1 or config.count('"GemheartPlaytest"') != 1:
        raise ValueError("Check the preview's save isolation and autoload order")
    config = config.replace('"GemheartPlaytest"', '"GemheartGuildTour"')
    config = config.replace(marker, marker + '\nGuildTour="res://guild_opening.gd"')
    project.write_text(config, encoding="utf-8")
    shutil.copyfile(source / "guild_opening.gd", work / "guild_opening.gd")
    preset = PRESET.replace("*.json,*.csv", "*.json,*.csv,opening-1.bin")
    (work / "export_presets.cfg").write_text(preset, encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path, help="New or empty directory outside the project")
    parser.add_argument("--godot", type=Path, required=True)
    parser.add_argument("--guild-tour", action="store_true",
                        help="Start with a full guild in an isolated local preview")
    args = parser.parse_args()
    godot = args.godot.resolve(strict=True)
    output = args.directory.resolve()
    archive = output.with_name(output.name + ".zip")
    if (output == BASE or BASE in output.parents or output in BASE.parents or
            archive.exists() or (output.exists() and any(output.iterdir()))):
        parser.error("Use a new, separate build directory and archive name")
    output.mkdir(exist_ok=True, parents=True)
    with tempfile.TemporaryDirectory(prefix="gemheart-playtest-") as scratch:
        work = Path(scratch).resolve()
        stage(work)
        if args.guild_tour:
            prepare_guild_tour(godot, work)
        print("Importing playtest resources...", flush=True)
        run(godot, work, "--path", work, "--import")
        run(godot, work, "--path", work, "--export-release", "Windows", output / "Expedition.exe")
        run(godot, work, "--path", work, "--script", HERE / "notices.gd", "--",
            output / "Godot-NOTICES.txt")
    # The staging project no longer exists. Even a dynamic load must come
    # from the exported package and cannot silently open a development file.
    checks = ["--", "--guild-tour"] if args.guild_tour else []
    report = run(godot, output, "--main-pack", output / "Expedition.pck", "--quit-after", "240",
                 "--script", HERE / "check_client.gd", *checks)
    if "PLAYTEST_OK" not in report or (args.guild_tour and "GUILD_OPENING members=12" not in report):
        raise RuntimeError(report)
    print(report.strip())
    if args.guild_tour:
        shutil.copyfile(HERE.parent / "journey_capture/GUILD.md", output / "README.md")
    else:
        shutil.copyfile(HERE / "PLAYTEST.md", output / "README.md")
    shutil.copyfile(BASE / "assets/GODOT-VFX-LIBRARY/LICENSE", output / "VFX-LICENSE.txt")
    with zipfile.ZipFile(archive, "x", zipfile.ZIP_DEFLATED) as z:
        for name in ("Expedition.exe", "Expedition.pck", "README.md",
                     "Godot-NOTICES.txt", "VFX-LICENSE.txt"):
            z.write(output / name, name)
    print(f"Windows playtest {archive} · {archive.stat().st_size} bytes")


if __name__ == "__main__":
    main()
