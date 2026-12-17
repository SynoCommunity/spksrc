#!/bin/sh
# USB Sync service definition. Data and settings live in SYNOPKG_PKGVAR and survive upgrades.
# The web UI listens on a unix socket only; DSM's nginx serves it at https://<nas>:5001/usbsync/ (see etc/usbsync.mustache).

PATH="${SYNOPKG_PKGDEST}/bin:/usr/bin:/bin:/usr/sbin:/sbin:/usr/syno/bin:${PATH}"
SOCK_DIR="${SYNOPKG_PKGVAR}/run"
SOCK="${SOCK_DIR}/usbsync.sock"
SERVICE_COMMAND="${SYNOPKG_PKGDEST}/bin/usbsync -data ${SYNOPKG_PKGVAR} -listen unix:${SOCK}"
SVC_BACKGROUND=1
SVC_WRITE_PID=1

# nginx workers run as user 'http'. They may pass through the data directory (mode 0710, group http: no listing, and
# settings.json is mode 600) into run/ (mode 2750, group http), where the socket is sc-usbsync:http mode 0660. Other local
# users cannot reach the socket, so DSM's Access Control Profile for /usbsync cannot be bypassed. The package user can
# change these itself because it joins group http (SYSTEM_GROUP in the Makefile).
service_prestart ()
{
    mkdir -p "${SOCK_DIR}"
    rm -f "${SOCK}"
    if ! { chgrp http "${SYNOPKG_PKGVAR}" "${SOCK_DIR}" && chmod 0710 "${SYNOPKG_PKGVAR}" && chmod 2750 "${SOCK_DIR}"; }; then
        echo "Cannot give ${SYNOPKG_PKGVAR} to group http (the package user must be in group http)"
        exit 1
    fi
}
