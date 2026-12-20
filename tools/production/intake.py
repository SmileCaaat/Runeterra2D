"""Prepare empty ID folders and the travel journal's local sample viewer.

The generated folder is portable. It needs a modern browser, no server and no
access to the original repo. Never reads, archives or modifies existing samples.
"""
import argparse
import json
import re
import shutil
import zipfile
from pathlib import Path

from catalog import ROOT, compile_tables, require

ART = ROOT / "assets/ui/expedition"
BATCHES = {"P0": "P0 首批半身像", "P1": "P1 第一趟旅程", "P2": "P2 后续扩充"}
PAGE = "旅团选材簿.html"
README = """城邦旅团  ·  候选资源

先打开「旅团选材簿.html」。不需要联网，图版文件夹请与网页一起保留。
首批找 N01、N02、N03、G01、G11，每人一张带职业信物的半身像即可。
可以先用预览图。把不同候选放在同一编号下不同子目录，保留原名。
记录来源、可使用范围和缺件。压缩包可先存放，看预览时使用解压后的图片。

点网页的「读取样本目录」，可选整个候选资源目录、某批或单一编号目录。
浏览器可能用「上传」表示允许选择文件。网页离线读取，不向外发送文件。
刷新会清除本次预览。进度、来源和使用范围请填在工作簿「资源配对」F–J 列。
同一编号可以多次比对，请保留原始文件和授权记录。放入文件不等于通过验收。
"""


def payload(tables):
    """Derive folder paths only from the reviewed master table, never user input."""
    rows = []
    for code, batch, group, name, where, spec, brief, reuse, status in tables["needs"][1:]:
        path = ""
        if batch in BATCHES:
            parts = [BATCHES[batch]]
            if batch != "P0":
                parts.append(group)
            parts.append(f"{code} {name.replace('，', ' ')}")
            require(all(re.fullmatch(r"[\w 、-]+", p) and not p.endswith(" ") for p in parts), code)
            path = "/".join(parts)
        else:
            require(batch == "已有", code)
        rows.append(dict(code=code, batch=batch, group=group, name=name, where=where, spec=spec,
                         brief=brief, reuse=reuse, status=status, path=path))
    specs = {row[0]: row[1:] for row in tables["specs"][1:]}
    return dict(rows=rows, specs=specs)


def build(target, archive=False):
    target = target.resolve()
    require(target != ROOT and ROOT not in target.parents, "请选择工程外的新目录")
    require(not target.exists(), "不覆盖已有目录，请指定新的目录名")
    dest = target.with_name(target.name + ".zip")
    if archive:
        require(not dest.exists(), "同名压缩包已存在")
    data = payload(compile_tables())
    text = Path(__file__).with_name("shelf.html").read_text(encoding="utf-8")
    require(text.count("/*CARAVAN_DATA*/") == 1, "网页数据插槽不匹配")
    encoded = json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace("<", "\\u003c")
    files = ["图版/daybreak.png", "图版/caravan_goods.png"]
    for name in files:
        with (ART / Path(name).name).open("rb") as image:
            require(image.read(8) == b"\x89PNG\r\n\x1a\n", "缺少插画，请检查 LFS")
    target.mkdir(parents=True)
    (target / "图版").mkdir()
    for name in files:
        with (ART / Path(name).name).open("rb") as image, (target / name).open("xb") as copy:
            shutil.copyfileobj(image, copy)
    with (target / PAGE).open("x", encoding="utf-8", newline="\n") as stream:
        stream.write(text.replace("/*CARAVAN_DATA*/", encoded))
    guide = "放样本前读我.txt"
    with (target / guide).open("x", encoding="utf-8-sig", newline="\n") as stream:
        stream.write(README)
    folders = [row["path"] for row in data["rows"] if row["path"]]
    for folder in folders:
        (target / folder).mkdir(parents=True)
    if archive:
        # Always use a whitelist. Even if a file is added while packaging a
        # new kit, no personal sample or permission record can enter the ZIP.
        with zipfile.ZipFile(dest, "x", compression=zipfile.ZIP_DEFLATED) as kit:
            for name in [*files, guide, PAGE, *folders]:
                kit.write(target / name, "候选资源/" + name)
    return len(folders)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--zip", action="store_true", help="also write a portable ZIP next to the new folder")
    args = parser.parse_args()
    try:
        count = build(args.folder, args.zip)
    except (ValueError, OSError) as error:
        parser.error(str(error))
    print(f"{count} 个编号目录  ·  {args.folder / PAGE}")


if __name__ == "__main__":
    main()
