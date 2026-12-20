# 大陆、聚落和旅团的美术源文件

运行游戏只需仓库里的 Godot 资源。重建时从工程根目录使用 Python 3（NumPy、SciPy）、Godot 4.7 标准版及 Blender 4.5。Godot 和 Blender 直接读写本机文件。临时几何数据和可编辑的 `.blend` 保留在工程目录之外，游戏只导入 `.glb`、贴图和 `.res`。

## 只改地名或见闻

修改 [marches.json](../../data/adventure/marches.json) 的 `sites` 显示名、`gazetteer` 索引和见闻，或 `realms` 中的地区中心显示名。同步[地名表](../../docs/adventure/gazetteer.md)和会直接提到该地的剧情。保留稳定 ID 和顺序。下面的 `$godot` 指 Godot 4.7 的控制台程序。

```powershell
& $godot --headless --path . --script res://tools/journey_art/pack_terrain.gd -- --names
```

这条命令只更新 `routes.res` 中的文字。改动地点坐标、类型、地形、海路、地区划分等会被拒绝。地名表参与联机版本核对，更新后请同步构建[服务端](../community/README.md)。旧存档迁移规则见[多人运行规则](../../docs/adventure/community.md)。

## 重建地形和模型

下面是 Windows 的调用示例。先设置本机的 `$godot` 和 `$blender`。需要保留旧版时请选用新的输出目录。第一段只生成中间数据，第二段会将可运行的资源写回工程。每次地形变动都要在同一批高度数据上重建聚落和桥梁。

```powershell
$blender = 'D:/Blender 4.5/blender.exe'
$work = Join-Path $env:TEMP 'JourneyArt'
$bake = Join-Path $work 'terrain'
$out = Join-Path $work 'Source'
New-Item -ItemType Directory -Force -Path $out | Out-Null
python -X utf8 tools/journey_art/geography.py $bake
if ($LASTEXITCODE) { throw "大陆生成失败" }
```

```powershell
& $godot --headless --path . --script res://tools/journey_art/pack_terrain.gd -- $bake
if ($LASTEXITCODE) { throw "资源写入失败" }
foreach ($name in 'city','settlements','company','ship','riders','caravan','supply','camp') {
    $target = if ($name -eq 'city') { 'journey' } else { 'marches' }
    $glb = Join-Path $PWD "assets/stages/$target/$name.glb"
    & $blender -b --factory-startup --python-exit-code 2 --python tools/journey_art/build.py -- $name "$out/$name.blend" $glb $bake
    if ($LASTEXITCODE) { throw "生成失败 $name" }
}
& $godot --headless --path . --import
```

- [geography.py](geography.py) 从海岸、多岛、河流、山脊、驿路、航道和地点参数计算地形。当前大陆为 448 × 304 个世界单位，地表每单位采样两次，网格为 897 × 609。移动、区域与通航网格为 449 × 305。桥面高度包含在地面采样中。修整前景山脊不能挪动城镇或改变已经确认的行军网格。
- [pack_terrain.gd](pack_terrain.gd) 在改写资源前核对源文件、站点、航道、13 份二进制流的尺寸和校验值。缺少本次生成的 `sites.json` 或中间文件混用时，重新跑完整的第一段。输出为 [marches](../../assets/stages/marches/) 下的 `continent.res`、`routes.res`、`pine.res`、`oak.res` 与 `rock.res`。树与岩石使用 MultiMesh。独立服务端只保留裁剪过的路网。
- [build.py](build.py) 提供基础造型、顶点着色和 GLB 导出。[city.py](city.py) 生成可步行的雄都广场。[settlements.py](settlements.py) 读取同批 `sites.json`，调用 [landmarks.py](landmarks.py) 构造不同地区的屋顶、城墙、门塔、码头、神殿等轮廓。只改聚落样式时可单独重建 `settlements`。
- [units.py](units.py) 生成行军、航行、扎营和商队等棋子。可染的布料面用 `silk=True`，在构造阶段用 0.4 临时标识，导出前写入 `Silk` 的 UV.x 并恢复不透明顶点色 `Pigment`。[材质](../../assets/stages/marches/masonry.gdshader)只为设置了 `flag_color` 的实例染色。切勿给所有旅团共用的材质直接写颜色。

## 手记与图集

[旅团界面](../../scripts/ui/adventure/atlas_art.gd)和[账册](../../scripts/ui/adventure/ledger/paper.gd)使用 [7 张原始插画](../../assets/ui/expedition/)。均保留源尺寸，启用 mipmaps，导入压缩模式为 0，大小限制为 0。区域以源像素为单位，虚拟边距为零。替换时先核对图幅和绘制位置，再按[工程约定](../../AGENTS.md)校验导入后的尺寸。

| 图片 | 源尺寸 | 采样 |
| --- | --- | --- |
| `vellum.png` | 2172 × 724 | 九切片列界 0、136、2036、2172，行界 150、250、448、566 |
| `supplies.png` | 1774 × 887 | 八块 440 × 440。第一行左上角 (3,12)、(445,10)、(887,7)、(1331,0)，第二行 (3,447)、(445,447)、(887,447)、(1331,447) |
| `daybreak.png` | 2172 × 724 | 旅团封面风景按容器比例居中裁取 |
| `expedition_log.png` | 1536 × 1024 | 皮革装订的双页手记底图 |
| `western_routes.png`、`eastern_routes.png` | 各 887 × 1774 | 每张 6 行，起点 y 为 6、301、597、893、1188、1484。取高 282，宽按 442 / 146 的展示比例居中裁取。前 11 幅按地区顺序，第 12 幅用于德玛西亚乡野 |
| [caravan_goods.png](../../assets/ui/expedition/caravan_goods.png) | 1448 × 1086 RGBA | 四列三行，按 `paper.gd` 的 `GUTTERS` 顺序取区域。图案的透明空隙不等宽，避免按等分网格切图。前六格是商品，后六格对应向导、炊事官、行商、驮车、炊具和商站 |

## 账册图标原始提示词

使用内置 image_gen 从文字生成透明图集。调整或重绘后核对实际边界、透明度和小尺寸辨识度，再更新打包检查的图幅与取样坐标。

```text
Use case: stylized-concept
Asset type: one transparent inventory sprite sheet for an original bright, painterly, high-fantasy caravan RPG. Landscape format 4:3.
Arrange EXACTLY twelve fully isolated single-item icons, FOUR COLUMNS and THREE ROWS on an even invisible 4-by-3 grid. Center each icon within its own imaginary square cell. Leave clear transparent gutters all the way through between columns and rows and 12 percent empty padding in every cell. Render all icons to a similar chunky scale and visual weight. Do not let any two icons touch. No people or characters.
Top row left to right: a roll of turquoise linen fabric with a cream edge tied with cord; a folded tawny brown thick fur pelt with white tufts; a small neat stack of silvery blue steel ingots; two chunky interlocking copper cogwheels.
Middle row left to right: a tied bundle of vivid green medicinal leaves tipped with violet blossoms; a corked round glass flask full of radiant golden amber lamp oil; a brass pocket compass with blue enamel face and one red needle; a black iron cooking pot with a wooden ladle and hearty stew.
Bottom row left to right: a soft red drawstring coin purse overflowing with gold coins; a small wooden covered trader's wagon with turquoise canvas roof; a little stone camp stove with an orange flame; a tiny half-timber roadside inn with red pitched roof and golden weathervane.
Style: attractive handcrafted brushy 2.5D gouache fantasy inventory art. Warm upper-left highlights, cool shadow planes, crisp deep umber rim lines, slightly exaggerated silhouettes, distinct bright colors legible at 55 pixels, festive adventurous mood, gentle bevels, consistent three-quarter view. Transparent alpha background. No ground, ground shadows, glows outside the contours, platforms, frames, circles, borders, grid lines, slot boxes, captions, letters, text, numbers, branding or watermarks.
```

## 战斗音效

[音效脚本](cues.py)仅使用 Python 标准库。在项目根目录执行 `python tools/journey_art/cues.py` 重建 [两条短音](../../assets/audio/combat/)。这会写回项目同名 WAV。重新导入后运行 `tests/verify_garen_skill_rules.gd` 并试听。播放器、触发时机与总线仍由角色场景与控制器负责。

## 野外林地与名册

[林地生成脚本](field.py)输出[三维营盘](../../assets/stages/road/crossroads.glb)。[地面](../../assets/stages/road/wagon_trail.gdshader)与[植被](../../assets/stages/road/woodland.gdshader)在[接应战场](../../scenes/adventure/field_battle.tscn)使用。地表与布景仅负责画面，战斗仍在统一 X/Z 平面判定。16 处求援暂共用同一场地，通过光色和敌阵区分。换景时先核实前后排站位、两侧可通行范围和四周遮挡。

[同伴头像](../../assets/ui/expedition/wayfarers.png)为本项目生成的 1254 × 1254 原创图，按 4 × 4 分格，前 14 格对应 R02–R15，两格用于敌方。团长和旧日同袍直接读已有英雄头像。[绘制脚本](../../scripts/ui/adventure/company_art.gd)记录各边界和内缩。更新时遵循[工程规则](../../AGENTS.md)，不要改源图来迎合导入大小。这些头像不参与觉醒立绘裁切。

## 看哪些地方

运行 `tests/verify_company_ui.gd`、`tests/verify_field_battle.gd`、`tests/verify_caravan_ledger.gd`、`tests/verify_campaign_world.gd`、`tests/verify_campaign_ui.gd`、`tests/verify_adventure_loop.gd` 和 `tests/verify_community_session.gd`。用 F5 检查 M 全境定位、拉近后建筑与文字的遮挡、Tab 势力边界、过桥和上下船，再用 C 换团旗。检查自己和其他人的旗色独立，扎营和登船后仍能认出同一支旅团。完整多端检查见[社区服说明](../../docs/adventure/community.md)。
