#!/bin/sh
# Scheduled tasks of demoscheduledtask, like an init.d script: "start" at boot-up
# (SCHEDULED_TASK_BOOTUP), "stop" at shutdown (SCHEDULED_TASK_SHUTDOWN). The framework
# hands the argument over as "set -- start" ahead of this text, which is the task command.
PKG=demoscheduledtask
PKG_USER=sc-$PKG
VAR=/var/packages/$PKG/var
# DSM 6 keeps the package's data under target/var
[ -d "$VAR" ] || VAR=/var/packages/$PKG/target/var

# Appends a line to the log. Run by root, it goes to the package's log in
# /var/log/packages, where the installer writes too, in the same date format: a root
# folder outside the package, so the line of the shutdown task the uninstall wizard
# starts outlives the package's files (gone at once on DSM 6), and root writes nothing
# into a folder the package user owns. Run by another user, to the package's own log.
LOG=/var/log/packages/$PKG.log
# DSM refuses a percent sign in a task command: the date format builds it.
P=$(printf '\045')
log() {
    line="$(date "+${P}Y/${P}m/${P}d ${P}H:${P}M:${P}S")	scheduled task: $1 by $(id -un) (uid $(id -u)), kernel $(uname -r)"
    if [ "$(id -u)" = 0 ]; then
        mkdir -p /var/log/packages
        echo "$line" >> "$LOG"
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
    postinstall)
        # Run once by the install guard after the package files are installed.
        log "postinstall"
        ;;
    *)
        echo "usage: $0 start|stop" >&2
        exit 1
        ;;
esac
exit 0
