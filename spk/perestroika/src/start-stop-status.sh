#!/bin/sh
# The package has no daemon: "start" only checks that DSM has Python 3 for the API of the web UI.
FLAG="${SYNOPKG_PKGVAR}/running"

case "$1" in
  start)
    if [ ! -x /usr/bin/python3 ]; then
      [ -n "$SYNOPKG_TEMP_LOGFILE" ] && echo "Perestroika needs Python 3, which this DSM doesn't include." >> "$SYNOPKG_TEMP_LOGFILE"
      exit 1
    fi
    touch "$FLAG"
    exit 0
    ;;
  stop)
    rm -f "$FLAG"
    exit 0
    ;;
  status)
    [ -f "$FLAG" ] && exit 0
    exit 3
    ;;
  *)
    exit 1
    ;;
esac
