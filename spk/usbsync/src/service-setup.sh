#!/bin/sh
# USB Sync service definition, replaces the former start-stop-status script.
# Data and settings live in SYNOPKG_PKGVAR and survive upgrades.

PATH="${SYNOPKG_PKGDEST}/bin:/usr/bin:/bin:/usr/sbin:/sbin:/usr/syno/bin:${PATH}"
SERVICE_COMMAND="${SYNOPKG_PKGDEST}/bin/usbsync -data ${SYNOPKG_PKGVAR} -listen :8765"
SVC_BACKGROUND=1
SVC_WRITE_PID=1
PID_FILE="${SYNOPKG_PKGVAR}/usbsync.pid"
LOG_FILE="${SYNOPKG_PKGVAR}/usbsync.log"

# Runs before the service starts: log trim and optional settings file
service_prestart ()
{
    # keep the log under 1 MB, trimming to the last 256 KB
    if [ -f "${LOG_FILE}" ] && [ "$(wc -c < "${LOG_FILE}")" -gt 1048576 ]; then
        tail -c 262144 "${LOG_FILE}" > "${LOG_FILE}.tmp" && mv "${LOG_FILE}.tmp" "${LOG_FILE}"
    fi
    if [ -f "${SYNOPKG_PKGVAR}/usbsync.env" ]; then
        . "${SYNOPKG_PKGVAR}/usbsync.env"
    fi
    export SYNOPKG_PKGVAR SYNOPKG_PKGNAME="usbsync"
}
