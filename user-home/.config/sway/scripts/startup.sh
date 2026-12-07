#!/bin/sh
# @file    startup.sh
# @author  BiaoZyx
# @email   BiaoZyx@outlook.com
# @date    2026-08-26
# @brief   会话服务启动脚本。会话总线由 sway-session.sh (dbus-run-session)
#          提供；这里只负责：清理残留 -> 启动音频/输入法/剪切板 -> 启动
#          waybar 与布局监听的守护。waybar 本体由 sway 的 bar 指令管理。

set -u

# 本桌面不使用无障碍（AT-SPI）总线，避免会话服务把它拉起来。
export NO_AT_BRIDGE=1

# 输入法环境变量必须放在这里（sway exec 阶段），
# 这样之后启动的 waybar / fnott / 剪切板等都会继承。
export QT_IM_MODULE=fcitx
export XMODIFIERS=@im=fcitx
export SDL_IM_MODULE=fcitx
# export GTK_IM_MODULE=fcitx  # 需要 GTK 输入法时再启用

# waybar 的 pulseaudio 模块在 PulseAudio 不可达时会快速重试并泄漏 FD，
# 软上限 1024 很快耗尽。硬上限通常是 4096，这里尽可能提高。
ulimit -n 4096 2>/dev/null || true

RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"

# ------------------------------
# 1. 清理上一会话残留
#    新路径下 dbus-run-session 每次都是全新总线，但 pipewire/fcitx5 等
#    进程不依赖总线存活，仍可能残留。清掉它们再重建，避免假“已启动”。
#    注意：不碰 swaymsg（layout_watcher 依赖它的订阅）、不碰 waybar
#    （由 sway 的 bar 指令管理）、不碰 dbus-daemon（会话总线）。
# ------------------------------
for name in pipewire pipewire-pulse wireplumber fnott fcitx5; do
    pkill -TERM -x "$name" 2>/dev/null || true
done
pkill -TERM -f '[l]ayout_watcher.sh' 2>/dev/null || true
pkill -TERM -f 'wl-paste --watch cliphist store' 2>/dev/null || true

# 清理上一会话遗留的 D-Bus 会话级 helper，避免每次登录越叠越多。
for pat in 'at-spi-bus-launcher' 'at-spi2-registryd' 'xdg-desktop-portal' 'gvfsd'; do
    pkill -TERM -f "$pat" 2>/dev/null || true
done

# 给 TERM 一点生效时间；顽固的 layout_watcher 用 KILL 兜底。
sleep 1
pkill -KILL -f '[l]ayout_watcher.sh' 2>/dev/null || true

# 旧音频进程若没来得及清理 socket 文件，会让下面的 [ -S ] 判断误以为还在。
# 只删没有进程占用的 socket；有进程占用的保留。
for sock in pipewire-0 pulse/native; do
    if [ -S "$RUNTIME_DIR/$sock" ] && ! fuser "$RUNTIME_DIR/$sock" >/dev/null 2>&1; then
        rm -f "$RUNTIME_DIR/$sock"
    fi
done

# ------------------------------
# 2. 启动音频服务（按 socket 判断，确保真正在当前会话可用）
# ------------------------------
if command -v rtkitctl >/dev/null 2>&1; then
    rtkitctl --start >/dev/null 2>&1 || true
fi

if [ ! -S "$RUNTIME_DIR/pipewire-0" ]; then
    pipewire &
    i=0
    while [ "$i" -lt 30 ] && [ ! -S "$RUNTIME_DIR/pipewire-0" ]; do
        sleep 0.2
        i=$((i + 1))
    done
fi
if [ ! -S "$RUNTIME_DIR/pulse/native" ]; then
    pipewire-pulse &
    i=0
    while [ "$i" -lt 30 ] && [ ! -S "$RUNTIME_DIR/pulse/native" ]; do
        sleep 0.2
        i=$((i + 1))
    done
fi
if ! pgrep -x wireplumber >/dev/null 2>&1; then
    wireplumber &
fi
# wayland-pipewire-idle-inhibit 由 config.d/idle.sway 启动，不重复。

# ------------------------------
# 3. 启动其余会话服务
# ------------------------------
~/.config/waybar/scripts/layout_watcher.sh &   # 布局指示刷新
fcitx5 -d &                                   # 输入法
wl-paste --watch cliphist store &             # 剪切板
~/.config/sway/scripts/waybar_daemon.sh &     # waybar 意外退出时的兜底
fnott &                                       # 通知服务
