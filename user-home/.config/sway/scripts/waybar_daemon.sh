#!/bin/sh
# @file    waybar_daemon.sh
# @brief   waybar 兜底守护：确保有且只有一个 waybar，且是由 sway bar 指令
#          管理的那个（命令行带 "-b bar-0"）。sway 管理的好处是 reload 会
#          自动重启；此脚本只负责 waybar 意外退出时补启，以及清理多余的
#          普通实例，避免顶栏出现两条。
set -u

RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
LOG="$RUNTIME_DIR/waybar.log"
BAR_ID="bar-0"

# 等 sway IPC 就绪
i=0
while [ "$i" -lt 50 ] && ! swaymsg -t get_version >/dev/null 2>&1; do
    sleep 0.2
    i=$((i + 1))
done
if ! swaymsg -t get_version >/dev/null 2>&1; then
    exit 0
fi

# 清掉所有不是 sway 管理的 waybar（命令行不含 "-b <BAR_ID>"）。
cleanup_strays() {
    for p in $(pgrep -x waybar 2>/dev/null); do
        cmd=$(tr '\0' ' ' < "/proc/$p/cmdline" 2>/dev/null || printf '')
        case "$cmd" in
            *"-b $BAR_ID"*) ;;
            *)
                printf '%s removing stray waybar (pid=%s)\n' \
                    "$(date '+%F %T')" "$p" >>"$LOG"
                kill -TERM "$p" 2>/dev/null || true
                ;;
        esac
    done
}

# 给 sway 的 bar 指令一点时间先启动受管理的 waybar。
sleep 3

while :; do
    cleanup_strays

    if ! pgrep -f "waybar -b $BAR_ID" >/dev/null 2>&1; then
        printf '%s managed waybar missing, relaunching via swaymsg\n' \
            "$(date '+%F %T')" >>"$LOG"
        swaymsg exec "waybar -b $BAR_ID" >>"$LOG" 2>&1 || true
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
            printf '%s sway gone, waybar daemon exiting\n' "$(date '+%F %T')" >>"$LOG"
            exit 0
        fi
    fi
done
