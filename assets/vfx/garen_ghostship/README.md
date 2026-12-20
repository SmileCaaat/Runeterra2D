# 盖伦 T：幽灵船表现

当前飞行使用 [技能表](../../../data/source/skills.csv) 的 `garen_seven_seas.travel_duration`，实战与预览均为 **1.6875 秒**。施法时锁定地面落点，沿途采样同阵营英雄。船体运动、处决反馈与伤害各有自己的时序。[英雄档案](../../../docs/combat/heroes/garen.md)记录规则及原始设计参考。

## 自己编辑运动

1. 打开 `garen_ghostship_vfx.tscn`，选择 `AnimationPlayer`，选 `flight` 动画。
2. `Motion:position` 的 Y 控制出地和高度；`Motion:rotation` 的 X 控制船头俯仰。
3. 根节点 `flight_progress` 控制沿起点到目标的前进比例，0 起点、1 终点。后半段更快推进产生冲锋感。
4. 动画长度保留 1 秒；代码按实际技能的航行时间调整播放速度。不要在动画里改变根节点的世界坐标和朝向。
5. 打开 `ghostship_preview.tscn`，按 F6 循环预览。R 重播，Space 暂停/继续。

出发点 = 锁定目标 - 来船方向 × `charge_distance`（默认 12 世界单位）。近距离施放也有完整冲锋路程。`charge_distance` 在场景根节点 Inspector 调整，只是表现参数；既有伤害落点、航行时长和友军增益判定仍由技能控制器负责。

运动：船藏在水下 → 船头上扬跃出 → 拍回水面（第二次水花）→ 浮力回弹 → 保持水线高度加速航行 → 撞击解体 → 碎片缓慢散开并下沉 → 后段溶解。前段短跳最高约 0.9 世界单位，落水下压至 -0.28 后回弹；航行起伏约 ±0.13，侧摇约 ±4.5 度，俯仰和偏航错相变化，均可在 AnimationPlayer 的 Motion 轨道编辑。撞击由技能控制器触发，船体拆成 12 个紧凑顶点分组；水花先播放，水雾延后 0.08 秒。残骸约 2.25 秒沉入水下，溶解延迟到 0.95 秒开始，2.6 秒后回收整段特效。

## 水与幽灵粒子

使用瑞兹实现中的相机朝向粒子、随机旋转、寿命颜色和尺寸曲线思路。水幕用真实透明贴图，水雾复用 Starter_Vfx 的软烟雾纹理，水滴复用瑞兹 softglow。没有大块实体条带拖尾。

`garen_ghostship_vfx.gd::_configure` 调整数量、初速度、透明度、寿命和尺寸曲线；调整这些参数只影响表现。粒子以世界坐标保留航行路径，结束后停止发射并随寿命淡出。地面波纹使用柔边、破碎亮度与轻微半径扰动。

## 新纹理与显存

- `textures/water_fan_generated.png`：实际使用的扇形水幕，ImageGen 生成并保留真实 alpha。
- `textures/water_splash_generated.png`：第一轮圆形水花候选，保留源文件，目前不加载进技能。
- 源图不缩小，导入 `process/size_limit=512`。QuadMesh 使用世界单位尺寸，不依赖贴图像素宽高，因此缩小导入不会改变特效大小或位置。
- 原船模型、旧序列帧资产保留。技能表现完全用模型，不播放旧序列帧。

### 扇形水幕生成提示词

Game VFX texture, isolated single WATER SPLASH FAN on genuine transparent RGBA background. One asymmetric tall tapered water sheet rising upward from a narrow base at bottom center, spreading sideways into three curved torn spray fingers at top, like a single crest thrown sideways by the bow of a crashing ship. Side-on flat view, not a round splash, not a ring, not a ball, not a cloud. White and very pale cyan painted foam, translucent middle, feathered dissolving edges, just a few droplets. Fluid elongated irregular shape, soft airy alpha. No ground, no water surface, no ship, no text, no background, generous transparent padding. High quality stylized MOBA particle texture readable at 256px.

## 逐帧输出

在工程根目录运行，使用带渲染的控制台版。预览会覆盖当前用户目录中的同名帧，需要留档时先复制旧图。

运行 Godot：

```powershell
Godot_v4.7-stable_win64_console.exe --path . --resolution 1100x650 --rendering-method gl_compatibility res://assets/vfx/garen_ghostship/ghostship_preview.tscn -- --capture
```

输出 8 张关键时刻 PNG 到 `%APPDATA%/Godot/app_userdata/RUN2D/ghostship_frames`。仅使用独立预览场景的摄像机，不修改训练场摄像机。一次完整航行播放后自动退出。

## 验证

[演出测试](../../../tests/verify_garen_ghostship_presentation.gd)向模型传 1.35 秒的独立样例验证归一化轨道。[音频](../../../tests/verify_garen_audio_workflow.gd)和[技能](../../../tests/verify_garen_skill_rules.gd)才检查游戏内使用的 1.6875 秒。

- `tests/verify_garen_ghostship_presentation.gd`：纹理限制、可编辑轨道、地下起步、出地、软粒子曲线、锁定落点、12 块碎片、完整回收。
- `tests/verify_garen_skill_rules.gd`：技能规则、范围命中与表现接线。
- `tests/verify_combat_workflow.gd`：整个战斗流程回归。
- 视觉确认：预览逐帧输出、训练场真实技能航行与撞击截图。最终画面取舍仍由实际试玩确认。

## 船尾螺旋烟雾

`Trail/SpiralSmoke` 直接复用瑞兹 Q 的 `lol_mesh_emitter.gd`、`ryze_base_q_mis_ring.json` 和 `ryze_base_q_mis_ring.png`。按船尾尺寸放大，18 次/秒发射，每段 0.65 秒，旋转、扩散、渐变淡出。粒子保留出生位置，撞击停止发射，已有烟环自然消散。`_spiral_spec()` 可调整颜色、尺寸、旋转速度和寿命。

## 柔和浮力曲线

Motion 的高度、俯仰、侧摇和偏航分开使用贝塞尔轨道；每个转折的切线连续，波峰/波谷采用水平切线。航行的摇摆周期加长，各轴错相，不再密集往返。前进比例使用连续二次加速曲线。落水水花在归一化动画 0.37 秒触发，不受前进比例曲线影响；撞击保留当时的高度和角度，让沉船动作连续衔接。可以在 AnimationPlayer 的曲线编辑器拖动手柄修改。

## 80% 播放速度与水线

全段播放速度为原来的 80%（总时长 ×1.25）。CombatDatabase 航行时间由 1.35 改为 1.6875 秒，撞击时点同步；粒子、烟环旋转及寿命、残骸下沉和材质流动也同步放慢。航行 Motion 曲线整体下降 0.42 世界单位，水线渐隐范围缩至 -0.06～0.08，船体更贴地，保留起伏与沉没遮罩。
