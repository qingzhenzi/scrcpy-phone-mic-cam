#!/usr/bin/env bash
# 安装 micp / micp-device / camp 及常驻虚拟麦克风服务
set -euo pipefail
cd "$(dirname "$0")"

mkdir -p ~/.local/bin ~/.config/systemd/user
install -m755 micp micp-device camp ~/.local/bin/
install -m644 systemd/micp-device.service ~/.config/systemd/user/

systemctl --user daemon-reload
systemctl --user enable --now micp-device.service

echo "[install] 已安装: ~/.local/bin/{micp,micp-device,camp}"
echo "[install] 虚拟麦克风服务: $(systemctl --user is-active micp-device.service)"

missing=()
for c in scrcpy adb pactl; do command -v "$c" >/dev/null 2>&1 || missing+=("$c"); done
command -v v4l2-ctl >/dev/null 2>&1 || echo "[install] 提示: 未找到 v4l2-ctl (v4l-utils)，camp 状态/格式检测会降级，可选安装"
[ ${#missing[@]} -gt 0 ] && echo "[install] 警告: 未找到命令 ${missing[*]}，请先安装 scrcpy、android-tools(adb)、pipewire-pulse 后再使用(见 README)"
echo
echo "摄像头功能还需一次性配置 v4l2loopback(见 README):"
cat <<'EOF'
  # Arch/CachyOS: sudo pacman -S scrcpy android-tools v4l2loopback-dkms
  # Debian/Ubuntu: sudo apt install scrcpy adb v4l2loopback-dkms
  printf 'v4l2loopback\n' | sudo tee /etc/modules-load.d/v4l2loopback.conf
  printf 'options v4l2loopback devices=1 video_nr=10 card_label=PhoneCam exclusive_caps=1\n' | sudo tee /etc/modprobe.d/v4l2loopback.conf
  sudo modprobe v4l2loopback
EOF
echo
echo "连接手机后使用: adb connect <手机IP>:5555, 然后 micp start -d / camp back -d"
