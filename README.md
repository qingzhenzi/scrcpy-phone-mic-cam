# scrcpy-phone-mic-cam

把一部 Android 手机变成电脑的**虚拟麦克风 + 虚拟摄像头**：

- 📱🎙️ **手机麦克风 → 系统麦克风输入**（`micp`）：声音只进虚拟麦克风，绝不从电脑扬声器播放
- 📱📷 **手机前后摄像头 → 虚拟摄像头 `PhoneCam`**（`camp`）：干净画面、默认 60fps，在 OBS / 腾讯会议 / Zoom / 浏览器里直接选

基于 [scrcpy](https://github.com/Genymobile/scrcpy) 的原生相机源与 V4L2 输出，以及 PipeWire/PulseAudio 的虚拟声卡。在 Linux（已在 CachyOS + scrcpy 4.1 + Pixel 8a / Android 17 上实测）验证。

> English summary: `micp` turns your phone microphone into a persistent virtual microphone on your PC (via scrcpy audio forwarding into a PipeWire null sink — never played through speakers), and `camp` turns the phone's front/back cameras into a persistent virtual webcam `PhoneCam` (via scrcpy's `--v4l2-sink` into a v4l2loopback device). See below for install & usage.

## 原理

```
麦克风: 手机 mic ─ scrcpy (--audio-source=mic)
        → 虚拟声卡 scrcpy_mic(按进程精确路由, 不碰系统默认扬声器)
        → 虚拟麦克风源 PhoneMic-scrcpy(常驻, 应用里一直可见)

摄像头: 手机摄像头 ─ scrcpy (--video-source=camera, Android 12+)
        → --v4l2-sink → v4l2loopback 设备 /dev/video10 "PhoneCam"(常驻)
        前摄自动旋转摆正, 默认 60fps
```

## 环境要求

- Linux + PipeWire（含 `pipewire-pulse` 兼容层；脚本用 `pactl` 管理虚拟设备）
- `scrcpy` 4.1+（需要原生相机源 `--video-source=camera` 和 Linux 的 `--v4l2-sink`）
- `adb`，且手机已连接（脚本使用 `--select-tcpip`，即：打开无线调试后先 `adb connect <手机IP>:5555`；用 USB 时把脚本里的 `--select-tcpip` 去掉即可）
- 摄像头功能需要 `v4l2loopback-dkms`（见下面安装步骤）；仅用麦克风则不需要
- Android 12+（原生相机直采要求）；任意能装无线调试的手机都可以

## 安装

```bash
git clone https://github.com/<你的用户名>/scrcpy-phone-mic-cam.git
cd scrcpy-phone-mic-cam
./install.sh
```

`install.sh` 会把 `micp` / `micp-device` / `camp` 装到 `~/.local/bin`，并启用常驻虚拟麦克风设备服务（登录自启）。摄像头还要手动执行一次（脚本末尾有提示）：

```bash
# Arch / CachyOS: sudo pacman -S scrcpy android-tools v4l2loopback-dkms
# Debian / Ubuntu: sudo apt install scrcpy adb v4l2loopback-dkms
printf 'v4l2loopback\n' | sudo tee /etc/modules-load.d/v4l2loopback.conf
printf 'options v4l2loopback devices=1 video_nr=10 card_label=PhoneCam exclusive_caps=1\n' | sudo tee /etc/modprobe.d/v4l2loopback.conf
sudo modprobe v4l2loopback
```

## 用法

连接手机（无线调试示例）：

```bash
adb connect <手机IP>:5555        # 例如手机在局域网 192.168.x.x 时填其地址
```

### 麦克风 `micp`

确保电脑里选了麦克风 **PhoneMic-scrcpy**（服务常驻创建，任何时候都在列表里；`micp start` 时会自动设为默认输入，停止后恢复原默认）。

```bash
micp                  # 前台启动, Ctrl+C 停止
micp start -d         # 后台启动
micp stop             # 停止(恢复原默认麦克风; 虚拟设备保留)
micp status           # 查看状态
micp start -d -- --audio-buffer=200   # 透传参数给 scrcpy
micp device-off/on    # 卸载/重建常驻虚拟麦克风设备
```

### 摄像头 `camp`

应用里选摄像头 **PhoneCam**。

```bash
camp                  # 前台启动(默认后摄, 无参数复用上次选择)
camp back -d          # 后摄 1280x720 @60fps
camp front -d         # 前摄(自动旋转摆正)
camp stop             # 停止推流(PhoneCam 设备保留在列表)
camp status           # 查看当前方向/格式
camp list             # 列出手机摄像头 id(0 通常后摄, 1 通常前摄)
camp --size=1920x1080 --fps=30 front -d   # 自定义分辨率/帧率
camp reset [--front|--back]    # 快速重置(见下方注意事项)
camp screen -d        # 回退方案: 镜像屏幕(需手机打开相机 App, 画面含界面)
```

## 注意事项 / 排障

- **OBS 里要用 V4L2 源**：添加源 →「视频采集设备 (V4L2)」→ 选择 PhoneCam。**不要**用「视频采集设备 (PipeWire)」，它走相机门户会反复选空摄像头导致卡住。
- **切换前后摄后画面条纹错乱**：loopback 的分辨率在切换时会变化，OBS 还拿着旧格式读就会条纹。直接跑 `camp reset --front`（或 `--back`）即可一键重新协商（会重启 OBS，录制/推流中不要用）。
- **60fps**：`camp` 默认以 60fps 直采并自动设置设备帧间隔；实际帧率仍受 WiFi 吞吐与手机相机支持限制，OBS 日志偶尔出现 `select timed out` 属抖动，可用 `--fps=30` 换更稳的帧率。
- 虚拟摄像头 `exclusive_caps=1` 表示同一时间只能一个程序打开 `PhoneCam`（scrcpy 写入、一个应用读取），这是预期行为。
- `camp` 也可以只敲 `camp front`/`camp back` 在两种摄之间切换（已在运行时会自动重启推流）。

## 卸载

```bash
camp stop; micp stop
systemctl --user disable --now micp-device.service
rm ~/.local/bin/micp ~/.local/bin/micp-device ~/.local/bin/camp
sudo rm /etc/modprobe.d/v4l2loopback.conf /etc/modules-load.d/v4l2loopback.conf
sudo modprobe -r v4l2loopback   # 可选
```

## 许可

MIT（脚本部分）。scrcpy 本身为 GPLv3，本项目仅为调用它的 shell 脚本。
