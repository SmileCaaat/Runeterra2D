> **历史原文，供设计回顾。** 本文整理自项目作者在早期 Godot 会话中给出的任务书，保留当时的范围与技术限制。该任务书记录最初范围，完成情况见当前工程回顾。现阶段使用 HD-2D 斜侧视战斗和骨骼模型，技术与执行约定以 [当前工程方向](../project-status.md) 和 [工程规则](../../AGENTS.md) 为准。

# 《宝石之心：城邦旅团》Godot 2D MVP 第一阶段任务书

## 项目核心方向

本项目是一个纯 2D 小社区异步竞技自走战术 RPG。

项目存在三种不同尺度的游戏场景：

1. SLG World Map：战略大场景。
2. Exploration Scene：城池、地牢、遗迹等中场景。
3. Battle Scene：独立自走战斗场景。

三种场景均使用 Godot 2D 节点系统。

禁止创建任何 3D 节点或 3D 场景。

---

## 一、三层世界结构

核心流程：

SLG World Map
→ 旅团移动至地点
→ 进入 Exploration Scene
→ 玩家控制角色探索
→ 接触敌人
→ 进入 Battle Scene
→ 自动战斗
→ 战斗结算
→ 返回原 Exploration Scene
→ 离开地点
→ 返回 SLG World Map

第一阶段的最高优先级是验证这个完整场景闭环。

---

## 二、SLG World Map

采用纯俯视视角。

玩家控制的是整个旅团图标，不是单个角色。

第一版只需要：

* 一个玩家旅团
* 三个地点节点
* 一个城池
* 一个地牢
* 一个野外地点
* 点击地点后移动
* 到达地点后允许进入

不实现：

* 复杂寻路
* 战争迷雾
* 资源生产
* AI 势力
* 行军碰撞
* 实时战略系统

---

## 三、Exploration Scene

采用具有纵深关系的 2D 场景。

视觉参考类似《饥荒》的空间表达：

* X 轴表示左右。
* Y 轴表示前后纵深。
* Y 坐标较大的角色显示在前方。
* Y 坐标较小的角色显示在后方。

场景需要开启适当的 Y Sort。

第一版创建一个简单城池测试场景。

包括：

* 玩家角色
* 一个建筑
* 一棵树
* 一个箱子
* 一个敌人
* 一个离开场景的出口

玩家使用八方向移动。

玩家经过建筑、树木和敌人时，需要正确体现前后遮挡关系。

接触敌人后进入 Battle Scene。

---

## 四、Battle Scene

战斗场景同样采用具有 Y 轴纵深的 2D 空间。

单位可以沿 X 和 Y 两个方向移动。

第一版只实现：

1v1 自动战斗。

战斗流程：

寻找敌人
→ 自动移动
→ 进入攻击范围
→ 播放攻击动画
→ 攻击判定帧造成伤害
→ 继续战斗
→ HP 归零
→ 播放死亡动画
→ 战斗结束
→ 返回原 Exploration Scene

第一版不实现：

* 技能
* 装备
* Buff
* Debuff
* 路径寻找
* 复杂避障
* 3v3
* 仇恨系统

---

## 五、矩形骨骼火柴人

必须创建一个真正使用 Godot 2D 骨骼系统的测试角色。

角色使用简单矩形组成。

至少包含：

* Head
* Body
* UpperArmLeft
* LowerArmLeft
* UpperArmRight
* LowerArmRight
* UpperLegLeft
* LowerLegLeft
* UpperLegRight
* LowerLegRight
* Weapon

必须使用：

* CharacterBody2D
* VisualRoot
* Skeleton2D
* Bone2D
* AnimationPlayer

第一阶段至少制作：

* idle
* walk
* attack
* hit
* death

攻击动画必须包含攻击判定事件。

正确流程：

播放 attack
→ 动画到达攻击帧
→ 发出 hit_frame
→ BattleUnit 造成伤害

禁止进入 Attack 状态后立即扣血。

---

## 六、角色架构

BattleUnit 负责：

* HP
* 阵营
* 目标
* 移动
* 攻击距离
* 状态
* 战斗逻辑

StickmanVisual 负责：

* Skeleton2D
* Bone2D
* AnimationPlayer
* 左右翻转
* 动画播放
* hit_frame 事件

BattleUnit 不得直接操作具体骨骼。

---

## 七、场景切换架构

创建统一的 GameFlow 或 GameSession。

负责记录：

* 当前所在的大地图位置
* 当前 Exploration Scene
* 当前 Battle
* 战斗结束后的返回目标

Battle Scene 不得自行决定返回哪个场景。

场景之间不能形成直接硬编码依赖。

目标流程：

World Map
→ Exploration
→ Battle
→ Exploration
→ World Map

必须完整运行。

---

## 八、第一阶段执行顺序

严格按照以下顺序执行。

### Step 1

创建矩形 2D 骨骼火柴人。

实现：

idle
walk
attack
hit
death

完成后确认动画正常。

### Step 2

创建简单 SLG World Map。

玩家旅团能够点击并移动到城池。

### Step 3

进入城池 Exploration Scene。

玩家控制火柴人八方向移动。

验证 Y 轴纵深遮挡。

### Step 4

在城池中放置一个敌人。

玩家接触敌人时进入 Battle Scene。

### Step 5

Battle Scene 中进行 1v1 自动战斗。

使用同一个矩形骨骼火柴人。

### Step 6

战斗结束后返回原 Exploration Scene。

离开城池后返回 SLG World Map。

---

## 九、明确禁止事项

第一阶段禁止实现：

* 3D
* 真实角色美术
* 3v3
* 技能系统
* 装备系统
* 背包
* 商店
* 任务
* 数据库
* 服务器
* 网络同步
* 排行榜
* 异步竞技
* 复杂导航
* 行为树
* ECS
* GOAP
* 大量 Manager
* 过度抽象

当前目标只有一个：

验证

SLG 大地图
→ 中场景探索
→ 触发战斗
→ 自走战斗
→ 战斗结束
→ 正确返回

这个完整 MVP 闭环。

完成后停止，不继续开发后续功能。

需要汇报：

1. 创建的全部文件。
2. 每个文件的职责。
3. 三种场景的节点结构。
4. 火柴人骨骼结构。
5. 五种动画的实现方式。
6. 场景切换流程。
7. 当前已知问题。
8. 下一阶段建议。

不要自动进入第二阶段。
