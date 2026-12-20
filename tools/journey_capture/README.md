# 从新旅程录一段实机

[首日脚本](first_day.gd)在 Godot 中使用与玩家相同的键鼠事件，依次展开全境、赈粮、招募、编队、任命、清路、护送、扩编、登记主业、进城试炼和领取城徽。开局以外，所有场景转换交给正常的旅程入口。录制时没有改写金钱、移动速度、战斗结果、行军或世界时钟。使用游戏本身的音乐和声音总线。系统指针不进入引擎录像，[录制指针](cursor.tscn)按实际输入轨迹绘制光标和点击波纹。

先完成[工程导入与数据库构建](../../README.md)，在仓库根目录执行。录制用本地新旅程，无需加载个人存档。传入 `--preview-audio` 使用默认混音并禁止录制脚本读写个人音量。传入主机或加入参数会中止。保留引擎和脚本两处相同的帧率。输出文件请选择尚未使用的临时路径。

```powershell
& $godot --headless --path . --fixed-fps 60 --script res://tools/journey_capture/first_day.gd -- --preview-audio --fps=60
& $godot --path . --windowed --disable-vsync --fixed-fps 60 --write-movie "$env:TEMP/first-day.avi" --script res://tools/journey_capture/first_day.gd -- --preview-audio --fps=60
```

用 Godot 4.7 内置 Movie Writer。1920 × 1080、60 帧、48 kHz 双声道下，一次约 127 秒。把视频质量设到 0.923 时，MJPEG 原片约 4.3 GiB。避免文件系统的单文件大小限制，预留编码空间。日志中的 SHOT 是场景时间，JOURNEY_CAPTURE complete 标志全部动作完成。失败时保留现场和实际报错，不要把失败录制当成成功片段交付。

[音频说明](../journey_audio/README.md)列出曲目和总线。交付时将原片转为 H.264 和 AAC，标注章节，统一调整音量，在开头和结尾做短淡入淡出。核对帧数和音轨时长，再从头播放，重点看两次结算是否只有一份战报、台词尾音是否完整。录制工具、对照脚本和原片都不进入玩家包或独立服。

## 从满编行会重录旧堡

[开局生成脚本](guild_checkpoint.gd)复用[成长回归里的邮路](../../tests/verify_company_career.gd)，用正常指令从单人开局攒钱、运货、接应、开商站、任营官、升到巡境行会。最后在掘沃堡扎营并登记巡路护卫。生成的是无联机身份的第 5 版单人进度。脚本拒绝覆盖已有进度。文件前缀使用独立临时目录，不写入玩家存档。

```powershell
$trial = Join-Path $env:TEMP ([guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $trial | Out-Null
$prefix = Join-Path $trial "opening"
& $godot --headless --path . --script res://tools/journey_capture/guild_checkpoint.gd -- "$prefix"
& $godot --headless --path . --fixed-fps 60 --script res://tools/journey_capture/guild_day.gd -- --preview-audio --fps=60 "--guild=$prefix"
& $godot --path . --windowed --disable-vsync --fixed-fps 60 --write-movie "$trial/fort.avi" --script res://tools/journey_capture/guild_day.gd -- --preview-audio --fps=60 "--guild=$prefix"
```

先确认输出 GUILD_CHECKPOINT 和 FULL_PARTY_COMPLETE。[旧堡录制脚本](guild_day.gd)读取一次开局，接着用 R 和鼠标打开编队、营职与求援，检查进入的是五对四。战斗正常运行，失败时也保留战报。胜利后跟随护送回城，检查原有接应次数只加一次。以当轮 SHOT 日志确认镜头时间，剪辑时可以缩短往返行军，保留从开战到战报的完整画面和声音。

## 单独打包满编试玩版

在已导入并构建数据库的工作区运行下面一行。输出目录和同名压缩包应当未使用。普通发行包仍按[构建说明](../../README.md)制作。

```powershell
python -B -X utf8 tools/community/build_client.py "$trial/Guild-Windows" --godot "$godot" --guild-tour
```

构建器自动生成一次上述旅程，只向满编版装入这一份只读开局和[启动脚本](guild_opening.gd)。每次启动先读取开局再还原本地保存入口。进度和音量用独立目录 GemheartGuildTour。普通版本使用 GemheartPlaytest。打包检查会核对两种发行包的目录和开局隔离，同时验证满编旅团人数、阵位与营职。具体操作见[满编版随包说明](GUILD.md)。
