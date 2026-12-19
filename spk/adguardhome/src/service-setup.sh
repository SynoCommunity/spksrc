ADGUARDHOME="${SYNOPKG_PKGDEST}/bin/adguardhome"
CFG_FILE="${SYNOPKG_PKGVAR}/AdGuardHome.yaml"
PID_FILE="${SYNOPKG_PKGVAR}/adguardhome.pid"
# Keep the setup wizard on the package port. Once configured, use the web
# address from AdGuardHome.yaml so user changes persist across restarts.
if [ ! -f "${CFG_FILE}" ]; then
    WEB_ADDR_ARGS=" --web-addr 0.0.0.0:${SYNOPKG_PKGPORT}"
else
    WEB_ADDR_ARGS=
fi
SERVICE_COMMAND="env ADGUARD_HOME_DEFAULT_WEB_PORT=${SYNOPKG_PKGPORT} ${ADGUARDHOME}${WEB_ADDR_ARGS} --no-check-update --config ${CFG_FILE} --pidfile ${PID_FILE} --logfile ${LOG_FILE} --work-dir ${SYNOPKG_PKGVAR}"
SVC_BACKGROUND=y
CAP_FILE="/var/packages/${SYNOPKG_PKGNAME:-adguardhome}/scripts/capabilities.sha256"

wait_for_capabilities () {
    # DSM 6 has no setcap and runs the service as root.
    [ "$(id -u)" -eq 0 ] && return 0

    # The install guard applies the capabilities after the package files are in
    # place and records the binary hash it handled. Wait for that marker before
    # launching, so a fresh install or upgrade does not fail on port 53.
    hash=$(sha256sum "${ADGUARDHOME}" 2>/dev/null | cut -d' ' -f1)
    i=0
    while [ "${i}" -lt 60 ]; do
        [ -f "${CAP_FILE}" ] && [ "$(cat "${CAP_FILE}" 2>/dev/null)" = "${hash}" ] && return 0
        i=$((i + 1))
        sleep 1
    done
    return 1
}

service_prestart () {
    if ! wait_for_capabilities; then
        echo "AdGuard Home capabilities were not applied; run adguardhome-fix from SSH."
        exit 1
    fi
}

service_postinst () {
    chmod 700 "${SYNOPKG_PKGVAR}"
    install -d -m 700 "${SYNOPKG_PKGVAR}/data"
}
