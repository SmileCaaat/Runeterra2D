# 城邦旅团战斗规则

本目录定义“参考外部英雄并将其转化为 DNF 式 3D 横版动作角色”时的项目规则。它解释设计意图、来源和配表契约；`data/source/*.csv` 是运行时数值的唯一事实源，`data/generated/combat_database.tres` 只是构建产物。

## 文档入口

- [项目最初的三层场景设计](../history/gemheart-first-mvp.md)与[当前可玩范围](../project-status.md)。
- [城门试炼](../../scenes/adventure/duel.tscn)和[独立训练](../../DNF_Style_Prototype.tscn)都继承[战斗舞台](../../scenes/world/combat_arena.tscn)。参战者、胜负和返回地点见[旅程约定](../adventure/campaign.md)。
- [实时自走](auto-combat.md)解释职业评分、英雄技能选择、转火和走位。
- [觉醒立绘与语音](awakening-presentation.md)记录精简模式、多人同开与美术接入。
- [训练场与镜头](../stages/stage-art-contract.md)涵盖世界坐标、场地边界、调试网格与镜头跟随。

- [手动接管](manual-takeover.md)：控制权、HUD 焦点、公共英雄适配接口、键位及回归验收范围。
- [英雄运行时模板](hero-runtime-template.md)说明 Actor、SkillController、ModelAnimator 和 AIKit 的边界与回归顺序。
- [3D 本体](3d-character-presentation.md)、[命中特效](vfx/hit-impact-system.md)、[瑞兹演出](vfx/ryze-archive-delivery.md)与[候选资源](../assets/production.md)分开验收。

- [英雄参考与改编原则](hero-design-rules.md)：保留核心机制、明确简化和记录本地改编的设计方针，以及来源、审计和验收流程。
- [公式与来源索引](formula-reference.md)：当前已实现公式、项目自定义公式、未实现语义和 Wiki 网址。
- [战斗配表契约](data-contracts.md)：20 张数据库源表的边界、引用、单位、生命周期和独立场地表的读取方式。
- [Garen 参考档案](heroes/garen.md)：当前 Garen 与参考英雄之间的逐技能映射、差异和待补项。
- [Ryze 参考档案](heroes/ryze.md)：瑞兹的唯一档案，含来源、锁定决策、动作契约和视觉验收。
- [Combat Data 工作流](../../data/README.md)：数据库构建、生成和自动测试命令。

## 权威性和同步规则

发生冲突时按以下顺序判断：

1. 用户对当前任务的明确要求。
2. `docs/combat/` 中的项目设计与数据契约。
3. `data/source/*.csv` 中的当前运行时配置。
4. 类型化 Resource 与公式实现代码。
5. 场景或 Inspector 中仅用于表现与编辑器预览的配置。

CSV 和代码必须一致。文档中的示例值不能覆盖 CSV；运行时缺失 Gameplay 数据必须报错并停止受影响行为，不能从 Inspector 静默取平衡数值。

每次新增英雄、改变公式语义或改变表结构时，必须同步更新相应英雄档案、公式索引、配表契约和自动测试。结构性改动还必须递增 `schema.version`。
