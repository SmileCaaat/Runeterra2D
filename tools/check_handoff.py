"""Offline preflight for live project guides, sourcing tables and dated copies.

Run from a source checkout, after LFS. Third-party packages, editor plug-ins
and the contents of explicitly archived guides have separate lifecycles.
"""
from collections import Counter
from hashlib import sha256
import json
from pathlib import Path
import re
from urllib.parse import unquote

from production import catalog, champion_plan

ROOT = catalog.ROOT
INDEX = ROOT / "docs/maintenance.md"
ARCHIVES = ("docs/imported/", "docs/skills/")
HISTORY = {
    "docs/history/gemheart-first-mvp.md", "docs/combat/hardcoding-audit.md",
    "docs/combat/champion-data-contract-audit.md", "docs/stages/training-ground-image-generation-spec.md",
    "docs-design/cursor-handoff.md", "docs-design/AwakeningCutIn 系统设计方案（16_9 动态漫画分镜版）.md",
}
KIND = {"city": "城池", "village": "聚落", "port": "港口", "wood": "林地",
        "fort": "要塞", "mine": "矿场", "abbey": "圣所"}
LINK = re.compile(r"\[[^]\n]*\]\(([^)\n]+)\)")


def read(path):
    return (ROOT / path).read_text(encoding="utf-8-sig")


def verify_archives():
    records = json.loads(read("docs/archive-manifest.json"))["files"]
    known = set()
    crlf = 0
    for row in records:
        path = row["destination"].replace("\\", "/")
        if not path.startswith(ARCHIVES) or path in known or ".." in path.split("/"):
            raise ValueError(f"归档清单路径冲突 {path}")
        known.add(path)
        data = (ROOT / path).read_bytes()
        expected = row["sha256"].lower()
        if sha256(data).hexdigest() == expected:
            continue
        # Some September digests were taken on Windows before the repository
        # enforced LF. Allow only a reversible LF -> CRLF expansion of text.
        # Mixed endings, binaries, missing final newlines and edits still fail.
        if b"\r" in data or b"\0" in data or path.lower().endswith(".png"):
            raise ValueError(f"归档原文变化 {path}")
        data.decode("utf-8")
        if sha256(data.replace(b"\n", b"\r\n")).hexdigest() != expected:
            raise ValueError(f"归档原文变化 {path}")
        crlf += 1
    if len(known) != 38:
        raise ValueError("九月归档清单不完整")
    for base in ARCHIVES:
        for p in (ROOT / base).rglob("*"):
            if p.is_file() and p.suffix != ".import" and p.relative_to(ROOT).as_posix() not in known:
                raise ValueError(f"有文件未登记在归档清单 {p}")
    return len(records), crlf


def markdown():
    paths = list(ROOT.glob("*.md"))
    for directory in ("docs", "docs-design", "tools", "data", "assets/vfx"):
        paths.extend((ROOT / directory).rglob("*.md"))
    return {p.relative_to(ROOT).as_posix(): p for p in paths
            if not p.relative_to(ROOT).as_posix().startswith(ARCHIVES)}


def verify_docs():
    guides = markdown()
    linked = {INDEX}
    issues = []
    total = 0
    for name, guide in sorted(guides.items()):
        source = read(name)
        # The historical body intentionally names locations that no longer exist.
        if name in HISTORY:
            source = "\n".join(source.splitlines()[:3])
            if not re.search("历史|归档", source):
                issues.append(f"{name} 缺少历史标记")
        elif re.search(r"(?i)\b[a-z]:[\\/]\\?(users|godot_projects|a1tools)[\\/]", source):
            issues.append(f"{name} 含本机绝对路径")
        in_code = False
        for n, line in enumerate(source.splitlines(), 1):
            if line.lstrip().startswith("~~~") or line.lstrip().startswith(chr(96)*3):
                in_code = not in_code
                continue
            if in_code:
                continue
            for target in LINK.findall(line):
                if target.startswith(("http://", "https://", "mailto:", "#")):
                    continue
                total += 1
                path = unquote(target.split("#", 1)[0].strip("<>"))
                dest = (guide.parent / path).resolve()
                if ROOT not in dest.parents or not dest.exists():
                    issues.append(f"{name}:{n} 无法从仓库访问 {target}")
                if guide == INDEX:
                    linked.add(dest)
    for name, guide in guides.items():
        if guide not in linked:
            issues.append(f"{name} 缺少 docs/maintenance.md 入口")
    if issues:
        raise ValueError("\n".join(issues))
    return len(guides), total


def verify_places():
    world = json.loads(read("data/adventure/marches.json"))
    places = {}
    for line in read("docs/adventure/gazetteer.md").splitlines():
        if not line.startswith("| ") or chr(96) not in line:
            continue
        name, origin, kind, key, point, prose = (v.strip() for v in line.strip("|").split("|"))
        key = key.strip(chr(96))
        if key in places:
            raise ValueError(f"地名录重复 {key}")
        places[key] = [name, origin, kind, point, prose]
    for key, name, kind, _, x, z in world["sites"]:
        origin, prose = world["gazetteer"][key]
        expected = [name, origin or "**本作原创**", KIND[kind], f"{x} / {z}", prose]
        if places.pop(key, None) != expected:
            raise ValueError(f"请核对地名录 {key} {expected}")
    if places:
        raise ValueError(f"地名录多余 {list(places)}")
    return len(world["sites"])


def version(file, symbol):
    return re.search(rf"^const {symbol} := ([0-9]+)$", read(catalog.CAMPAIGN / file), re.M)[1]


def verify_versions():
    protocol = version("campaign_messages.gd", "PROTOCOL")
    fmt = version("campaign_store.gd", "FORMAT")
    for name in ("README.md", "tools/community/PLAYTEST.md", "tools/community/README.md",
                 "docs/adventure/caravan.md", "docs/adventure/community.md"):
        plain = re.sub(r"\[[^]]*协议\]\([^)]+\)", "协议", read(name)).replace("**", "")
        if not re.search(rf"协议(?:为)? {protocol}(?!\d)", plain):
            raise ValueError(f"{name} 联机协议应为 {protocol}")
        if name != "README.md" and not re.search(rf"存档格式(?:为)? {fmt}(?!\d)|采用第 {fmt} 版", plain):
            raise ValueError(f"{name} 存档格式应为 {fmt}")
    schema = catalog.source("combat_rules")["schema.version"]["value"]
    for name in ("docs/combat/data-contracts.md", "docs/combat/formula-reference.md", "data/README.md"):
        if not re.search(rf"schema.version={schema}(?!\d)", read(name)):
            raise ValueError(f"{name} 战斗库版本应为 {schema}")
    builder = read("scripts/data/combat_data_builder.gd").split("const TABLE_FILES := [")[1].split("]")[0]
    tables = re.findall(r'"([^"]+\.csv)"', builder)
    if len(tables) != 20 or len(set(tables)) != 20:
        raise ValueError("战斗库源表数量有变更")
    tables.append("stage_layout_profiles.csv")
    for name in tables:
        if not (ROOT / "data/source" / name).is_file() or any(
                name not in read(doc) for doc in ("docs/combat/data-contracts.md", "data/README.md")):
            raise ValueError(f"战斗源表或说明缺失 {name}")
    return protocol, fmt, schema


def main():
    archives, crlf = verify_archives()
    count, links = verify_docs()
    sites = verify_places()
    protocol, fmt, schema = verify_versions()
    plan = champion_plan.compile_plan()
    records = catalog.compile_tables()
    batches = Counter(row[1] for row in records["needs"][1:])
    if batches != {"P0": 5, "P1": 25, "P2": 79, "已有": 26}:
        raise ValueError(f"请更新选材交接的批次和数量 {batches}")
    print(f"HANDOFF_OK guides={count} links={links} archived={archives} crlf_restored={crlf} sites={sites} "
          f"protocol={protocol} format={fmt} schema={schema} packages={sum(batches.values())} "
          f"champions={len(plan['rows'])} arcs={len(plan['routes'])}")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, FileNotFoundError, KeyError) as error:
        raise SystemExit(str(error)) from error
