"""Validate the text-only PC champion plan and publish a standalone reading copy.

The Godot runtime never consumes these reference values. The optional online
check requests static JSON and HTTP headers only, never artwork or game files.
"""
import argparse
import collections
import concurrent.futures
import csv
import json
import re
import time
from pathlib import Path
from urllib.parse import quote
from urllib.request import Request, urlopen

ROOT = Path(__file__).resolve().parents[2]
MATCH = ROOT / "docs/assets/matching"
TEMPLATE = Path(__file__).with_name("champion_plan.html")
VERSION = "16.24.1"
DATE = "2026-12-20"
CDN = "https://ddragon.leagueoflegends.com/cdn/"
DRAGON = CDN + VERSION + "/data/"
WEB = "https://www.leagueoflegends.com/en-us/champions/"
WIKI = "https://wiki.leagueoflegends.com/en-us/"
SOURCES = {
    "拳头版本索引": "https://ddragon.leagueoflegends.com/api/versions.json",
    "端游中文名册": DRAGON + "zh_CN/champion.json",
    "端游英文名册": DRAGON + "en_US/champion.json",
    "端游属性与技能": DRAGON + "zh_CN/championFull.json",
    "国服英雄表": "https://game.gtimg.cn/images/lol/act/img/js/heroList/hero_list.js",
    "宇宙地区": "https://universe-meeps.leagueoflegends.com/v1/en_us/champion-browse/index.json",
    "官网英雄页": WEB,
    "数据字段说明": "https://developer.riotgames.com/docs/lol",
    "26.19 瑞兹调整": "https://www.leagueoflegends.com/en-us/news/game-updates/league-of-legends-patch-26-19-notes/",
}
ZONES = dict(zip("demacia noxus ionia shurima freljord piltover zaun ixtal shadow-isles bilgewater "
                 "mount-targon void bandle-city unaffiliated".split(),
                 "德玛西亚 诺克萨斯 艾欧尼亚 恕瑞玛 弗雷尔卓德 皮尔特沃夫 祖安 以绪塔尔 暗影岛 比尔吉沃特 巨神峰 虚空 班德尔城 无固定归属".split()))
KINDS = ["长期入团", "限期同行", "势力协约", "遭遇首领", "世界事件"]
STAGES = ["现役", "首批", "补齐分支", "旅伴", "协约", "首领", "世界"]
PHASES = dict(zip(KINDS, ["旅伴", "旅伴", "协约", "首领", "世界"]))
BASE = ["hp", "hpperlevel", "mp", "mpperlevel", "movespeed", "armor", "armorperlevel", "spellblock",
        "spellblockperlevel", "attackrange", "hpregen", "hpregenperlevel", "mpregen", "mpregenperlevel",
        "crit", "critperlevel", "attackdamage", "attackdamageperlevel", "attackspeedperlevel", "attackspeed"]
# Data Dragon and the national mirror both publish all-zero AD growth in this snapshot.
RECHECK = "attackdamageperlevel"
POSTS = ["工匠", "军需官", "斥候", "医师", "使者", "护卫长"]
ATTRS = ["英雄编号", "交接码", "阶段", "资产", "英雄键", "姓名", "称号", "英文名", "宇宙归属", "事件线",
         "地点键", "参与方式", "营职", "职业键", "起始站位", "相遇条件", "旅途影响", "战斗决策", "状态机核对"]
NAMES = "id code stage asset alias cn title en region route loc kind post role lane meet effect combat adapter".split()


def require(value, message):
    if not value:
        raise ValueError(message)


def read_table(file):
    with file.open(encoding="utf-8-sig", newline="") as handle:
        table = csv.DictReader(handle)
        rows = list(table)
    require(rows and len(table.fieldnames) == len(set(table.fieldnames)), f"空表或重复列 {file}")
    for i, row in enumerate(rows, 2):
        require(None not in row and (file.parent != MATCH or all(
            v and v.strip() == v and v[0] not in "=+-@" for v in row.values())),
                f"第 {i} 行缺项、空格、公式或多余列 {file}")
    return rows


def index_rows(rows, key):
    result = {row[key]: row for row in rows}
    require(len(result) == len(rows), f"{key} 重复")
    return result


def links(hero):
    """The technical key, including its case, determines the default skin paths."""
    a = hero["alias"]
    return {
        "page": WEB + a.lower() + "/",
        "data": DRAGON + "zh_CN/champion/" + a + ".json",
        "wiki": WIKI + quote(hero["en"].replace(" ", "_"), safe="':.()"),
        "icon": CDN + VERSION + "/img/champion/" + a + ".png",
        "portrait": CDN + "img/champion/loading/" + a + "_0.jpg",
        "splash": CDN + "img/champion/splash/" + a + "_0.jpg",
    }


def compile_plan():
    """One immutable PC key joins region, route, project branch, brief and numeric reference."""
    heroes = read_table(MATCH / "champions.csv")
    require(len(heroes) == 173 and list(heroes[0]) == ATTRS, "请核对端游快照版本、人数和列名")
    rows = [dict(zip(NAMES, hero.values())) for hero in heroes]
    by_id = index_rows(rows, "id")
    for key in ["cn", "en", "alias", "code", "meet", "effect", "combat", "adapter"]:
        index_rows(rows, key)
    ref = index_rows(read_table(MATCH / "champion_reference.csv"), "英雄编号")
    require(ref.keys() == by_id.keys(), "参考表和名册英雄编号不一致")
    world = json.loads((ROOT / "data/adventure/marches.json").read_bytes())
    sites = {s[0]: (s[1], world["realms"][s[3]][0]) for s in world["sites"]}
    branches = index_rows(read_table(ROOT / "data/source/hero_subclasses.csv"), "subclass_id")
    units = {u["unit_id"]: u for u in read_table(ROOT / "data/source/units.csv")}
    routes = []
    covered = []
    for record in read_table(MATCH / "champion_routes.csv"):
        key, name, path, group, start, team, choice, offline = record.values()
        locations = path.split()
        ids = group.split()
        require(len(locations) >= 2 and set(locations) <= sites.keys(), f"无效路线 {key}")
        require(ids and all(i in by_id and by_id[i]["route"] == key for i in ids), f"名单错位 {key}")
        covered.extend(ids)
        routes.append(dict(key=key, name=name, path=" → ".join(sites[k][0] for k in locations), ids=ids,
                           members="、".join(by_id[k]["cn"] for k in ids), start=start, team=team,
                           choice=choice, offline=offline))
    route_map = index_rows(routes, "key")
    require(len(routes) == 21 and sorted(covered) == sorted(by_id), "每位英雄恰有一条主事件线")
    for h in rows:
        key, identifier = h["alias"], h["id"]
        require(re.fullmatch("[A-Za-z0-9]+", key) and re.fullmatch("[1-9][0-9]*", identifier), "非法英雄键")
        require(re.fullmatch(r"H\d{2}", h["code"]) or h["code"] == f"C{int(identifier):03}", "交接码错位 " + key)
        require(h["region"] in ZONES.values() and h["kind"] in KINDS and h["stage"] in STAGES, key)
        require(h["post"] in (POSTS if h["kind"] in KINDS[:2] else ["不占营职"]), "营职错位 " + key)
        require(h["lane"] in ("前阵中路", "前阵侧翼", "后阵侧翼"), "站位无效 " + key)
        require(h["stage"] == PHASES[h["kind"]] or
                (h["stage"] in STAGES[:3] and h["kind"] in KINDS[:2]), "批次错位 " + key)
        h["site"], h["realm"] = sites[h["loc"]]
        h["story"] = route_map[h["route"]]["name"]
        branch = branches[h["role"]]
        h["branch"], h["brain"] = branch["display_name"], branch["ai_archetype_id"]
        if h["asset"] == "已接入":
            role = units[key.lower()]
            require(role["display_name"] == h["cn"] and role["subclass_id"] == h["role"] and h["stage"] == "现役", key)
        else:
            require(h["stage"] != "现役" and h["asset"] == ("独立预览" if key == "Jinx" else "待提供"), key)
        snapshot = ref[identifier]
        h["stats"] = {k: float(snapshot[k]) for k in BASE}
        h["resource"] = snapshot["资源类型"]
        h["skills"] = [{"key": k, "name": snapshot[k], "cd": snapshot.get(k + "秒", "")}
                       for k in ("被动", "Q", "W", "E", "R")]
        require(all(0 <= v < 1e5 for v in h["stats"].values()) and h["stats"][RECHECK] == 0, "属性异常 " + key)
        require(all(re.fullmatch(r"[0-9]+(?:\.[0-9]+)?(?:/[0-9]+(?:\.[0-9]+)?)*", s["cd"])
                    for s in h["skills"][1:]), "技能冷却异常 " + key)
        h["links"] = links(h)
    require({h["loc"] for h in rows} == sites.keys() and {h["role"] for h in rows} == branches.keys(),
            "地点或职业覆盖不全")
    require({h["region"] for h in rows} == set(ZONES.values()), "宇宙分区缺失")
    require({h["post"] for h in rows if h["stage"] == "首批"} == set(POSTS), "首批未覆盖六个营职")
    require({h["role"] for h in rows if h["stage"] in STAGES[:3]} == branches.keys(), "前两批职业覆盖不全")
    require(by_id["516"]["post"] == "工匠" and by_id["15"]["post"] == "军需官", "营职基准不符")
    require(collections.Counter(h["asset"] for h in rows) == {"已接入": 2, "独立预览": 1, "待提供": 170}, "接入状态需要核对")
    return dict(version=VERSION, date=DATE, rows=rows, routes=routes, sources=SOURCES, kinds=KINDS,
                posts=POSTS, stages=STAGES)


def request(url, method="GET"):
    last = None
    for retry in range(3):
        try:
            query = Request(url, headers={"User-Agent": "RuneterraRosterReference/1.0 (planning link checker)"}, method=method)
            with urlopen(query, timeout=18) as response:
                require(response.status == 200, f"{url} {response.status}")
                if method == "HEAD":
                    return response.headers.get_content_type()
                return json.loads(response.read().decode("utf-8-sig"))
        except OSError as exc:
            last = exc
            time.sleep(retry + 1)
    raise RuntimeError(f"无法核验 {url}") from last


def verify_sources(plan):
    """Track identity by numeric key. Localizations swap the Chinese name/title fields."""
    def norm(s):
        return re.sub(r"[^a-z0-9]", "", s.lower())

    source = request(SOURCES["端游属性与技能"])
    en = request(SOURCES["端游英文名册"])["data"]
    mirror = request(SOURCES["国服英雄表"])
    cn = index_rows(mirror["hero"], "heroId")
    universe = request(SOURCES["宇宙地区"])["champions"]
    zones = {norm(c["slug"]): ZONES[c["associated-faction-slug"]] for c in universe}
    expected = {h["alias"] for h in plan["rows"]}
    require(set(source["data"]) == expected == en.keys() and source["version"] == VERSION, "官方版本不匹配")
    require(cn.keys() == {h["id"] for h in plan["rows"]}, "在册英雄有变化，请人工审核增减")
    for h in plan["rows"]:
        key, i = h["alias"], h["id"]
        c = source["data"][key]
        require(i == c["key"] == en[key]["key"] and h["en"] == en[key]["name"], key)
        require(h["cn"] == c["title"] == cn[i]["title"] and h["title"] == c["name"] == cn[i]["name"], key)
        require(zones[norm("renataglasc" if key == "Renata" else key)] == h["region"], key)
        require(h["stats"] == c["stats"] == en[key]["stats"], "基础值有变 " + key)
        require(h["resource"] == (c["partype"] or "未标注"), key)
        actual = [(s["name"], s["cd"]) for s in h["skills"]]
        expected_spells = [(c["passive"]["name"].strip(), "")]
        expected_spells.extend((s["name"].strip(), s["cooldownBurn"]) for s in c["spells"])
        require(actual == expected_spells and len(c["spells"]) == 4, "技能有变 " + key)
    print(f"PC_SOURCES_OK Riot {VERSION} CN {mirror['version']} Universe {len(universe)}")


def verify_links(plan):
    def check(pair):
        key, url = pair
        expected = "image/png" if key == "icon" else "image/jpeg"
        require(request(url, "HEAD") == expected, f"参考链接异常 {url}")

    pairs = [(key, h["links"][key]) for h in plan["rows"] for key in ("icon", "portrait", "splash")]
    require(len({url for _, url in pairs}) == len(pairs), "图像链接重复")
    with concurrent.futures.ThreadPoolExecutor(5) as pool:
        list(pool.map(check, pairs))
    print(f"REFERENCE_HEADERS_OK {len(pairs)}")


def publish(plan, directory):
    """Build a local reference page and spreadsheet-friendly CSVs without overwriting user notes."""
    d = directory.resolve()
    require(ROOT != d and ROOT not in d.parents, "请选择工程外的空目录")
    d.mkdir(exist_ok=True, parents=True)
    require(not any(d.iterdir()), "导出目录已有文件")
    text = json.dumps(plan, ensure_ascii=False, separators=(",", ":")).replace("<", "\\u003c")
    template = TEMPLATE.read_text(encoding="utf-8")
    require(template.count("__ROSTER_JSON__") == 1, "阅读页数据入口无效")
    (d / "符文大陆英雄名册.html").write_text(template.replace("__ROSTER_JSON__", text), encoding="utf-8")
    (d / "数据.json").write_text(text, encoding="utf-8")
    with (d / "全英雄交接.csv").open("x", encoding="utf-8-sig", newline="") as stream:
        writer = csv.writer(stream)
        writer.writerow([*ATTRS, "区域", "相遇地点", "分支", "事件标题", "官网", "数据", "Wiki检索", "头像", "竖图", "原画"])
        for h in plan["rows"]:
            writer.writerow([*[h[k] for k in NAMES], h["realm"], h["site"], h["branch"], h["story"],
                             *[h["links"][k] for k in ("page", "data", "wiki", "icon", "portrait", "splash")]])
    for name, output in (("champion_routes", "事件线.csv"), ("champion_reference", "端游原值.csv")):
        content = (MATCH / (name + ".csv")).read_text(encoding="utf-8-sig")
        (d / output).write_text(content, encoding="utf-8-sig")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, help="导出名册到工程外空目录")
    parser.add_argument("--verify-sources", action="store_true", help="联网比对官方文本数据")
    parser.add_argument("--verify-links", action="store_true", help="HEAD 核验参考链接，不保存图片")
    args = parser.parse_args()
    plan = compile_plan()
    if args.verify_sources:
        verify_sources(plan)
    if args.verify_links:
        verify_links(plan)
    if args.out:
        publish(plan, args.out)
    print(f"CHAMPION_PLAN_OK {VERSION} heroes={len(plan['rows'])} routes={len(plan['routes'])} "
          f"sites={len(set(r['loc'] for r in plan['rows']))} branches={len(set(r['role'] for r in plan['rows']))}")


if __name__ == "__main__":
    main()
