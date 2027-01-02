#!/bin/sh
# Driftwall has no daemon: the desktop part runs in the browser and calls ui/api.cgi.
# DSM starts the desktop part only while the package runs, so start and stop
# just keep the state in a flag file.

FLAG="${SYNOPKG_PKGVAR}/enabled"

case "$1" in
    start)
        touch "${FLAG}"
        exit 0
        ;;
    stop)
        rm -f "${FLAG}"
        exit 0
        ;;
    status)
        [ -f "${FLAG}" ] && exit 0
        exit 3
        ;;
    log)
        exit 1
        ;;
    *)
        exit 1
        ;;
esac
