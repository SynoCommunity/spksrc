#!/bin/sh
# Scheduled tasks of demoscheduledtask, like an init.d script: "start" at boot-up
# (SCHEDULED_TASK_BOOTUP), "stop" at shutdown (SCHEDULED_TASK_SHUTDOWN). The framework
# hands the argument over as "set -- start" ahead of this text, which is the task command.
PKG=demoscheduledtask
PKG_USER=sc-$PKG
VAR=/var/packages/$PKG/var
# DSM 6 keeps the package's data under target/var
[ -d "$VAR" ] || VAR=/var/packages/$PKG/target/var

# Appends a line to the log. Run by root, it goes to /var/log/packages, where DSM keeps
# the packages' logs, a root folder outside the package: it outlives an uninstall, so the
# line of the shutdown task the uninstall wizard starts is not lost when the package's
# files go (at once on DSM 6), and root writes nothing into a folder the package user
# owns. Its own file, beside the installer's <package>.log. Run by another user, to the
# package log.
LOG=/var/log/packages/$PKG-tasks.log
log() {
    line="$(date) $1 by $(id -un) (uid $(id -u)), kernel $(uname -r)"
    if [ "$(id -u)" = 0 ]; then
        mkdir -p /var/log/packages
        echo "$line" >> "$LOG"
        chmod 644 "$LOG"
    elif [ -d "$VAR" ]; then
        echo "$line" >> "$VAR/scheduled-task.log"
    fi
    synodsmnotify @administrators "Demo Scheduled Task" "$line" 2>/dev/null
}

case "$1" in
    start)
        # From the install wizard it runs before the package exists: wait for it in
        # the background, immune to hangups, so neither the wizard nor Task Scheduler
        # waits for this script.
        (
            trap '' HUP
            i=0
            while [ ! -f /var/packages/$PKG/INFO ] || [ ! -d "$VAR" ]; do
                i=$((i + 1)); [ $i -gt 120 ] && exit 0
                sleep 5
                [ -d /var/packages/$PKG/var ] && VAR=/var/packages/$PKG/var
                [ -d /var/packages/$PKG/target/var ] && VAR=/var/packages/$PKG/target/var
            done
            log "start"
        ) </dev/null >/dev/null 2>&1 &
        ;;
    stop)
        # At shutdown, and from the uninstall wizard as the package goes away.
        log "stop"
        ;;
    *)
        echo "usage: $0 start|stop" >&2
        exit 1
        ;;
esac
exit 0
