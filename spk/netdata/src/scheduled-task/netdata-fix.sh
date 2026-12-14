#!/bin/sh
# Apply the root ownership and setuid mode Netdata needs for its privileged
# plugins. Run by root from the install guard after the package is installed and
# from the boot-up task at every boot; it does not use sudo and does not depend
# on a file the package user can modify.

PKG_NAME=netdata
PKG_DIR=/var/packages/${PKG_NAME}
PLUGIN_DIR=${PKG_DIR}/target/usr/libexec/netdata/plugins.d
PLUGINS="apps.plugin systemd-journal.plugin local-listeners network-viewer.plugin ndsudo ipmi.plugin"
LOG=/var/log/packages/netdata.log
TASK="${1:-boot}"
FORCE_RESTART=0
[ "${TASK}" = restart ] && FORCE_RESTART=1
P=$(printf '\045')
STAT_FORMAT="${P}U:${P}G ${P}a"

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
    line="$(date "+${P}Y/${P}m/${P}d ${P}H:${P}M:${P}S")	netdata scheduled task (${TASK}): $*"
    echo "$line" >> "${LOG}"
}

if [ ! -d "${PLUGIN_DIR}" ]; then
    log "missing plugin directory ${PLUGIN_DIR}"
    exit 1
fi

changed=0
failed=0
missing=0
for PLUGIN in ${PLUGINS}; do
    FILE="${PLUGIN_DIR}/${PLUGIN}"
    if [ ! -f "${FILE}" ]; then
        log "missing ${PLUGIN}"
        missing=$((missing + 1))
        continue
    fi

    MODE=4750
    # local-listeners is executed unprivileged by the go.d service discovery
    # discoverer, so it still needs world-execute to be spawnable.
    [ "${PLUGIN}" = "local-listeners" ] && MODE=4755
    EXPECTED="root:synocommunity ${MODE}"
    BEFORE=$(stat -c "${STAT_FORMAT}" "${FILE}" 2>/dev/null)

    if ! chown root:synocommunity "${FILE}" 2>/dev/null; then
        log "failed to set root:synocommunity on ${PLUGIN}"
        failed=$((failed + 1))
        continue
    fi
    if ! chmod "${MODE}" "${FILE}" 2>/dev/null; then
        log "failed to set mode ${MODE} on ${PLUGIN}"
        failed=$((failed + 1))
        continue
    fi

    AFTER=$(stat -c "${STAT_FORMAT}" "${FILE}" 2>/dev/null)
    if [ "${AFTER}" != "${EXPECTED}" ]; then
        log "failed to verify ${PLUGIN}: expected ${EXPECTED}, got ${AFTER:-unreadable}"
        failed=$((failed + 1))
        continue
    fi
    [ "${BEFORE}" = "${AFTER}" ] || changed=$((changed + 1))
done

[ "${missing}" -eq 0 ] || log "missing ${missing} helper plugin(s)"
if [ "${failed}" -gt 0 ]; then
    log "completed with ${failed} failure(s); ${changed} plugin(s) changed"
    exit 1
fi
log "applied root ownership and setuid modes; ${changed} plugin(s) changed"

# Older packages also made go.d.plugin setuid, so its SNMP diagnostics could be
# root-owned. Give those back to the package user for a clean uninstall.
SNMP_STATE="${PKG_DIR}/var/lib/netdata/snmp"
if [ -e "${SNMP_STATE}" ]; then
    find "${SNMP_STATE}" -user root -exec chown sc-netdata:synocommunity {} \;
fi

# Restart when a mode changed, or when the manual fallback forces one. At boot the
# helpers may already be correct, so avoid restarting a service that is still starting.
if [ "${changed}" -gt 0 ] || [ "${FORCE_RESTART}" -eq 1 ]; then
    if [ "${FORCE_RESTART}" -eq 1 ] || synopkg status "${PKG_NAME}" 2>/dev/null | grep -q '"status":"running"'; then
        log "restarting ${PKG_NAME} after applying helper modes"
        synopkg restart "${PKG_NAME}" >/dev/null 2>&1 || log "failed to restart ${PKG_NAME}"
    fi
fi
