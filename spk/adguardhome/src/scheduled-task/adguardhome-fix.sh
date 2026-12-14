#!/bin/sh
# Apply the capabilities AdGuard Home needs to bind DNS on port 53. Run by root
# from the install guard after the package is installed and from the boot-up
# task at every boot.

PKG_NAME=adguardhome
PKG_DIR=/var/packages/${PKG_NAME}
BIN="${PKG_DIR}/target/bin/adguardhome"
CAPS="CAP_NET_BIND_SERVICE=+eip CAP_NET_RAW=+eip"
CAP_FILE="${PKG_DIR}/var/capabilities.sha256"
LOG=/var/log/packages/${PKG_NAME}.log
TASK="${1:-boot}"
FORCE_RESTART=0
[ "${TASK}" = restart ] && FORCE_RESTART=1

case "${TASK}" in
    boot|restart) ;;
    *)
        echo "usage: $0 boot|restart" >&2
        exit 2
        ;;
esac

log() {
    [ "$(id -u)" = 0 ] || return 0
    mkdir -p /var/log/packages
    echo "$(date "+%Y/%m/%d %H:%M:%S")	adguardhome scheduled task (${TASK}): $*" >> "${LOG}"
}

[ -f "${BIN}" ] || { log "missing ${BIN}"; exit 1; }

SETCAP=$(command -v setcap || echo /usr/sbin/setcap)
GETCAP=$(command -v getcap || echo /usr/sbin/getcap)
BEFORE=$("${GETCAP}" "${BIN}" 2>/dev/null)
if ! "${SETCAP}" "${CAPS}" "${BIN}"; then
    log "failed to set capabilities on ${BIN}"
    exit 1
fi
AFTER=$("${GETCAP}" "${BIN}" 2>/dev/null)
case "${AFTER}" in
    *cap_net_bind_service*cap_net_raw*|*cap_net_raw*cap_net_bind_service*) ;;
    *) log "failed to verify capabilities on ${BIN}: ${AFTER:-none}"; exit 1 ;;
esac

changed=0
[ "${BEFORE}" = "${AFTER}" ] || changed=1
mkdir -p "${PKG_DIR}/var"
sha256sum "${BIN}" | cut -d' ' -f1 > "${CAP_FILE}"
chmod 644 "${CAP_FILE}"
log "applied network capabilities; ${changed} change(s)"

# The package start waits for these capabilities before it launches AdGuard
# Home, so the install/upgrade boot task must not restart it from the install.
# Only the manual fallback restarts, after a user explicitly asks for it.
if [ "${FORCE_RESTART}" -eq 1 ]; then
    log "restarting ${PKG_NAME} after applying capabilities"
    if ! synopkg restart "${PKG_NAME}" >/dev/null 2>&1; then
        log "failed to restart ${PKG_NAME}"
        exit 1
    fi
fi
