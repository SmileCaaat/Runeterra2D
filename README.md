# 符文大陆：城邦旅团

在《符文大陆：城邦旅团》里，玩家带一支没有领地的旅团上路。大地图会持续推进。今天留在村里的几袋面粉，可能会随商队进城，变成明天另一支旅团接到的委托。

**F5 从[大地图](scenes/adventure/world_map.tscn)出发。** 右键行军，左键查看，滚轮缩放，拖动平移。试试先去溪谷村处理断粮，再沿桥向东北前往德玛西亚雄都。抵达后按 Enter 进城，靠近守卫开始独立战斗。战报会送你回广场，获胜后还能取走一枚城徽。Esc 离城。

- **R 招募和编队，N 看野外求援。** 从一人出发，最多 12 人同行、5 人出战、6 位营官。去溪谷村招同袍和军需官，清理浅滩，护送回村后登记扩编。详见[名册与经营方向](docs/adventure/company.md)。
- **B 翻账册，H 看使团。** 先在溪谷村分粮，买两箱当地细麻布，签往阿伯马克的运单。途中去雄都修公仓，还可以发起「桥头的两杆秤」。按 1–5 看营务、货栈、行会、使团和收支。详见[跑一趟跨区生意](docs/adventure/caravan.md)。
- M 查看全境，Tab 切换势力，J 看纪事，C 选领队和绣团旗，F 找回旅团。Esc 依次收起面板、打开手记。手记支持保存、继续、换外观、联机和离线安排。
- 默认本地运行。联机世界共用大地图、63 个聚落的库存、治安、18 条商路的双边关系和地方事件。P 查看同行者，点击队名跟随。可用玩家电脑开局域网主机，也可单独运行[无画面社区服](tools/community/README.md)。现阶段限可信网络，进城、试炼与野外战斗在本机运行，接应的回程由主机结算。
- 11 个地区、63 个地点与 7 条航道均可寻路。雄都有可走动的广场，其他地点可查看见闻、贸易、接信和处理事件。详见[玩法与操作](docs/adventure/campaign.md)、[地区与地名](docs/adventure/gazetteer.md)、[多人运行规则](docs/adventure/community.md)。

- **F10 调整声音。** 大地图、营地、城镇、战斗和战报有各自的配乐。界面、环境、战斗和觉醒语音可以分开调节。查看[曲目和音量](tools/journey_audio/README.md)或[录制一段实机](tools/journey_capture/README.md)。

## 战斗与训练

战斗采用 Godot 4.7 横版 3D 舞台。项目里说的 HD-2D 指带纵深的斜侧视构图。训练场采用透视跟随镜头、三维山谷和 64 × 28 米的可走地面。移动与命中按世界 X/Z 坐标计算。

当前训练原型包含 Rogue Admiral Garen 与 Rune Mage Ryze 两名英雄，以及可配置的友方/敌方木桩和中立迅捷蟹。英雄和训练单位本体使用带骨骼动画的 GLB 状态机。技能、命中与场景特效仍按需要使用独立的 SpriteFrames、粒子和音效。战斗数值由 CSV 配置并构建为类型化数据库。

训练场 HUD 展示当前英雄的生命/资源、Q/W/E/R/T 技能图标与实时冷却，并提供编队和战斗统计调试面板。英雄 HUD 头像由 CommunityDragon 开发期同步到本地资源。这些资源在运行时从本地读取。同步来源、锁文件和使用方法见 [CommunityDragon 资源同步](docs/assets/communitydragon-sync.md)。本项目仍是持续验证中的学习原型，不代表最终美术或平衡版本。

## 设计方向

[最初任务书](docs/history/gemheart-first-mvp.md)把战略地图、地点探索、独立自走战斗和战后返回连成一次冒险。现在可以往返完整流程。[游戏回顾与下一阶段](docs/project-status.md)列出已有能力、遗留问题和下一轮验收顺序。按[资料索引](docs/README.md)区分当前规则和历史方案。准备人物、美术和音频先看[资源配对清单](docs/assets/production.md)。

- 参考成熟 MOBA 的英雄属性、技能、Buff 和公式语义。
- 使用 DNF 式横版动作的攻击帧、取消窗口、hitstop、hitstun、削韧、击退和纵深规则。
- 优先实现或简化参考英雄原本的身份机制，再考虑原创扩展。
- 所有参考数据、换算和项目自有公式保持可追溯。

详细规则见 [战斗规则文档](docs/combat/README.md)。

角色 3D 表现、状态机映射、Toon 光照、阵营识别和剩余 2D VFX 边界见 [3D 角色表现管线](docs/combat/3d-character-presentation.md)。

## 初次运行

本项目使用 Git LFS 保存大型图片、音频和 3D 模型资产（包括 `.glb` 和大陆的 `.res`）。克隆后先安装 Git LFS 并拉取资源，再生成战斗数据库。首次无缓存导入使用恢复模式，运行游戏时照常启动。

```powershell
git lfs install
git lfs pull
git submodule update --init --recursive
Godot_v4.7-stable_win64_console.exe --headless --path . --recovery-mode --import
Godot_v4.7-stable_win64_console.exe --headless --path . --script res://scripts/tools/build_combat_database.gd
```

随后使用 Godot 4.7 打开 `project.godot`，运行主场景即可。要单独验收已提交的版本，按[干净检出说明](docs/version-control.md)运行 `tools/verify_checkout.py`。

## 邀请局域网同伴试玩

[Windows 试玩包用法](tools/community/PLAYTEST.md)和[社区服说明](tools/community/README.md)分别面向旅团玩家与房主。要在本地生成试玩包，安装 Godot 4.7 的导出模板并按前文生成数据库后运行下列命令。输出位置请选工程外的新目录。`$godot` 是 Godot 4.7 控制台程序路径。

第一条命令生成正常开局和联机用的玩家包。第二条可选，生成[满编试玩包](tools/journey_capture/GUILD.md)，在独立的本地存档目录从掘沃堡和 12 人巡境行会开局。按 R 看编队，按 N 可试「旧堡旌旗」。

```powershell
python -B -X utf8 tools/community/build_client.py "$env:TEMP/Player-Windows" --godot "$godot"
python -B -X utf8 tools/community/build_client.py "$env:TEMP/Guild-Windows" --godot "$godot" --guild-tour
```

构建工具在临时目录按游戏依赖收集资源，移除编辑器插件和 MCP 自动加载项，保留运行所需的特效资源、图集元数据与舞台配置。导出后从 `Expedition.pck` 重新载入地图、名册、账册、求援战场、战报、城镇、试炼与训练场，核对新旧音频、头像与特效图集。玩家与房主请同时升级到协议 7，存档升级详见[多人运行规则](docs/adventure/community.md)。试玩版与编辑器使用独立存档和联机凭据。若要让用户继承同一旅团，后续试玩保持相同的客户端、系统账号和主机地址。

## 单独调试战斗

在大地图按 T，或用 F6 运行 [DNF_Style_Prototype.tscn](DNF_Style_Prototype.tscn)。在训练场按 Esc 返回大地图。训练时默认由 AI 操作盖伦。在右上「训练编队」中加入瑞兹，用 F1–F5、Tab 或点击槽位切换焦点。方向键移动、X 普攻、Q/W/E/R/T 施法都会接管当前英雄。反引号切换 AUTO/MANUAL，切换英雄后旧英雄恢复 AI。瑞兹 R 沿上次输入的方向折跃。详见[手动接管](docs/combat/manual-takeover.md)。

右上「视图辅助」可以调整俯角、侧偏和缩放，打开单位标签或 1 米地面网格。还可以选择觉醒演出频率、独立关闭语音。默认使用精简模式。见[觉醒立绘与语音](docs/combat/awakening-presentation.md)和[自走决策](docs/combat/auto-combat.md)。详见[山谷训练场与镜头](docs/stages/stage-art-contract.md)。[工程现状与下一阶段](docs/project-status.md)区分了可玩的训练功能、待处理问题和对局建议。

这是非商业学习原型，仍在持续验证角色、战斗配表和资产生产工作流。项目与 Riot Games、腾讯、Neople 或 Nexon 没有关联。第三方名称、商标和参考内容归各自权利人所有。
