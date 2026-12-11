#!/bin/sh
# USB Sync service definition. Data and settings live in SYNOPKG_PKGVAR and survive upgrades.

PATH="${SYNOPKG_PKGDEST}/bin:/usr/bin:/bin:/usr/sbin:/sbin:/usr/syno/bin:${PATH}"
SERVICE_COMMAND="${SYNOPKG_PKGDEST}/bin/usbsync -data ${SYNOPKG_PKGVAR} -listen :8765"
SVC_BACKGROUND=1
SVC_WRITE_PID=1
