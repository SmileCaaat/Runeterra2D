# 从新旅程录一段实机

[首日脚本](first_day.gd)在 Godot 中使用与玩家相同的键鼠事件，依次展开全境、赈粮、招募、编队、任命、清路、护送、扩编、登记主业、进城试炼和领取城徽。开局以外，所有场景转换交给正常的旅程入口。录制时没有改写金钱、移动速度、战斗结果、行军或世界时钟。使用游戏本身的音乐和声音总线。系统指针不进入引擎录像，[录制指针](cursor.tscn)按实际输入轨迹绘制光标和点击波纹。

先完成[工程导入与数据库构建](../../README.md)，在仓库根目录执行。录制用本地新旅程，无需加载个人存档。传入 `--preview-audio` 使用默认混音并禁止录制脚本读写个人音量。传入主机或加入参数会中止。保留引擎和脚本两处相同的帧率。输出文件请选择尚未使用的临时路径。

```powershell
& $godot --headless --path . --fixed-fps 60 --script res://tools/journey_capture/first_day.gd -- --preview-audio --fps=60
& $godot --path . --windowed --disable-vsync --fixed-fps 60 --write-movie "$env:TEMP/first-day.avi" --script res://tools/journey_capture/first_day.gd -- --preview-audio --fps=60
```

用 Godot 4.7 内置 Movie Writer。1920 × 1080、60 帧、48 kHz 双声道下，一次约 127 秒。把视频质量设到 0.923 时，MJPEG 原片约 4.3 GiB。避免文件系统的单文件大小限制，预留编码空间。日志中的 SHOT 是场景时间，JOURNEY_CAPTURE complete 标志全部动作完成。失败时保留现场和实际报错，不要把失败录制当成成功片段交付。

[音频说明](../journey_audio/README.md)列出曲目和总线。交付时将原片转为 H.264 和 AAC，标注章节，统一调整音量，在开头和结尾做短淡入淡出。核对帧数和音轨时长，再从头播放，重点看两次结算是否只有一份战报、台词尾音是否完整。录制工具、对照脚本和原片都不进入玩家包或独立服。
