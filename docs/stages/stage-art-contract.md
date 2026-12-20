# 山谷训练场与横版 3D 取景

本工程里所说的 HD-2D 指保留横版主轴、允许纵深走位的斜侧视 3D。角色和环境都用真实网格。画面里的技能序列帧、粒子、状态图标与 HUD 继续保留。

## 在 Godot 里试镜头

从[大地图](../../scenes/adventure/world_map.tscn)按 T，或用 F6 运行[训练场](../../DNF_Style_Prototype.tscn)。城门试炼和训练场共用[战斗舞台](../../scenes/world/combat_arena.tscn)，各自装配参战者和 HUD。默认盖伦自动行动，右上「训练编队」可勾选蓝方瑞兹、红方英雄或切换木桩与迅捷蟹。用 F1–F5、Tab 或点击头像切换焦点。浅蓝脚环和头顶指示标跟随当前英雄，AUTO 状态也会显示。低透明度的阵营环分别用青蓝、暖红和黄色。

右上「视图辅助」可以边打边调，俯角和侧偏支持 0.1° 步进。调整仅在本局有效，点击「还原镜头」回到初始构图。要固定取景，请在场景里保存相机位置和角度，让光轴经过 `Markers/CameraFocus`，再跑场景回归。

| 参数 | 初始值 | 可调范围 | 观察重点 |
| --- | --- | --- | --- |
| 俯角 | 22° | 12° 到 32° | 降低更接近横视，抬高更容易分辨前后站位 |
| 侧偏 | −25° | −40° 到 40° | 0° 时世界 X 轴在屏幕上水平，负值时向右走会略微向上 |
| 缩放 | 100% | 80% 到 120% | 使用垂直 FOV 调节，100% 对应 24° |
| 单位标签 | 关 | 开关 | 显示角色 AI 和木桩信息，不改目标状态 |
| 1 米地面网格 | 关 | 开关 | 世界坐标估距，只作参照，不代表技能的命中形状 |

## 坐标和边界

- X 向右，+Z 向前景，Y 向上。移动和攻击意图保留世界坐标，视角不旋转方向键输入。朝向、动作门、命中时序、碰撞体、半径及纵深容差沿用英雄规则。
- [场地配置](../../data/source/stage_layout_profiles.csv) 保留四档旧配置，当前战斗使用 `open_training`，长度 64 米、纵深 28 米，边界 X ±32、Z ±14。旧表中的背景比例和像素列供历史美术流程使用。
- `World/Ground/GroundMesh` 是 64×0.5×28 米的 BoxMesh，顶面 Y=0，与 `GroundCollision` 重合。四周保留四个 `stage_bound`，地面之外的景观无碰撞。不要用整座城邦的 AABB 求可走区域。
- [AI 档案](../../data/source/ai_profiles.csv) 中本场英雄中心的范围为 X ±31.4、Z ±13.4。瑞兹还会与地板 AABB 内缩 `ryze.arena.ground_inset` 后的范围取交集。手动 R 仍按方向移动 8 米，落点在边缘截断。修改范围须同步场地表、场景地面和边墙、对应档案，再重建数据库。只换镜头时不动这些表。
- `CombatTargetQuery` 在 X/Z 上计算距离、弧形和弹道首命中。画面中人物肩部或武器重叠不保证命中。排查时先开网格核对脚点，再看技能类型、有效帧、目标关系与碰撞规则。

## 场景和渲染分工

- [共享战斗舞台](../../scripts/stages/combat_arena.gd)移动 CameraRig，按焦点的 X/Z 平滑跟随。人物起跳、击飞和模型动画不改变镜头高度。切换远处英雄或折跃时先将新焦点带入安全范围，再平滑收拢。友军列表清空后回到中场。计时器可能在本帧常规处理之后完成折跃，出画前应同步脚环和代理相机，避免一帧错位。
- CameraRig/DNFCamera 与 CombatAudioListener 在场景中预设。以 1920×1080 整窗运行，保持 `KEEP_HEIGHT`，战斗区域宽高比约 2.048。检查构图以实际运行窗口为准。BattleHUD 上方的 CombatCamera 共享 World3D，复制相机变换、镜头、震屏偏移。第 19 层用于聚焦英雄的指示标，打开第 20 层单位调试标签时自动隐藏指示标。战斗视口启用 4× MSAA。窗口 16:9，战场占上方 86.8%，下方 13.2% 留给独立 HUD。
- [山谷场景](../../scenes/world/sunspire_valley.tscn) 引用 [分组模型](../../assets/stages/sunspire/sunspire.glb)，在继承场景里配置山体、桥、塔楼、墙、草木的位置与材质。重新导出时保留分组名、顶点色和遮挡明暗，检查各组与 64×28 米场地对齐。
- [地面材质](../../assets/stages/sunspire/terrace.gdshader) 按米生成石路、镶边和植被过渡。[环境材质](../../assets/stages/sunspire/valley.gdshader) 读取线性顶点色，Compatibility 渲染下转换颜色。角色保持原有亮度与队伍提示，向场地投射实时阴影。地面传送圈抬高 0.02 米避免深度冲突。
- 旧的整图、前后景面片材质暂留磁盘，训练和试炼均不引用。已停用的木箱、立柱、高台、交互点连同碰撞从共享战斗舞台移除。旧图制作说明仅供归档。

[训练场控制器](../../scripts/stages/training_stage_controller.gd)负责训练编队。城门试炼有独立的出战、结束与返回流程，见[旅程](../adventure/campaign.md)。新的场地和角色请按[资源规格](../assets/production.md)优先验证尺度、脚底和遮挡。

## 验证

优先跑 `verify_stage_layout_profiles.gd`、`verify_training_stage_visuals.gd`、`verify_player_takeover_runtime.gd`、`verify_hero_ai_runtime.gd` 和 `verify_combat_workflow.gd`。在渲染窗口里复核四角和最远两名英雄的切换，以及双英雄同时施法时能否辨认脚环、落点和木桩。无头测试不能验收美术或操作手感。
