# 旅途之声

按 **F10** 或在旅团手记选「声音」。总音量、配乐、环境、操作提示、战斗音效、觉醒语音分别控制，拉到 0 静音。设置写在本机 `user://journey_audio.cfg`，不会上传。战斗 HUD 的语音开关仍能直接关掉播报。打开面板不暂停世界。

## 什么时候听到哪一段

| 去处 | 曲名 | 长度 | 文件键 |
| --- | --- | ---: | --- |
| 大地图 | 风过蓝关 | 96 秒 | marches |
| 手记、营地、账册、旅团名册 | 火边来信 | 101 秒 | fireside |
| 雄都广场 | 黄铜风向鸡 | 60 秒 | plaza |
| 野外接应 | 守住渡口 | 71 秒 | crossing |
| 城门试炼 | 西门之约 | 77 秒 | challenge |
| 训练场 | 正午练剑 | 64 秒 | courtyard |
| 胜利战报 | 得胜归来 | 6 秒 | victory |
| 失败、平局或撤回的战报 | 下一处灯火 | 7 秒 | homeward |

六首循环曲共用上行五度的动机。大地图的木管接力与拨弦在城镇转成三拍舞曲，营地由弱奏立式钢琴和单簧管接手。战斗使用铜管、弓弦和三三二的节奏，第一句就在开头。两段战报音乐只奏一次。战报久留转入营火，已经开始的觉醒台词可以收完，待播请求与立绘随战场退场。

- [旅途声音场景](../../scenes/audio/travel_sound.tscn)挂在 GameFlow 下。11 个常驻声源包括六段循环曲、两段结算和风林、炉火、街市三段环境声。切换时淡入淡出。短读手册不换曲，合上后续播地图。播报期间降低配乐和环境约 6.5 dB。
- [播放策略](../../scripts/audio/travel_sound.gd)管理 6 个短声源。17 个提示覆盖悬停、点按、翻页、合上、地图标记、步声、到站、签约、落位、扩编、银币、印章、接战、拒绝、音量试听、启程与回城。仅响应自己的状态，重复快照与相同帧不会重放同一提示。
- [混音面板](../../scripts/audio/travel_mixer.gd)与[总线](../../default_bus_layout.tres)保留原项目总线衰减，峰值限制设在 −1 dB。只对发往默认总线的 3D 战斗音源改道，不覆盖单个技能的增益、距离、音高或衰减。服务器不含本页资源。

## 重制声音

本项目编写了[旋律和配器](score.py)、[纸张、木件、提示与环境声](foley.py)以及[采样播放和混响](ensemble.py)。乐器和部分拟音的源采样来自 Versilian Studios [VSCO 2 Community Edition](https://versilian-studios.com/vsco-community/)，按 [CC0 发布](https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/LICENSE)。没有引用其他游戏的成品配乐。已有英雄的技能、语音仍沿用工程原素材，来源及授权独立。

日常开发直接读取 [OGG 和导入元数据](../../assets/audio/journey)。重新配器才需要原始采样。使用 Python 3.12、NumPy 1.26、SciPy 1.14、SoundFile 0.12，FFmpeg 需包含 libvorbis。采样保留在项目外。输出目录按曲名写入 24 位 WAV 和 44.1 kHz 立体声 OGG，已有同名文件会被覆盖。

```powershell
git clone https://github.com/sgossner/VSCO-2-CE.git "$env:TEMP/VSCO-2-CE"
git -C "$env:TEMP/VSCO-2-CE" checkout 440300901dfe9275fd84e0b7763af1f8443ae62e
python -B tools/journey_audio/render.py --library "$env:TEMP/VSCO-2-CE" --output "$env:TEMP/road-mix"
```

可在末尾追加文件键，只重做指定内容。核听后只替换同名 OGG，保留已有 UID、循环设置与导入元数据。六首循环曲和三层环境声开启循环，其他声音均单次播放。重新导入后运行 [声音测试](../../tests/verify_journey_sound.gd)，再实际录一次[首日旅程](../journey_capture/README.md)，听清切入战报时的尾字。
