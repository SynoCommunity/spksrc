#!/bin/sh
# DSM 7 scheduled tasks of OpenSSH, run by root (SCHEDULED_TASK_BOOTUP, _SHUTDOWN):
#   start <version>  at boot-up, and from the install and upgrade wizards
#   stop             at shutdown, and from the uninstall wizard
# The framework puts "set -- <arguments>" ahead of this text, which is the task
# command: /bin/sh, and no percent sign (DSM refuses it in a task command).
#
# sshd must run as root, but the package user owns the package's files. Before
# starting sshd, start makes the package folder (binaries, libraries) and the
# configuration folder root-owned, so that the package user cannot change what root
# runs or reads. stop hands the configuration folder back to the package user, so
# that the uninstall wizard can erase it.
PKG=openssh
PKG_USER=sc-$PKG
TARGET=/var/packages/$PKG/target
ETC=/var/packages/$PKG/var/etc
SSHD=$TARGET/sbin/sshd
LOG=/var/log/packages/$PKG.log

log() {
    mkdir -p /var/log/packages
    echo "$(date) scheduled task: $1" >> "$LOG"
}

# The pids of this package's sshd listener, found by its command line: the pid file
# may be gone at uninstall. "sshd: <command> [listener] ..." once it runs.
sshd_pids() {
    for d in /proc/[0-9]*; do
        case "$({ tr '\0' ' ' < "$d/cmdline"; } 2>/dev/null)" in
            *"$SSHD -f "*) echo "${d#/proc/}" ;;
        esac
    done
}

sshd_stop() {
    pids=$(sshd_pids)
    [ -n "$pids" ] || return 0
    kill $pids 2>/dev/null
    i=0
    while [ -n "$(sshd_pids)" ] && [ $i -lt 10 ]; do
        sleep 1; i=$((i + 1))
    done
    log "sshd stopped"
}

# Makes the package folder and the configuration folder root-owned. Refuses a
# package folder outside @appstore, and symbolic or hard links in the configuration
# folder, which would make root read or write another file.
protect() {
    appstore=$(readlink -f "$TARGET")
    case "$appstore" in
        /volume*/@appstore/$PKG) ;;
        *) log "refused: $TARGET resolves to '$appstore'"; return 1 ;;
    esac
    chown -hR root:root "$appstore" && chmod -R go-w "$appstore" || return 1
    mkdir -p "$TARGET/var/empty" && chmod 755 "$TARGET/var/empty" || return 1

    if [ -L "$ETC" ] || [ -n "$(find "$ETC" -mindepth 1 \( -type l -o \( -type f -links +1 \) \) 2>/dev/null)" ]; then
        log "refused: $ETC is or holds a symbolic or hard link"
        return 1
    fi
    mkdir -p "$ETC" && chown -hR root:root "$ETC" && chmod -R go-w "$ETC"
}

start() {
    protect || return 1
    [ -f "$ETC/ssh_host_ed25519_key" ] || \
        "$TARGET/bin/ssh-keygen" -q -t ed25519 -N "" -f "$ETC/ssh_host_ed25519_key" || return 1
    [ -f "$ETC/sshd_config" ] || \
        sed "s|@VAR@|/var/packages/$PKG/var|g" "$TARGET/share/sshd_config.tpl" > "$ETC/sshd_config" || return 1
    if ! out=$("$SSHD" -t -f "$ETC/sshd_config" 2>&1); then
        log "refused: invalid $ETC/sshd_config: $out"
        return 1
    fi
    sshd_stop
    "$SSHD" -f "$ETC/sshd_config" && log "sshd started ($(grep '^version=' /var/packages/$PKG/INFO))"
}

case "$1" in
    start)
        # From the install and upgrade wizards it runs before the package (or its new
        # version) is installed: wait for it in the background, immune to hangups, so
        # that neither the wizard nor Task Scheduler waits for this script. Without a
        # version (run by hand), any installed version will do.
        (
            trap '' HUP
            i=0
            until [ -x "$SSHD" ] && { [ -z "$2" ] || grep -qx "version=\"$2\"" /var/packages/$PKG/INFO 2>/dev/null; }; do
                i=$((i + 1)); [ $i -gt 120 ] && { log "gave up waiting for $PKG $2"; exit 1; }
                sleep 5
            done
            # Let the installer finish once it had to be waited for
            [ $i -gt 0 ] && sleep 10
            start || log "sshd not started"
        ) </dev/null >/dev/null 2>&1 &
        ;;
    stop)
        # At shutdown, and from the uninstall wizard while the package's files go:
        # nothing here reads them.
        sshd_stop
        if [ -n "$(find "$ETC" -maxdepth 0 -type d -user 0 2>/dev/null)" ]; then
            chown -hR "$PKG_USER" "$ETC"
        fi
        ;;
    *)
        echo "usage: $0 start [version] | stop" >&2
        exit 1
        ;;
esac
exit 0
