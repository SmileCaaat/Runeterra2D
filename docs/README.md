# 城邦旅团文档入口

接手时先读[游戏回顾与下一阶段](project-status.md)。第一次上路可以按 R 读[招募与护送](adventure/company.md)，也可以按 B 照着[运单与使团](adventure/caravan.md)做一笔生意。

当前项目名称为《符文大陆：城邦旅团》。早期资料中的「宝石之心」、Gemheart 和 Runeterra2D 都指向这段开发历史。

## 现在用哪些文档

| 要解决的问题 | 入口 |
| --- | --- |
| 项目最初想验证什么 | [2026 年 7 月第一阶段任务书原文](history/gemheart-first-mvp.md) |
| 如何运行，后续开发按什么规则 | [项目首页](../README.md)、[工程规则](../AGENTS.md)、[版本管理](version-control.md) |
| 大地图、进城和往返 | [从一封驿信开始](adventure/campaign.md)、[地区与地名表](adventure/gazetteer.md) |
| 雇员、进货、商站与跨地区议事 | [旅团经营和商路](adventure/caravan.md)、[首次试玩](../tools/community/PLAYTEST.md) |
| 招募、人数上限、编队与 16 处求援 | [旅团成长与营职](adventure/company.md) |
| 调音与实机录制 | [声音说明](../tools/journey_audio/README.md)、[首日录像](../tools/journey_capture/README.md) |
| 需要准备哪些 NPC、英雄、野怪与配套资源 | [资源配对与验收](assets/production.md) |
| 资料过期时修改哪里 | [维护清单和校验办法](maintenance.md) |
| 多人、下线后结算与存档 | [共享世界](adventure/community.md)、[社区服运行说明](../tools/community/README.md) |
| 修改地形、模型与手记 | [大陆美术与烘焙](../tools/journey_art/README.md) |
| 视角、场地与操作 | [HD-2D 训练场和镜头](stages/stage-art-contract.md)、[手动接管](combat/manual-takeover.md) |
| 自走行为和觉醒演出 | [决策与测试](combat/auto-combat.md)、[立绘、语音与开关](combat/awakening-presentation.md) |
| 设计与接入英雄 | [战斗总览](combat/README.md)、[设计规则](combat/hero-design-rules.md)、[运行时模板](combat/hero-runtime-template.md)、[盖伦](combat/heroes/garen.md)、[瑞兹](combat/heroes/ryze.md) |
| 修改数据和验证公式 | [数据工作流](../data/README.md)、[源表契约](combat/data-contracts.md)、[公式索引](combat/formula-reference.md) |
| 美术资源与表现 | [3D 角色管线](combat/3d-character-presentation.md)、[命中特效](combat/vfx/hit-impact-system.md)、[头像同步](assets/communitydragon-sync.md) |

## 如何处理遗留资料

| 资料 | 如何使用 |
| --- | --- |
| [最早任务书](history/gemheart-first-mvp.md) | 保留三层场景往返、自动战斗、场景职责。纯 2D、火柴人与禁用技能是当时的原型限制 |
| [八月硬编码审计](combat/hardcoding-audit.md)、[字段审计](combat/champion-data-contract-audit.md) | 追查当时的字段来源与缺口。当前状态请核对源表、构建器、英雄档案和回归 |
| [九月交接](../docs-design/cursor-handoff.md) | 追查资产和历史操作，文内的「立即接手」仅指当日。今天的工作顺序见[工程回顾](project-status.md) |
| [旧版贴图场地规范](stages/training-ground-image-generation-spec.md) | 作来源备查，现有山谷由 3D 场景和地面材质构成 |
| [原漫画分镜方案](../docs-design/AwakeningCutIn%20系统设计方案（16_9%20动态漫画分镜版）.md) | 保留中央战斗安全区、批次和首条语音意图。当前按[侧边分镜](combat/awakening-presentation.md)验收 |

## 九月资料包

`imported/` 和 `skills/` 保存 2026-09-06 当时的副本。[归档清单](archive-manifest.json)记录来源和副本校验值。归档中的 README 和交接副本一度混入后来迁移 3D 的说明，现已按建档提交 `9e7e1f6b` 和清单校验值还原。迁移后的技术说明见[当前角色管线](combat/3d-character-presentation.md)。旧副本中的相对链接与路径按原文保留。维护时更新表格上方列出的源文件，避免用历史副本覆盖现行文档。另做新快照时单独注明日期和校验值。

- 项目副本有 [README](imported/README.md) 和 [数据工作流](imported/data/README.md)。插件参考有 [Godot AI MCP](imported/addons/godot_ai/README.md) 与 [VFX Library](imported/assets/GODOT-VFX-LIBRARY/README.md)。
- 当时的工具说明有 [godot-ui](skills/godot-ui/SKILL.md)、[gemheart-hero-workflow](skills/gemheart-hero-workflow/SKILL.md) 与 [openai-docs](skills/openai-docs/SKILL.md)。运行游戏无需安装这些说明文件。
