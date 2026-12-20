# 程序化命中特效系统

## 目标与桥接方式

项目使用 3D 横版战斗空间，但程序化命中层使用 `GPUParticles2D`。系统在透明 `SubViewport` 中组合 2D 特效，再以 `ViewportTexture` 绑定到命中点的 `Sprite3D`，从而兼容 3D 摄像机、纵深移动和世界坐标命中点。

物理命中的黄色普通或暴击序列帧作为主体轮廓保留，程序化层只负责补充瞬时亮度、方向、冲击范围和残留，不替代伤害、硬直、音频或序列帧逻辑。

## 层级

- `Flash`：运行时生成软边径向纹理，快速放大并衰减。
- `Burst`：360 度短寿命能量爆散。
- `Sparks`：围绕攻击方向窄角度高速飞散的条形碎光。
- `Shockwave`：`CanvasItem` 直接绘制双圆环，不依赖贴图。
- `Dust`：低速、受重力影响的软边残留。
- `Debris`：运行时生成方形纹理，模拟短促碎片。

软圆、条形火花和碎片纹理均由 `Image` 与 `ImageTexture` 在首次使用时生成并缓存。颜色使用 `GradientTexture1D`，缩放生命周期使用 `CurveTexture`。

## 对象池

全场共享一个 `HitImpactPool3D`，固定 8 个槽位。每个槽位持有一个 `256×256` 透明 `SubViewport`、一套多层 `GPUParticles2D` 和一个 `Sprite3D`。命中时循环复用槽位并调用 `restart()`，不创建临时粒子节点。空闲槽位使用 `UPDATE_DISABLED`，只在效果生命周期内更新 Viewport。

## 命中时怎样选表现

[入口](../../../scripts/vfx/hit_spark_particles.gd)根据 [映射表](../../../assets/vfx/hit/hit_impact_system.tres)选用粒子。这张表处理实际传入的命中 ID。部分技能还有自己的独立演出。每个粒子的持续时间只影响画面。

| 命中 ID 或条件 | 表现 | 持续秒数 |
| --- | --- | ---: |
| `ryze_basic_hit`、`ryze_q_hit`、`ryze_w_hit`、`ryze_e_hit`、`ryze_r_landing_hit` | `arcane` | 0.32 |
| 其余实际暴击 | `critical` | 0.38 |
| `basic_melee`、`ocean_hit` | `slash` | 0.22 |
| `breaker_hit` | `heavy` | 0.44 |
| `judgment_hit` | `true_damage` | 0.34 |
| `ghostship_hit` | `magic` | 0.58 |
| 其他未映射的普通命中 | `normal` | 0.26 |

瑞兹系列命中优先使用奥术层，不附带黄色物理序列。其他命中先判断暴击，再查表。`elemental` 和 `anchor` 仍在[效果库](../../../assets/vfx/hit/profiles/)里，当前表中没有指向它们的 ID。[对象池配置](../../../scripts/vfx/hit_impact_system_config.gd)给出槽位和视口默认值，[对象池实现](../../../scripts/vfx/hit_impact_pool_3d.gd)负责复用。改动后运行[命中序列回归](../../../tests/verify_hit_sequence_vfx.gd)并核对同屏多目标。资源需求中的 FX05 指这套已有表现。
