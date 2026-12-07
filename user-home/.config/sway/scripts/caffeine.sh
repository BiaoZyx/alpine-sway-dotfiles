#!/bin/sh
# @file    caffeine.sh
# @brief   “咖啡因”开关：阻止空闲睡眠（锁屏/挂起），用于演示、下载等场景。
#          用 elogind-inhibit 持有 idle inhibitor，开关状态存在 XDG_RUNTIME_DIR。
#          与 waybar 的 idle_inhibitor 模块独立：模块反映的是 sway IPC 的
#          inhibitor，而这里用的是 logind 的 inhibitor，两者都是有效阻止睡眠。
set -eu

RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
STATE="$RUNTIME_DIR/caffeine.active"
PIDFILE="$RUNTIME_DIR/caffeine.pid"

start() {
    if [ -f "$PIDFILE" ] && kill -0 "$(cat "$PIDFILE" 2>/dev/null)" 2>/dev/null; then
        return 0
    fi
    # 用 sleep infinity 作为被 inhibit 的进程；elogind-inhibit 随它退出而释放锁。
    elogind-inhibit --what=idle --who=QuickZsh --why='caffeine (manual)' --mode=block \
        sleep infinity >/dev/null 2>&1 &
    echo $! >"$PIDFILE"
    printf 'on' >"$STATE"
    pkill -SIGRTMIN+9 -x waybar 2>/dev/null || true
    notify-send -t 3000 -a caffeine '咖啡因已开启' '空闲睡眠已阻止' 2>/dev/null || true
}

stop() {
    if [ -f "$PIDFILE" ]; then
        pid=$(cat "$PIDFILE" 2>/dev/null || printf '')
        [ -n "$pid" ] && kill "$pid" 2>/dev/null || true
        # elogind-inhibit 是 sleep 的父进程，一起清理
        pkill -TERM -P "$pid" 2>/dev/null || true
        rm -f "$PIDFILE"
    fi
    printf 'off' >"$STATE"
    pkill -SIGRTMIN+9 -x waybar 2>/dev/null || true
    notify-send -t 3000 -a caffeine '咖啡因已关闭' '空闲睡眠恢复正常' 2>/dev/null || true
}

if [ -f "$STATE" ] && [ "$(cat "$STATE")" = "on" ]; then
    stop
else
    start
fi
