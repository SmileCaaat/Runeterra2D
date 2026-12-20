# 城邦旅团现在走到哪一步

**这次先跑两条不同的旅团路线。** 按 R 招人，N 接应，在溪谷村从一名团长做到三人旅团，清路回村后换巡路护卫。换一个开局，用 B 把两箱布运到阿伯马克，试做跨境行商。两条路都能带你扩编至 12 人。见[旅团成长](adventure/company.md)和[跨区商路](adventure/caravan.md)。

这轮最值得观察的是玩家为什么让某人留营、为什么选择绕行、另一支旅团改变了什么。下一轮可让两到三人同时从不同地区出发，在同一现场处理运单、接应和会谈。先用[现有资源与候选清单](assets/production.md)验证组合，再增加一套真正不同的战斗职能。

## 找到的原始设计

[《宝石之心：城邦旅团》第一阶段任务书](history/gemheart-first-mvp.md)来自 2026 年 7 月项目早期会话。作者写下的定位是「纯 2D 小社区异步竞技自走战术 RPG」，并明确把三层场景完整往返列为第一阶段最高优先级。8 月 23 日的仓库基线 `5ca1cec7` 记录了战斗工程，随后 `ecd74c27` 将项目命名为《符文大陆：城邦旅团》。最早任务书与后来的战斗资料反映了不同阶段的取舍。

早期原型用 2D 火柴人压低验证成本。今天沿用旅团视角、独立遭遇、自动战斗和返回关系。战斗采用 **HD-2D 横版纵深**，延续[英雄设计规则](combat/hero-design-rules.md)。后续方向加入常驻世界、无地旅团与异步托管。多人战斗和竞技仍待设计。

## 现在能玩什么

| 层次 | 已经连通的体验 | 当前边界 |
| --- | --- | --- |
| [战略地图](adventure/campaign.md) | F5 从德玛西亚出发。右键行军，M 看全境，左键读消息，J 追踪后续。市场、商队、巡骑、劫掠队和各地事件共同推进 | [11 个地区、63 个地点](adventure/gazetteer.md)及 7 条航道。地名有出处标注，地形、聚落和事件均为玩法改编 |
| [旅团](adventure/company.md) | C 选领队、换旗。R 找 15 位候选、编前后排、任职和登记主业。从 1 人到 12 人，最高派 5 人，6 个营职。P 看在线旅团 | 14 位原创伙伴有独立头像，暂借两套战斗模板。城徽是个人纪念物，未做装备和角色属性养成 |
| 野外接应 | N 读 16 处求援。出战、分粮绕行或离开。完成后回镇结算 | 个人 HD-2D 战斗，主机只复核旅程。战场共用林地，当前含河蟹、重剑卫和符文术士 |
| [旅途声音](../tools/journey_audio/README.md) | F10 调整六项音量。曲目随场景切换，开合手记续播，觉醒期间配乐让位 | 音量在本机保存。服务器只处理世界数据。可用[录制脚本](../tools/journey_capture/README.md)回放首日 |
| [经营](adventure/caravan.md) | B 翻账，三选二雇随员、扩驮车、添炊具、设一处商站。六类货品有产地、进价、库存和利润 | 随员服务按路程或货量消耗，未接入战斗。运单有时限，驿信与运单各可持一张 |
| 关系与接力 | 对 11 个地方行会分别积累信任。18 条双边商路影响收购和通行。地方响应衍生出真实使团，H 查看筹备与议事 | 36 种议事结局会改变经济和关系。尚无领土易手、玩家建国、外交条约编辑或战争模拟 |
| 地点探索 | 抵达德玛西亚雄都按 Enter。广场可走动、找守卫试剑、领取一次宝箱和离城 | 目前只开放这座广场。其他地点在大地图处理事务 |
| 独立试炼 | 两位领队可交换出场。战报只结算一次。胜利返回接触位置，败北或同归于尽返回安全位置，离开后大地图接着走 | 当前为个人试炼。训练阵容和训练目标留在独立场景 |
| [共享大陆](adventure/community.md) | 局域网房主或[独立社区服](../tools/community/README.md)推进。当其他人进城、战斗、离线时仍可赶路和处理事件 | 可同时接入 32 支旅团。离线可以扎营、走完路线或送完驿信。关服期间世界停走。当前只供可信网络内测 |

## 单独调试战斗

1. 用大地图的 T，或在 Godot 4.7 里按 F6 运行[训练场](../DNF_Style_Prototype.tscn)。盖伦默认自动行动。右上「训练编队」勾选蓝方瑞兹、红方盖伦和瑞兹，关闭双方木桩和迅捷蟹，就能试双人队伍对抗。每阵营有五个槽位，同一阵营的每种英雄只能上阵一次。
2. 用 F1–F5 或 Tab 切换友方焦点。方向键、X 或 Q/W/E/R/T 会接管，反引号可以放回自动。切换焦点后原英雄交还 AI。脚下亮环表示焦点，控制权看 HUD 的 AUTO / MANUAL。
3. 从「视图辅助」打开 1 米网格，在同一条线上和前后错位时分别试一次普攻或方向技能。再换成选取单位的技能，观察其选敌方式。「战斗统计」可查看伤害、治疗和增益。训练场允许自由复活和调整阵容。要看正式胜负与战报，回到大地图进入雄都。
4. 「视图辅助」可调觉醒频率和语音。默认精简模式会保留场内效果，减少重复立绘与台词。详见[演出规则](combat/awakening-presentation.md)。

## 哪些已有成果可以直接复用

| 范围 | 已有实现 | 接手时优先阅读 |
| --- | --- | --- |
| 场地与取景 | 64 × 28 米的可走地面，三维山谷、透视跟随、可调取景、场地网格 | [场地与镜头](stages/stage-art-contract.md) |
| 战斗判定 | 世界 X/Z 移动、范围与线段查询、命中时序、硬直、击退、禁锢、霸体和增益 | [战斗规则](combat/README.md)、[数据构建](../data/README.md) |
| 英雄与控制 | 盖伦、瑞兹均有手动控制和 AI。木桩和迅捷蟹可用于隔离测试 | [手动接管](combat/manual-takeover.md)、[盖伦](combat/heroes/garen.md)、[瑞兹](combat/heroes/ryze.md) |
| 自走战斗 | 已登记 13 种职业模板。当前接通战士压制与战斗法师控距两套评分，英雄技能单独评估 | [自走决策与回归](combat/auto-combat.md) |
| 新英雄接入 | 按数据、模型动画、技能、手动玩法与回归、AI、队伍集成的顺序推进 | [英雄规则](combat/hero-design-rules.md)、[运行时模板](combat/hero-runtime-template.md)、[工程约定](../AGENTS.md) |

镜头改变屏幕上的远近和重叠。世界中的射程、攻击有效时点、弹道半径和控制时长仍由战斗系统决定。方向技能从脚点和朝向排查，锁定技能从合法目标与距离排查。不要用放宽纵深容差补偿透视。

## 建议的下一轮验收

1. **两名玩家接力。** 一人救济溪谷村，另一人从纪事里找到车队的目标城。观察后者能不能理解为何要去雄都、还有多久、到达后选项会改变什么。使团到阿伯马克后各自选择，检查共享结果是否只扣一人的钱、其他人能否读到回信。再试一趟无人支援或错过会期的路线。
2. **离开再回来。** 一人带着驿信选择送完信件并退出。另一人进城打一场试炼，离城后查看目的地的变化。重新加入，比较口粮、声望、投递结果、原领队和团旗。此轮重点是让玩家看懂回来后发生了什么。
3. **两趟商路。** 一支队伍先雇向导，一支队伍留银扩车。在同一地区买货，分别走通商和戒备口岸。核对成交价、运单锁价、商站折扣与时间成本，试着读出自己的利润。离线时让一张运单过期，核对货还在。
4. **多人分布。** 邀请小组分别前往不同地区，观察哪些人会等事件，哪些人总是抢到，哪些地图标注遮挡行军。再用 30 连接负载测量验证每次改动。自动测试可验证同步、消耗和唯一结算，无法替代真人判断旅途是否有趣。
5. **编队与营职。** 让同一名伙伴上场和留营各试一次。比较有无前排、军需官、斥候和医师时的路线与战后空窗。复核伤亡换人、敌阵控距和集火，再决定下一位英雄应补哪类动作。

## 遗留项和处理顺序

- **手动接管手感（留待后续）。** 当前斜侧视下，玩家反馈转向和接管显得笨重、不灵敏。先保留现有输入映射、动作门和加速规则。后续用同一段操作对照 0° 与 −25° 侧偏，分别记录按键到移动首帧、反向到转身、技能锁结束到下一次输入生效的时间，区分方向感、镜头跟随和实际输入延迟。自动回归只能验证动作能否执行，手感仍需试玩。
- **训练场与实际编队。** 训练场选英雄，野外编队选成员。多名伙伴可能暂时使用同一战斗模板。新英雄先过手动、AI 和团队验收，之后只换成员绑定，沿用现有动作门和统计。
- **战场高度。** 当前战斗按单层 X/Z 平面进行。需要坡道、高台或障碍时，再一起定义寻路、视线、弹道高度和落点规则。大地图的地形高度和道路消耗只用于行军。
- **表现与历史资料。** 瑞兹 W 和 R 已用独立的场景特效，旧节点坐标留作对照。旧贴图不参与主场景渲染。编辑器插件 [Go Build 的默认材质](../addons/go_build/go_build_material.tres)仍引用原来的地面 PNG，清盘前要先处理这条依赖。
- **装备与长期成长。** 下方装备区保留界面位置。先看一局内有没有足够多的走位、施法和换人选择，再决定是否需要影响战斗的装备成长。旅团经营已经独立运行，当前不会把账本银币换成战斗属性。
- **社区运营。** 正式公网服务还需要账号、跨设备恢复、网络防护、异地备份和长时间容量测试。个人试炼没有主机裁定的战斗记录，不能用客户端战报发放共享资源或结算竞技。

## 验证入口

[独立验收](version-control.md)会从 HEAD 新建临时检出并运行整组无头测试。下面列出常用的工作区定向检查。

初次打开先按[工程说明](../README.md)拉取 LFS 资源并构建数据库。修改对应模块后先运行下列专项，再运行全部 `tests/verify_*.gd` 与 `tests/test_scuttle_crab.gd`。真实多进程、重启和离线托管按[社区服验证步骤](adventure/community.md)运行。最后在画面中核对旅团标注、前景遮挡、镜头和多人特效。

```powershell
Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tests/verify_adventure_loop.gd
Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tests/verify_campaign_world.gd
Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tests/verify_campaign_ui.gd
Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tests/verify_community_session.gd
Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tests/verify_trade_and_pacts.gd
Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tests/verify_caravan_ledger.gd
Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tests/verify_company_roster.gd
Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tests/verify_company_career.gd
Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tests/verify_company_ui.gd
Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tests/verify_roadside.gd
Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tests/verify_field_battle.gd
Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tests/verify_journey_sound.gd
Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tests/verify_stage_layout_profiles.gd
Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tests/verify_training_stage_visuals.gd
Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tests/verify_player_takeover_runtime.gd
Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tests/verify_hero_ai_runtime.gd
Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tests/verify_hero_versus_hero.gd
Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tests/verify_realtime_ai.gd
Godot_v4.7-stable_win64_console.exe --headless --path . --script res://tests/verify_awakening_presentation.gd
```
