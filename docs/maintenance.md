# 文档维护与交接

[工程首页](../README.md)用于开局，[资料入口](README.md)按问题找文档，[工程现状](project-status.md)区分已经能玩的功能、原始目标与待验证的取舍。按[工程规则](../AGENTS.md)修改实现，按[版本管理](version-control.md)恢复工程、检查 LFS 和构建战斗库。此页用于改动后查漏。

## 改动后一起复核的文件

| 触发改动 | 同步内容 | 验证 |
| --- | --- | --- |
| 新玩法、入口或热键 | [大地图与城镇](adventure/campaign.md)、[试玩包说明](../tools/community/PLAYTEST.md)及首页 | 从新旅程进城、试炼、训练再返回，核对可用键位与手记 |
| 旅团、经济、外交和事件 | [账册与使团](adventure/caravan.md)、[材料需求](assets/production.md)和试玩包说明 | 买货、签单、运送、同价竞争、失约、跨区接力和回信。复查离线不会代替玩家花钱 |
| 地区、地点、道路与美术 | [地名录](adventure/gazetteer.md)、[地图与图集生成](../tools/journey_art/README.md) | 地点键、坐标、见闻、出处、烘焙结果与服务器签名一致 |
| 名册、扩编、主业和野外接应 | [旅团规则](adventure/company.md)、[操作](adventure/campaign.md)、[角色与野外资源](assets/production.md) | 走通两条成长路线，复验召集、编队互斥、冷却、回城结算和中断 |
| 场景声音与实机影像 | [配乐与混音](../tools/journey_audio/README.md)、[首日与旧堡录像](../tools/journey_capture/README.md)、[满编试玩](../tools/journey_capture/GUILD.md) | 复核循环、同帧去重、语音尾音、正常操控、封装时长及两种开局的存档隔离 |
| 协议、存档、身份或负载 | [社区规则及实测](adventure/community.md)、[独立服命令](../tools/community/README.md)、[试玩包](../tools/community/PLAYTEST.md) | 重建客户端和主机，验证迁移、重连、并发交易和离线调度。记录操作系统、连接方式与样本数量 |
| 人物、职业和资产 | [全英雄规划](assets/champions.md)、[选材与交接](assets/production.md)、[头像来源](assets/communitydragon-sync.md)、[英雄运行时](combat/hero-runtime-template.md) | 从登记编号核对使用范围、现有文件和实际接入状态。更新配对底表时合并个人记录 |
| 职业、战斗数值或表结构 | [战斗索引](combat/README.md)、[角色原则](combat/hero-design-rules.md)、[契约](combat/data-contracts.md)、[公式](combat/formula-reference.md)、[构建说明](../data/README.md) | 检查涉及的等级、系数、版本、引用和实际结算。重建数据库并跑完整回归 |
| 特定英雄与特效 | [盖伦](combat/heroes/garen.md)、[幽灵船](../assets/vfx/garen_ghostship/README.md)、[瑞兹](combat/heroes/ryze.md)、[迁入演出](combat/vfx/ryze-archive-delivery.md) | 分清来源、方案、实战、历史验收，核对角色锚点、时序和技能后恢复行动 |
| 手动操作和 AI | [控制权](combat/manual-takeover.md)、[自走决策](combat/auto-combat.md)、[运行时模板](combat/hero-runtime-template.md) | 同一个请求门、无目标施法、切换、转火、死亡和自动恢复。操作响应另需实机评价 |
| 镜头、模型、HUD、声音或图集 | [山谷](stages/stage-art-contract.md)、[角色表现](combat/3d-character-presentation.md)、[命中](combat/vfx/hit-impact-system.md)、[觉醒](combat/awakening-presentation.md) | 训练与城门试炼各跑一遍，检查镜头、边缘、朝向、图集补偿、立绘比例和播报密度 |

## 归档保留哪些内容

[第一阶段任务书](history/gemheart-first-mvp.md)保留最初定位。[硬编码审计](combat/hardcoding-audit.md)、[字段审计](combat/champion-data-contract-audit.md)、[旧交接](../docs-design/cursor-handoff.md)、[漫画分镜](../docs-design/AwakeningCutIn%20系统设计方案（16_9%20动态漫画分镜版）.md)和[场地贴图说明](stages/training-ground-image-generation-spec.md)带有历史标记。保留旧名、旧路径和当时的结论，查当前规则时用上表。九月导入的资料与技能副本按[归档清单](archive-manifest.json)保留 38 个文件的原始摘要。其中 26 份原文在 Windows 上以 CRLF 记录，仓库统一以 LF 检出。校验先按磁盘字节核对。若不符，只允许在内存中把纯 LF 文本还原成 CRLF 再逐字节核对原摘要。输出的 `crlf_restored` 是需要还原换行的文件数，原件不变。维护现行文档时无需改动这些副本。

## 交接前自检

在仓库根目录执行。第一条只读检查，覆盖文档登记、当前相对链接、地名与坐标、协议、存档、战斗源表、选材编号和归档摘要。第二条离线检查锁定头像。

```powershell
python -B -X utf8 tools/check_handoff.py
python -B -X utf8 scripts/tools/sync_communitydragon_assets.py --verify
git diff --check
git diff --cached --check
```

[检查脚本](../tools/check_handoff.py)不会访问网页、执行旧交接中的命令或改变配对进度。手动复查数据含义、外部来源、画面和听感。功能回归入口在[工程现状](project-status.md)，打包步骤见[社区服](../tools/community/README.md)。验收发行包时从压缩包解开后运行，确认说明和实际二进制来自同一批次。
