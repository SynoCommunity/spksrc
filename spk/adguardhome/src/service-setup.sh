ADGUARDHOME="${SYNOPKG_PKGDEST}/bin/adguardhome"
CFG_FILE="${SYNOPKG_PKGVAR}/AdGuardHome.yml"
PID_FILE="${SYNOPKG_PKGVAR}/adguardhome.pid"
WEB_UI="0.0.0.0:${SYNOPKG_PKGPORT}"
SERVICE_COMMAND="env ADGUARD_HOME_DEFAULT_WEB_PORT=${SYNOPKG_PKGPORT} ${ADGUARDHOME} --web-addr ${WEB_UI} --config ${CFG_FILE} --pidfile ${PID_FILE} --logfile ${LOG_FILE} --work-dir ${SYNOPKG_PKGVAR}"
SVC_BACKGROUND=y
CAP_FILE="${SYNOPKG_PKGVAR}/capabilities.sha256"

wait_for_capabilities () {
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