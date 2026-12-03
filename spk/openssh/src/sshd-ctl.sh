#!/bin/sh
# Start/stop/status for the OpenSSH package sshd. Must be run as root, e.g. from
# a Task Scheduler "Boot-up" task:
#   /var/packages/openssh/target/share/sshd-ctl.sh start
PKG=/var/packages/openssh
TARGET="${PKG}/target"
VAR="${PKG}/var"
ETC="${VAR}/etc"
CFG="${ETC}/sshd_config"
PID="${VAR}/sshd.pid"
SSHD="${TARGET}/sbin/sshd"

[ "$(id -u)" = 0 ] || { echo "must run as root" >&2; exit 1; }

is_running() { [ -f "${PID}" ] && kill -0 "$(cat "${PID}")" 2>/dev/null; }

case "$1" in
start)
    is_running && { echo "already running"; exit 0; }
    mkdir -p "${ETC}" "${TARGET}/var/empty"
    chown root:root "${TARGET}/var/empty"; chmod 755 "${TARGET}/var/empty"
    [ -f "${ETC}/ssh_host_ed25519_key" ] || \
        "${TARGET}/bin/ssh-keygen" -q -t ed25519 -N "" -f "${ETC}/ssh_host_ed25519_key"
    [ -f "${CFG}" ] || sed "s|@VAR@|${VAR}|g" "${TARGET}/share/sshd_config.tpl" > "${CFG}"
    "${SSHD}" -t -f "${CFG}" || exit 1
    "${SSHD}" -f "${CFG}"
    ;;
stop)
    is_running && kill "$(cat "${PID}")"
    ;;
status)
    is_running && echo "running (pid $(cat "${PID}"))" || { echo "stopped"; exit 3; }
    ;;
*)
    echo "usage: $0 start|stop|status" >&2; exit 2
    ;;
esac
