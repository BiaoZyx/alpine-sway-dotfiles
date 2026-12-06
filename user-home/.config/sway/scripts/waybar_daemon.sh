#!/bin/sh
# @file    waybar_daemon.sh
# @brief   waybar 兜底守护：waybar 若是自己启动失败/中途退出（不是 sway
#          通过 bar 指令管理的那个），sway 不会把它拉回来。此脚本只做一件事：
#          发现没有 waybar 时用 swaymsg exec 补启一个，带日志与防风暴。
#          正常启动时 sway 的 bar 指令已经拉起了 waybar，这里会安静退出。
set -u

RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
LOG="$RUNTIME_DIR/waybar.log"

# 等 sway IPC 就绪
i=0
while [ "$i" -lt 50 ] && ! swaymsg -t get_version >/dev/null 2>&1; do
    sleep 0.2
    i=$((i + 1))
done
if ! swaymsg -t get_version >/dev/null 2>&1; then
    exit 0
fi

# 给 sway 的 bar 指令一点时间先启动 waybar。
sleep 3

# 防风暴：每次补启后等 5 秒再检查，避免配置错误时疯狂重启。
while :; do
    if ! pgrep -x waybar >/dev/null 2>&1; then
        printf '%s waybar missing, relaunching via swaymsg\n' \
            "$(date '+%F %T')" >>"$LOG"
        swaymsg exec waybar >>"$LOG" 2>&1 || true
        sleep 5
    else
        sleep 3
    fi

    # sway 退出后守护也退出，避免会话结束后残留。
    if ! swaymsg -t get_version >/dev/null 2>&1; then
        i=0
        while [ "$i" -lt 10 ] && ! swaymsg -t get_version >/dev/null 2>&1; do
            sleep 1
            i=$((i + 1))
        done
        if ! swaymsg -t get_version >/dev/null 2>&1; then
            exit 0
        fi
    fi
done
