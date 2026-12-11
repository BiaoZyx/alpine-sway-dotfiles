#!/bin/sh
# @file    suspend.sh
# @brief   统一的“睡眠”动作：暂停媒体 -> 锁屏 -> 挂起 -> 唤醒后重启 waybar。
#          供快捷键 $mod+Shift+S、空闲 swayidle、power 菜单共用，
#          避免同一串命令散落在多处。
set -u

# 仅在“空闲触发”的挂起（第一个参数为 idle）时尊重咖啡因；
# 手动 $mod+Shift+S 或电源菜单的挂起应照常执行。
# 注意 caffeine.active 的内容是 on/off（文件不会删除），必须读内容。
if [ "${1:-}" = "idle" ]; then
    state_file="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/caffeine.active"
    if [ -r "$state_file" ] && [ "$(cat "$state_file" 2>/dev/null)" = "on" ]; then
        exit 0
    fi
fi

playerctl pause 2>/dev/null || true
swaylock &
loginctl suspend
~/.config/sway/scripts/restart_waybar.sh
