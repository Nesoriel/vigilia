# Vigilia

> A lightweight Linux laptop sentinel for motion detection, power-event logging, and remote alerts.

Vigilia 是一套面向 Linux 笔记本的轻量级离席警戒工具。布防后，它会调用笔记本摄像头检测画面变化，同时记录交流电源断开与恢复事件，并可通过 ntfy 将告警和抓拍发送到手机。

当前首要支持环境：**Arch Linux / CachyOS + systemd 用户服务 + Wayland**。

## 功能

- 摄像头移动检测，保存首张抓拍和事件录像
- 记录电源断开、恢复、持续时间和当时电量
- ntfy 文本通知与抓拍附件
- 本地 TSV 事件日志和 systemd journal 双重记录
- 布防时阻止自动休眠
- Noctalia 锁定状态确认后自动撤防，兼容阻塞式锁屏命令
- 不开放 Motion Web 控制或视频流端口

## 威胁模型

Vigilia 用于**发现、告警和留证**，不能阻止具备物理访问权限的人关机、遮挡摄像头、拆除存储设备或利用已有管理员权限删除数据。敏感场景应同时启用全盘加密、强锁屏密码，并把关键事件同步到外部服务器。

## 依赖

Arch/CachyOS：

```bash
sudo pacman -S motion v4l-utils noctalia curl libnotify
```

基础运行还需要 systemd、Bash、awk、util-linux 和 Linux power_supply 接口；这些通常已随系统安装。

## 安装

```bash
git clone https://github.com/Nesoriel/vigilia.git
cd vigilia
./install.sh
```

安装器不会覆盖已有配置。默认位置：

```text
~/.config/vigilia/                 配置
~/.local/share/vigilia/           程序文件
~/.config/systemd/user/           systemd 用户单元
~/.local/bin/vigilia-*            用户命令
~/.local/state/vigilia/           事件日志
~/Videos/Vigilia/                 抓拍与录像
```

## 初始配置

### 1. 检查摄像头

```bash
v4l2-ctl --list-devices
v4l2-ctl -d /dev/video0 --list-formats-ext
```

摄像头不是 `/dev/video0` 时，修改：

```bash
nano ~/.config/vigilia/motion.conf
```

默认请求 Motion 的跨设备保守基线 `640x480`，但不硬编码特定摄像头的像素格式或能力。每次 Motion 启动后，Vigilia 会通过 V4L2 查询实际协商的格式和分辨率，并将下列之一写入 `events.tsv` 与 journal：

- `CAMERA_FORMAT_ACTIVE`：实际参数与请求一致；
- `CAMERA_FORMAT_DEGRADED`：驱动未接受请求的分辨率，记录请求值、实际值、像素格式和设备；
- `CAMERA_FORMAT_UNKNOWN`：V4L2 查询失败或输出无法解析，记录原因，不会使监控服务崩溃。

在调整 `width`、`height` 或 `video_device` 后，重新启动布防并用下列命令确认真实参数，而不是相信配置文件：

```bash
grep -E 'CAMERA_FORMAT_(ACTIVE|DEGRADED|UNKNOWN)' ~/.local/state/vigilia/events.tsv | tail -n 1
v4l2-ctl -d /dev/video0 --get-fmt-video
```

### 2. 配置 ntfy

生成不可猜测的主题名：

```bash
openssl rand -hex 24
```

编辑：

```bash
nano ~/.config/vigilia/vigilia.env
```

填入：

```bash
NTFY_URL="https://ntfy.sh"
NTFY_TOPIC="你的随机主题名"
NTFY_TOKEN=""
```

`NTFY_TOPIC` 留空时，Vigilia 仅记录本地事件，不发送远程通知。

### 3. 测试

```bash
vigilia-test-notify
vigilia-arm
```

在摄像头前移动并拔插一次电源，然后查看：

```bash
vigilia-status
column -t -s $'\t' ~/.local/state/vigilia/events.tsv
journalctl --user -u 'vigilia-*' --since today
```

## 使用

布防并锁屏：

```bash
vigilia-arm
```

显式撤防：

```bash
vigilia-disarm
```

查看状态：

```bash
vigilia-status
```

默认 Noctalia 后端会先请求 `noctalia msg session lock`，再轮询 `noctalia msg status` 的真实 `locked` 状态。只有先观察到锁定、之后观察到解锁，Vigilia 才会停止监控并记录 `DISARMED reason=unlock backend=noctalia`；IPC 请求命令自行退出绝不等同于解锁。

现有用户若已经在 `vigilia.env` 设置了 `LOCK_COMMAND`，安装器会保留它，并自动继续使用旧的阻塞命令后端。阻塞命令必须在真实解锁前保持运行；若它过早退出，Vigilia 会记录 `LOCK_FAILED` 并安全撤防，而不是伪造解锁。

可显式选择后端：

```bash
# Niri + Noctalia v5（默认）
LOCK_BACKEND="noctalia"
NOCTALIA_COMMAND="noctalia"

# 保留给仍使用前台阻塞锁屏程序的用户
LOCK_BACKEND="command"
LOCK_COMMAND="swaylock"
```

锁定获取超时、Noctalia 状态不可用或阻塞命令异常退出，都会在 `events.tsv` 与 journal 中写入 `LOCK_FAILED`。这些都不是成功解锁。

### Niri 快捷键

在 `~/.config/niri/config.kdl` 的 `binds {}` 中加入：

```kdl
Mod+Shift+L repeat=false hotkey-overlay-title="Vigilia 布防" {
    spawn-sh "~/.local/bin/vigilia-arm";
}
```

然后运行：

```bash
niri validate
```

## 调整误报率

编辑 `~/.config/vigilia/motion.conf`：

```text
threshold 5000
minimum_motion_frames 2
```

误报较多时提高 `threshold`；动作未被捕获时降低它。窗户、动态屏幕或强烈光照变化最好使用 Motion 遮罩，而不是无限提高阈值。

## 事件日志示例

```text
2026-08-02T15:30:04+08:00    ARMED              ac=online battery=91%
2026-08-02T15:36:18+08:00    AC_DISCONNECTED    battery=90% status=Discharging
2026-08-02T15:36:20+08:00    MOTION_START       event=4
2026-08-02T15:42:31+08:00    AC_RECONNECTED     duration=373s battery=87%
2026-08-02T15:50:07+08:00    DISARMED
```

## 卸载

保留配置、日志和录像：

```bash
./uninstall.sh
```

一并删除 Vigilia 配置与状态数据：

```bash
./uninstall.sh --purge
```

录像目录不会自动删除。

## 使用 Luna / Hermes Agent 参与测试

从仓库根目录启动 Luna：

```bash
hermes -p Luna
```

Hermes 会自动读取根目录的 `AGENTS.md`。当前任务、测试结果、缺陷和后续工作统一记录在 GitHub Issues 中；真实硬件验收步骤见 [`docs/TESTING.md`](docs/TESTING.md)。

项目静态检查与脱敏诊断：

```bash
./scripts/verify.sh
./scripts/collect-diagnostics.sh
```

## 路线图

- 断网通知队列与恢复后补发
- 通过 SSH/WireGuard 上传事件证据
- 摄像头遮挡与设备禁用检测
- 多发行版安装器
- 可选的人体检测后端

## License

MIT
