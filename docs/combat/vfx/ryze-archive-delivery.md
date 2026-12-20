# 瑞兹技能演出与试玩包

在 Godot 中打开任一场景，按 F6 单独运行。空格开始预览，R 引导期间再按一次可以中断。

| 场景 | 进入战斗后的职责 |
| --- | --- |
| [普攻](../../../scenes/vfx/ryze_replicas/basic_attack_preview.tscn) | 法球、尾迹和命中 |
| [Q](../../../scenes/vfx/ryze_replicas/q_preview.tscn) | 法球、尾迹和命中，跟随实战弹道 |
| [W](../../../scenes/vfx/ryze_replicas/w_preview.tscn) | 牢笼按出手事件和定身持续时间播放 |
| [E](../../../scenes/vfx/ryze_replicas/e_preview.tscn) | 每次真实弹射都有飞行、命中与计时标记 |
| [R](../../../scenes/vfx/ryze_replicas/r_preview.tscn) | 引导叠加 `Start_Ally` 与 `End_Ally`。保留原有落地动作和闪电 |

[角色脚本](../../../scripts/characters/ryze_actor.gd)移除预览相机、地面、灯光和环境，再传入演出位置与时长。[技能控制器](../../../scripts/characters/ryze_skill_controller.gd)裁决目标、碰撞、伤害、禁锢、弹射和传送。R 的引导时间来自战斗库。出手和朝向的差异见[英雄档案](../heroes/ryze.md)。

## 交付范围

工程中从 `hero-archive` 迁入的是预览脚本、发射器、着色器、衍生 PNG 和网格 JSON。无需原始 `.bin`、`.tex` 或 `.scb`。技能序列帧仍有用途，复核脚本和模板依赖后再精简。

[客户端打包脚本](../../../tools/community/build_client.py)保留纹理、`spritesheet.json` 和网格所需的 `positions`、每张面的 `uvs` 与 `indices`，省略可能包含本机路径的原网格名。导出后用[包内检查](../../../tools/community/check_client.gd)确认能创建角色，并运行[图集](../../../tests/verify_ryze_asset_library.gd)与[引导生命周期](../../../tests/verify_ryze_channel_lifecycle.gd)回归。美术来源及可用范围独立记录在[资源配对](../../assets/production.md)。
