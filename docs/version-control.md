# 从 Git 恢复可运行的工程

[主仓库](https://github.com/SmileCaaat/Runeterra2D) 使用 main、Git LFS 和 VFX 子模块。Godot 版本为 4.7 stable。PowerShell 在工程根目录执行以下命令，把第一行改为本机控制台程序的路径。

```powershell
$godot = "Godot_v4.7-stable_win64_console.exe"
git lfs install --local
git lfs pull
git submodule update --init --recursive
git submodule status
& $godot --headless --recovery-mode --path . --import
& $godot --headless --path . --script res://scripts/tools/build_combat_database.gd
& $godot --headless --path . --script res://tests/verify_combat_database.gd
& $godot --headless --path . --script res://tests/verify_campaign_world.gd
```

首次导入须等到进程退出，再建战斗库。恢复模式只用于无界面导入。在当前 Godot 4.7 Windows 控制台里，即使加了该参数，仍观察到编辑器插件资源在导入退出时未释放。请核对报错发生在哪一步，用下面的独立检查重试。正常打开编辑器后 F5 进入大地图。F6 运行当前场景，训练场入口为 [DNF_Style_Prototype.tscn](../DNF_Style_Prototype.tscn)。

- 跟踪场景、脚本、数据源、原始资源、Godot 的 `.import` 和 `.uid`。地图的 [routes.res](../assets/stages/marches/routes.res) 是客户端与服务端共享的导航烘焙结果，交付时保留。
- [战斗库](../data/README.md) 从 CSV 生成。`.godot/`、`data/generated/combat_database.tres`、导出文件、服务器身份、存档、临时日志和 IDE 状态均留在本机。CSV 采用 LF，换行符变化会改变源文件摘要。
- [音效生成器](../tools/journey_art/cues.py) 用 Python 标准库生成破甲和河道加速提示音。两段 WAV 已纳入 LFS，检出即可用。本机忽略的 Sound FX Starter Pack 无需复制。
- 导出前核对 VFX 子模块所指的提交和许可文件。不要用另一个本机素材库覆盖缺失的资源。受限的美术、音频、模型及其派生包按自己的授权范围使用。[联机打包](../tools/community/README.md) 在工程外生成。
- 提交时分开结构整理和行为变化。按功能连同数据、测试、说明逐批暂存，核对 `git diff --cached --check`、`git lfs status` 和子模块状态，避免把编辑器自动更新一同提交。每轮结构整理后运行针对性测试和完整战斗回归。检查要求见 [AGENTS.md](../AGENTS.md)。

## 一条命令检查干净检出

```powershell
python -B -X utf8 tools/verify_checkout.py --godot "$godot"
```

[验收脚本](../tools/verify_checkout.py)用独立 Git 索引把本地 HEAD 写到临时目录，忽略未提交修改。它先验文档、选材和本地头像，再仅为这次导入移除副本中的编辑器插件列表，保留运行所需的 AutoLoad。导入结束后恢复副本里的原始项目配置，构建数据库，启动主场景，依次运行 `tests/test_scuttle_crab.gd` 与 `tests/verify_*.gd`。引擎报错、警告或非零退出都会使检查失败。`--quick` 截止到主场景启动，省去整组测试。

这项检查不改工作区、暂存区或编辑器设置。它使用主仓库跟踪的运行时资源。VFX 子模块许可、导出包、真实进程间通信和画面仍按对应交付说明另查。脚本要求 Git、Git LFS、Python 3.10+ 和 Godot 4.7 控制台版。临时目录在完成后释放。

## 文档和候选素材

从仓库根目录运行 `python -B -X utf8 tools/check_handoff.py`，检查当前文档、归档和生产清单。再运行 `python -B -X utf8 scripts/tools/sync_communitydragon_assets.py --verify`，核对两张 HUD 头像的大小与摘要。两个命令均可离线执行。外部候选和带进度的工作表放在项目外，流程见[资源交接](assets/production.md)。

## 已核对的导入差异

同一工程的旧缓存可能掩盖导入参数差异。盖伦的两张图集在首次恢复时已经有对应的 1024 宽帧库。保留帧库、零边距、像素补偿逻辑与源图，只把 `process/size_limit` 固定到 1024。每帧从左向右排满八列再换行，横纵坐标按各自实际导入比率换算。

| 图集 | 原图与源帧 | 导入图与帧 | 标准偏移与像素尺寸 |
| --- | --- | --- | --- |
| JollyRoger，13 帧 | 9328 × 2592，每格 1166 × 1296 | 1024 × 284，每格 128 × 142 | (−102, 429)，0.004 |
| Anchor，18 帧 | 10888 × 4608，每格 1361 × 1536 | 1024 × 433，每格 128 × 433/3 | (−33.5, 556)，0.005 |

表中偏移和像素尺寸是 [原始配置](../data/source/asset_manifest.csv)。运行时由 [盖伦技能控制器](../scripts/characters/garen_skill_controller.gd) 应用一次补偿。复验使用 [帧库测试](../tests/verify_garen_skill_vfx_library.gd) 与 [技能实例测试](../tests/verify_garen_skill_rules.gd)。
