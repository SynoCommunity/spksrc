#!/bin/sh
# Dark Mode for DSM: package start, stop and status. There is no daemon:
# starting rebuilds the dark stylesheet in the background and marks the theme
# as active. DSM starts the desktop part (taskbar button, user choice) only
# while the package runs; stopping the package turns the theme off.

# DSM 6 does not set SYNOPKG_PKGVAR.
VAR="${SYNOPKG_PKGVAR:-${SYNOPKG_PKGDEST}/var}"
FLAG="${VAR}/enabled"

case "$1" in
    start)
        mkdir -p "${VAR}"
        touch "${FLAG}"
        # At boot the web server may still be starting: allow retries.
        if command -v setsid >/dev/null 2>&1; then
            setsid "${SYNOPKG_PKGDEST}/bin/darkmode-regen" 30 </dev/null >/dev/null 2>&1 &
        else
            nohup "${SYNOPKG_PKGDEST}/bin/darkmode-regen" 30 </dev/null >/dev/null 2>&1 &
        fi
        exit 0
        ;;
    stop)
        rm -f "${FLAG}"
        # DSM keeps linking ui/style.css while the package is stopped: leave
        # an empty dark block there (the next start rebuilds the theme).
        "${SYNOPKG_PKGDEST}/bin/darkmode-regen" --off
        exit 0
        ;;
    status)
        [ -f "${FLAG}" ] && exit 0
        exit 3
        ;;
    log)
        echo "${VAR}/regen.log"
        exit 0
        ;;
    *)
        exit 1
        ;;
esac
