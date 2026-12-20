# 城邦旅团 · 社区服

服务端只运行大陆、旅团、商队、委托、事件和存档。它单独运行，不打开游戏或渲染窗口。请用同一版本的游戏连接，在大地图按 Esc，填写地址和端口，选择「加入世界」。看到 `COMMUNITY_READY` 后再加入。

默认 `127.0.0.1:32271` 只供本机测试。局域网请把命令和手记里的 IP 一起改成主机网卡的局域网 IPv4 地址，例如 `192.168.1.20:32271`。端口用 UDP。每个世界各占一个端口，在同一个系统账号下不要复用端口。加入者请一直使用同一个地址，换地址会得到另一支旅团。

**仅用于可信小社区内测。** 当前用 ENet 明文通信，以设备上的随机凭据续接旅团。没有账号登录、跨设备找回或公网防护。请勿直接对公网开放，不要分发用户数据目录或把密钥、存档放进游戏压缩包。

## Windows x86-64

解压后保留同目录的 `Community.pck`。双击 `LocalTest.cmd` 在本机开服。双击 `StopLocal.cmd` 保存并关闭默认端口的世界。也可以在两个 PowerShell 窗口分别使用下列命令。第一行启动，游玩结束后在同一电脑和系统账号下执行第二行。

```powershell
.\Community.console.exe --headless -- --world-server=127.0.0.1:32271
.\Community.console.exe --headless -- --world-stop=32271
```

## Linux x86-64

解压到同一目录，赋予启动程序执行权限。请在另一个终端执行最后一行来停服。

```sh
chmod +x Community.x86_64
./Community.x86_64 --headless -- --world-server=127.0.0.1:32271
./Community.x86_64 --headless -- --world-stop=32271
```

## Godot 工程包

源码包使用 Godot 4.7 标准版，解压后进入含 `project.godot` 的文件夹。Windows 也可以用 `.\start.ps1 -Godot "你的 Godot 4.7 控制台程序路径" -Address 127.0.0.1 -Port 32271` 启动。先后在需要的时候执行导入、开服和停服命令。

```sh
godot --headless --path . --import
godot --headless --path . -- --world-server=127.0.0.1:32271
godot --headless --path . -- --world-stop=32271
```

## 存档与运行状态

- 启动日志的 `directory` 指向用户数据目录。世界按端口写入 `community-端口-0.bin` 和 `community-端口-1.bin` 两代记录。每 30 秒、发现在线数减少时和正常停服时保存。备份请正常停服后复制两份记录。
- 本地停服通过同一用户目录下的 `.control` 文件发出请求，服务端核对本次启动编号。日志出现 `COMMUNITY_STOP` 和管理端的 `COMMUNITY_SAVED` 后才算完成。强制结束进程可能丢失最后一次检查点之后的进展。两份记录都无法读取时会停止启动并保留原件。
- 独立服的 Godot 工作线程池上限为 2，游戏客户端使用原配置。世界按每秒 10 步推进，每 100 步输出 `WORLD`。其中 `online` 是连接的玩家数，`offline` 是托管旅团数，`active` 包括商队、巡骑等行走单位。字节数统计应用层消息，`offline_jobs` 是这段时间执行的离线任务数。
- 世界最多同时接入 32 支玩家旅团，保留 256 个访客身份。离线时可以就地休整、走完路线或送完手中信件。服务端关闭期间时间停止，重新启动不会按关机时长补算。

## 从完整游戏工程构建或测压

以下命令只在开发仓库使用。产物目录应在游戏工程之外。提供 Godot 路径后会校验服务端地图，并从构建副本中剔除绘图数据。导出独立程序还需同版本导出模板。

```powershell
python -X utf8 tools/community/build_server.py "$env:TEMP/CommunityServer" --godot "$godot" --release Windows --release Linux
```

仅在新建的本机测试世界运行压测。把下方端口换成未用过的专用测试端口，先启动该世界，再从游戏仓库运行下面第一条命令。出现 `SUSTAIN_OK` 后，让服务器继续运行至少 35 秒，再正常停服并用同一端口重启。最后执行第二条命令。不要测试日常世界，探针会创建 30 支旅团并真实结算当地事件。

```powershell
& $godot --headless --path "$env:TEMP/CommunityServer" --script "$PWD/tools/community/load_probe.gd" -- 32388 run
& $godot --headless --path "$env:TEMP/CommunityServer" --script "$PWD/tools/community/load_probe.gd" -- 32388 restore
```

看到 `CONTEST_OK`、`SUSTAIN_OK`、`RECONNECT_OK` 表示本机的 30 个 ENet 客户端通过了竞争、持续同步、团旗更新和离线重连检查。驱动端单进程，服务端独立进程。这些命令不衡量公网延迟。

第一次重连只检查行进距离。要确认每支远行旅团的实际终点，等测试服走到第 5,000 步并确认连续多次 `offline_jobs=0`，再执行下列命令。出现 `ARRIVALS_OK` 表示 10 支旅团抵达各自目标，其他托管也已完成。陆上营地应有 12 份口粮，在海上休整的旅团应保持停航。最后正常停服。

```powershell
& $godot --headless --path "$env:TEMP/CommunityServer" --script "$PWD/tools/community/load_probe.gd" -- 32388 arrivals
```
