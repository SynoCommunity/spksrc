#!/bin/sh
# Root scheduled task of demoroottask (ROOT_SCHEDULED_TASK): this text is the task command,
# run by root at every boot and once from the install and upgrade wizards.
PKG=demoroottask
PKG_USER=sc-$PKG

# From the install wizard it runs before the package exists: wait for it, detached,
# so neither the wizard nor Task Scheduler waits for this script.
setsid /bin/sh -c '
    PKG=$1 ; PKG_USER=$2
    VAR=/var/packages/$PKG/var
    i=0
    while [ ! -f /var/packages/$PKG/INFO ] || [ ! -d "$VAR" ] ; do
        i=$((i + 1)) ; [ $i -gt 120 ] && exit 0
        sleep 5
    done
    line="$(date) root scheduled task ran as uid $(id -u), kernel $(uname -r)"
    # Root writes nothing into a folder the package user owns: a symlink there would
    # send the write anywhere. The package user appends the line.
    echo "$line" | su -s /bin/sh "$PKG_USER" -c "cat >> $VAR/root-task.log"
    synodsmnotify @administrators "Demo Root Task" "The root scheduled task ran: $line" 2>/dev/null
' demoroottask "$PKG" "$PKG_USER" </dev/null >/dev/null 2>&1 &
exit 0
