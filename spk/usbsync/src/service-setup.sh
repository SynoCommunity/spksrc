#!/bin/sh
# USB Sync service definition. Data and settings live in SYNOPKG_PKGVAR and survive upgrades.
# DSM 7.2+: the web UI listens on a unix socket only; DSM's nginx serves it at https://<nas>:5001/usbsync/ (see etc/usbsync.mustache).
# DSM 7.0/7.1 have no web-config for packages, so there USB Sync serves HTTPS itself on port 8765 (self-signed certificate
# in var/tls; the package declares the port for the DSM firewall).

PATH="${SYNOPKG_PKGDEST}/bin:/usr/bin:/bin:/usr/sbin:/sbin:/usr/syno/bin:${PATH}"
SOCK_DIR="${SYNOPKG_PKGVAR}/run"
SOCK="${SOCK_DIR}/usbsync.sock"

# Web-config build? Only packages built for DSM 7.2+ carry etc/usbsync.mustache (and can only install there). Deciding by
# the build rather than by the running DSM also keeps a DSM 7.0/7.1 build that is installed on a newer DSM on port 8765,
# where its firewall entry and menu link point, instead of on a socket nothing forwards to.
use_web_config ()
{
    [ -f "${SYNOPKG_PKGDEST}/etc/usbsync.mustache" ]
}

if use_web_config; then
    SERVICE_COMMAND="${SYNOPKG_PKGDEST}/bin/usbsync -data ${SYNOPKG_PKGVAR} -listen unix:${SOCK}"
else
    SERVICE_COMMAND="${SYNOPKG_PKGDEST}/bin/usbsync -data ${SYNOPKG_PKGVAR} -listen :8765 -tls-dir ${SYNOPKG_PKGVAR}/tls"
fi
SVC_BACKGROUND=1
SVC_WRITE_PID=1

# nginx workers run as user 'http'. They may pass through the data directory (mode 0710, group http: no listing, and
# settings.json is mode 600) into run/ (mode 2750, group http), where the socket is sc-usbsync:http mode 0660. Other local
# users cannot reach the socket, so DSM's Access Control Profile for /usbsync cannot be bypassed. The package user can
# change these itself because it joins group http (SYSTEM_GROUP in the Makefile).
service_prestart ()
{
    use_web_config || return 0
    mkdir -p "${SOCK_DIR}"
    rm -f "${SOCK}"
    if ! { chgrp http "${SYNOPKG_PKGVAR}" "${SOCK_DIR}" && chmod 0710 "${SYNOPKG_PKGVAR}" && chmod 2750 "${SOCK_DIR}"; }; then
        echo "Cannot give ${SYNOPKG_PKGVAR} to group http (the package user must be in group http)"
        exit 1
    fi
}
