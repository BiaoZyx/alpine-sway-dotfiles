#!/bin/sh
# @file    suspend.sh
# @brief   统一的“睡眠”动作：暂停媒体 -> 锁屏 -> 挂起 -> 唤醒后重启 waybar。
#          供快捷键 $mod+Shift+S、空闲 swayidle、power 菜单共用，
#          避免同一串命令散落在多处。
set -u

playerctl pause 2>/dev/null || true
swaylock &
loginctl suspend
~/.config/sway/scripts/restart_waybar.sh
