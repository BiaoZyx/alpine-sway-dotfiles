#!/bin/sh
# @file    sway-session.sh
# @brief   Sway 会话的统一入口：确保有一个干净的会话 D-Bus 总线，
#          再启动 sway。tty1 (.zprofile) 和 greetd (tuigreet) 都走这里。
#
# 已有 DBUS_SESSION_BUS_ADDRESS 时（例如 Display Manager 已经通过 pam 建立
# 了会话总线）直接复用，不重复起 dbus-run-session。

set -eu

# 会话类型/桌面标识，让 Qt/GTK/程序识别当前是 Wayland sway 会话。
export XDG_SESSION_TYPE=wayland
export XDG_CURRENT_DESKTOP=sway

# 本桌面不使用无障碍（AT-SPI）总线。
export NO_AT_BRIDGE=1

if [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] && command -v dbus-run-session >/dev/null 2>&1; then
    # 没有会话总线时才包装；dbus-run-session 会创建一个独立总线并随 sway 退出回收。
    exec dbus-run-session -- sway
fi

exec sway
