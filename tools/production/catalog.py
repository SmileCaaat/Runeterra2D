"""Cross-check sourcing briefs against the playable world and export tidy tables.

All inputs are versioned UTF-8 text. This is a read-only consumer of the
campaign definitions, never a second source of runtime names or balances.
Run without arguments to validate. --out requires an empty external directory.
"""
import argparse
import ast
import collections
import csv
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BRIEFS = ROOT / "docs/assets/matching"
CAMPAIGN = ROOT / "scripts/adventure/campaign"
ORDER = ("P0", "P1", "P2", "已有")
KINDS = dict(city="城市", village="村落", port="港口", fort="要塞", wood="林地", mine="矿区", abbey="修院")
# These are suggestions, not mandatory level spawns.
EXTRA = ["E03 E05", "E06", "E06", "E07", "E08", "E10", "E09", "E09 E07", "E07", "E10 E07", "E04 E05"]
FACES = dict(city="N04 N07", village="N05 N07", fort="N06 N09", port="N13 N14",
             wood="N11 N16", mine="N10 N14", abbey="N15 N16")
CASES = {
    "grain": ("N05 N07 N08", "L02 L12", "一袋麦粉、铜钥匙、破损屋梁"),
    "watch": ("N04 N06", "L03", "哨角、油灯、名册"),
    "guild": ("N07 N08", "L02", "契约、独卖印和空摊位"),
    "haven": ("N10 N18", "L02 L12", "木工工具、补缀帐篷和炊具"),
}


def require(check, reason):
    if not check:
        raise ValueError(reason)


def read_csv(path):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        rows = list(csv.reader(stream))
    width = len(rows[0])
    require(all(len(r) == width for r in rows), f"列数不一致 {path}")
    if path.parent == BRIEFS:
        require(all(v.strip() and v == v.strip() and v[0] not in "=+-@" for r in rows for v in r),
                f"空项、空白或表格公式 {path}")
        ids = [r[0] for r in rows[1:]]
        require(len(set(ids)) == len(ids), f"编号冲突 {path}")
    return rows


def source(name):
    rows = read_csv(ROOT / f"data/source/{name}.csv")
    return {r[0]: dict(zip(rows[0], r)) for r in rows[1:]}


def literal(script, name):
    """Only Godot constants containing plain arrays, dictionaries and scalars."""
    match = re.search(rf"^const {name} := ([^\n]+\]|\[.*?^\]|\{{.*?^\}})$", script, re.M | re.S)
    require(match, f"没有找到常量 {name}")
    return ast.literal_eval(match[1])


def expedition_tables(world, link):
    """Keep the playable campaign keys distinct from the stable art-pack IDs."""
    company = (CAMPAIGN / "company_charter.gd").read_text(encoding="utf-8")
    atlas = (CAMPAIGN / "road_atlas.gd").read_text(encoding="utf-8")
    # Normalize only known constants and coordinate pairs, then parse literals
    # without evaluating GDScript, Python functions, or any game code.
    constants = dict(re.findall(r"^const ([A-Z_]+) := (-?\d+)$", company, re.M))
    company = re.sub(r'("post":)([A-Z_]+)', lambda m: m[1]+constants[m[2]], company)
    atlas = re.sub(r"Vector2(\(-?\d+,-?\d+\))", r"\1", atlas)
    posts = literal(company, "POSTS")
    people = literal(company, "PEOPLE")
    requests = literal(atlas, "SITES")
    pay, fame, ready = (literal(atlas, key) for key in ("PAY", "RENOWN", "ESCORT_SIZE"))
    require(len(people) == 16 and len(requests) == 16 and len(posts) == 6, "名册或求援点需要同步")
    require((ROOT / "assets/ui/expedition/wayfarers.png").is_file(), "缺伙伴立绘")
    site = {row[0]: (row[1], world["realms"][row[3]][0]) for row in world["sites"]}
    slots = [["成员键", "现名", "称号", "常驻地", "地区", "签约银币", "声望门槛", "可任营职",
              "现用模板编号", "现用头像", "以后可补的职业特征", "见闻"]]
    roles = ("工具围裙、钳锤和打铁动作", "货单、斗秤和清点动作", "轻装、折图和观察远方",
             "药箱、绷带和包扎动作", "信袋、蜡印和递交动作", "护臂、路旗和指挥动作")
    for i, row in enumerate(people[1:], 1):
        place, region = site[row["home"]]
        key = link(dict(companion="H01 H02", garen="H01", ryze="H02")[row["kit"]])
        tile = f"wayfarers 第 {(i-2)//4+1} 行第 {(i-2)%4+1} 列" if i > 1 else "跟随另一位已有英雄"
        slots.append([f"R{i:02}", row["name"], row["title"], place, region, row["fee"], row["fame"],
                      posts[row["post"]], key, tile, roles[row["post"]], row["story"]])
    roads = [["求援键", "求援点", "回程聚落", "地区", "最低出战", "基础报酬", "声望",
              "现有对手", "当前资源", "后续可替换项", "求援内容"]]
    name = dict(crab="迅捷蟹", garen="重剑卫", ryze="符文术士")
    active = dict(crab="M00", garen="H01", ryze="H02")
    # Suggestions only. A pack assigned here is not yet a playable actor.
    later = ("M01 M02", "U01", "U01 U02", "M04", "M03 U04", "U03 U04", "U02 U03 U04",
             "M06", "M07", "M08 U05", "M10", "M11 M12", "M13", "M09", "M15 U05", "M02")
    require(len(later) == len(requests), "请核对每个野外点的后续候选")
    for i, row in enumerate(requests):
        place, region = site[row["home"]]
        tier = row["tier"]
        old = " ".join(dict.fromkeys(active[key] for key in row["foes"]))
        roads.append([f"Q{i:02}", row["name"], place, region, ready[tier], pay[tier], fame[tier],
                      "、".join(name[key] for key in row["foes"]), link("E05 "+old), link(later[i]), row["story"]])
    require(len({r[3] for r in roads[1:]}) == len(world["realms"]), "求援覆盖不全")
    return slots, roads


def compile_tables():
    """Return the manifest and coverage sheets in the same order for all readers."""
    world = json.loads((ROOT / "data/adventure/marches.json").read_text(encoding="utf-8"))
    charter = (CAMPAIGN / "trade_charter.gd").read_text(encoding="utf-8")
    incidents = (CAMPAIGN / "incident_book.gd").read_text(encoding="utf-8")
    goods, staff, guilds, links, outcomes = [literal(charter, key)
                                          for key in ("GOODS", "STAFF", "HOUSES", "LINKS", "RULINGS")]
    stories, after = [literal(incidents, key) for key in ("STORIES", "CONSEQUENCES")]
    realms, sites = world["realms"], world["sites"]
    require(len(set(r[0] for r in sites)) == len(sites) == len(world["gazetteer"]) == 63,
            "地点和地名录需要同步")
    require(len(guilds) == len(stories) == len(realms) == len(EXTRA) == 11, "地区数量发生变化")
    require(len(links) == len(outcomes) == 18 and len(goods) == 6 and len(staff) == 3, "商路或人员数量变化")
    require(set(CASES) == set(after), "缺少地方事件接力")
    classes, roles, units, ai = [source(x) for x in ("hero_classes", "hero_subclasses", "units", "ai_archetypes")]
    sheets = {key: read_csv(BRIEFS / (key + ".csv")) for key in
              ("specs", "profiles", "heroes", "packs", "evidence")}
    profiles = {r[0]: r for r in sheets["profiles"][1:]}
    evidence = {r[0]: r for r in sheets["evidence"][1:]}
    require(len(profiles) == len(staff) + len(guilds), "登记随员和联络人")
    require(len(evidence) == len(links), "每条双边关系需要一条物证建议")
    specs = {r[0] for r in sheets["specs"][1:]}
    packs = sheets["packs"]
    regions = [["编号", "地区", "地区中心", "组织", "姓名", "职责", "特产", "需求", "地方事件", "当地陈述", "后续场景", "色彩与物件"]]
    site_map = [["地点键", "地点", "地区", "类型", "行会代表", "公用人物", "野外候选", "场地建议", "交互", "原有见闻"]]
    crossings = [["物证号", "议题", "两端代表", "地区甲", "地区乙", "初始关系", "物证", "在场人物", "调解", "偏袒", "调解回信", "偏袒回信"]]
    events = [["阶段", "地区或前因", "事件", "内容", "人物建议", "道具或场景", "后续去向"]]
    heroes = [["编号", "阶段", "职业", "分支", "角色或原型", "分支键", "决策模板", "已有线索",
               "武器轮廓", "动作重点", "技能附加件", "预期验证"]]
    refs = []

    def link(text):
        refs.extend(text.split())
        return text

    def guild(i):
        return f"G{i+1:02d}"

    def realm(i):
        return realms[i][0]

    for i, row in enumerate(staff + guilds):
        is_staff = i < len(staff)
        zone = i - len(staff)
        key = f"N{i+1:02d}" if is_staff else guild(zone)
        code, priority, name, role, look, prop, townsfolk, beasts, props = profiles[key]
        check = row[:2] if is_staff else row[1:3]
        require([name, role] == check, f"人名或职务已变化 {key}")
        link(townsfolk)
        link(beasts)
        location = "全境营务" if is_staff else realm(zone) + "，" + row[0]
        packs.append([code, priority, "随员" if is_staff else "行会代表", name + "，" + role,
                      location, "FACE", look + "。手持" + prop, "半身图兼头像，不必先找模型",
                      ("当前为职业图标，" + row[2]) if is_staff else "已有名字和台词，当前配地区风景"])
        if is_staff:
            continue
        story = stories[zone]
        regions.append([code, realm(zone), realms[zone][2], row[0], name, role,
                        goods[row[3]], goods[row[4]], story[0], row[5], link(EXTRA[zone]), props])
        result = {"救济": "赈粮或独卖", "巡防": "换防或独卖", "工程": "赈粮"}[story[3]]
        events.append(["地方", realm(zone), story[0], story[1], link(code + " " + townsfolk),
                       props, result + "，过期引出避难"])
    for phase, (people, models, props) in CASES.items():
        data = after[phase]
        events.append(["接力", data[0], data[4], data[5].replace("%s", "出发地"), link(people),
                       link(models) + "，" + props, data[7][0][0] + " / " + data[7][1][0]])
    for sid, name, kind, reg, _x, _z in sites:
        key = guild(reg)
        inside = sid == "sunspire"
        props = {"sunspire": "E01", "wheat": "E03", "glen": "E04"}.get(sid, EXTRA[reg])
        site_map.append([sid, name, realm(reg), KINDS[kind], link(key),
                         link("N00 N04 N06" if inside else FACES[kind]), link(profiles[key][7]),
                         link("L07 " + props), "地图与广场" if inside else "地图交互",
                         world["gazetteer"][sid][1]])
    for i, (a, b, initial, title, _story) in enumerate(links):
        code, priority, subject, prop, look, people = evidence[f"I{i+1:02d}"]
        require(title == subject, "商路次序或标题已变更 " + code)
        pair = link(guild(a) + " " + guild(b))
        crossings.append([code, title, pair, realm(a), realm(b), initial, prop, link(people), *outcomes[i]])
        packs.append([code, priority, "争议物证", prop, title, "SPOT", look,
                      pair + " 双方和两个结局共用", "已有会谈文字，可后补小图"])
    covered = set()
    for code, priority, role, actor, clue, shape, moves, extra, test in sheets["heroes"][1:]:
        branch = roles[role]
        template = branch["ai_archetype_id"]
        require(template in ai and role not in covered, "缺少模板或重复职业 " + role)
        covered.add(role)
        active = [u for u in units.values() if u["subclass_id"] == role]
        require(bool(active) == (priority == "已有") and
                (not active or actor == active[0]["display_name"]), "英雄接入状态需同步 " + code)
        parent = classes[branch["class_id"]]["display_name"]
        heroes.append([code, priority, parent, branch["display_name"], actor, role, template,
                       clue, shape, moves, extra, test])
        packs.append([code, priority, "英雄", actor, parent + "，" + branch["display_name"],
                      "HERO", shape + "。先看" + moves, extra, clue])
    require(covered == set(roles) and len(covered) == len(ai), "未覆盖全部职业模板")
    require(set(units) == {"garen", "ryze", "scuttle_crab", "training_dummy"}, "已接入单位有变更")
    partners, outings = expedition_tables(world, link)
    ids = {r[0] for r in packs[1:]}
    require(len(ids) + 1 == len(packs), "跨表存在重复编号")
    for code, priority, group, name, location, spec, need, reuse, info in packs[1:]:
        require(priority in ORDER and spec in specs and re.fullmatch(r"[A-Z]{1,2}\d\d", code), code)
        if priority == "已有":
            require((ROOT / info).is_file(), f"复用位置缺失 {code} {info}")
        refs.extend(re.findall(r"\b[A-Z]{1,2}\d\d\b", need + " " + reuse + " " + info))
    require(set(refs) <= ids, f"编号不存在 {sorted(set(refs) - ids)}")
    # Present the three staff first. IDs never depend on this display order.
    sections = ("N", "G", "H", "U", "M", "D", "I", "A", "L", "E", "B", "FX", "S")
    packs[1:] = sorted(packs[1:], key=lambda row: (
        ORDER.index(row[1]), sections.index(row[0][:-2]), row[0]))
    result = dict(needs=packs, roles=heroes, guilds=regions, routes=crossings, incidents=events,
                  sites=site_map, specs=sheets["specs"], partners=partners, outings=outings)
    for label, rows in result.items():
        require(all(len(row) == len(rows[0]) for row in rows), "列数变化 " + label)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path)
    target = parser.parse_args().out
    tables = compile_tables()
    counts = collections.Counter(row[1] for row in tables["needs"][1:])
    print("  ".join(f"{k} {len(rows)-1}" for k, rows in tables.items()))
    print("  ".join(f"{k} {counts[k]}" for k in ORDER))
    if not target:
        return
    target = target.resolve()
    require(target != ROOT and ROOT not in target.parents, "请选择工程外的空目录")
    target.mkdir(parents=True, exist_ok=True)
    require(not any(target.iterdir()), "不覆盖现有交付或个人配对记录")
    for key, rows in tables.items():
        with (target / f"{key}.csv").open("x", encoding="utf-8-sig", newline="") as output:
            csv.writer(output).writerows(rows)
    with (target / "catalog.json").open("x", encoding="utf-8") as output:
        json.dump(tables, output, ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
