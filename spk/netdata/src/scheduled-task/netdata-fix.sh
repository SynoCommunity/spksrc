#!/bin/sh
# Apply the ownership and least-privilege permissions Netdata needs for its
# privileged plugins. Prefer file capabilities where upstream uses them and
# fall back to setuid root where capabilities cannot be applied. Run by root
# from the install guard after the package is installed and from the boot-up
# task at every boot; it does not use sudo and does not depend on a file the
# package user can modify.

PKG_NAME=netdata
PKG_DIR=/var/packages/${PKG_NAME}
PLUGIN_DIR=${PKG_DIR}/target/usr/libexec/netdata/plugins.d
CAP_PLUGINS="apps.plugin debugfs.plugin go.d.plugin perf.plugin slabinfo.plugin systemd-journal.plugin"
SETUID_PLUGINS="cgroup-network ipmi.plugin local-listeners ndsudo network-viewer.plugin"
MODE_FILES="cgroup-network-helper.sh cgroup-name"
LOG=/var/log/packages/netdata.log
TASK="${1:-boot}"
FORCE_RESTART=0
[ "${TASK}" = restart ] && FORCE_RESTART=1
STAT_FORMAT="%U:%G %a"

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
    line="$(date "+%Y/%m/%d %H:%M:%S")	netdata scheduled task (${TASK}): $*"
    echo "$line" >> "${LOG}"
}

find_tool() {
    if command -v "$1" >/dev/null 2>&1; then
        command -v "$1"
        return 0
    fi
    for dir in /usr/sbin /usr/bin /sbin /bin; do
        if [ -x "${dir}/$1" ]; then
            echo "${dir}/$1"
            return 0
        fi
    done
    return 1
}

SETCAP="$(find_tool setcap 2>/dev/null || true)"
GETCAP="$(find_tool getcap 2>/dev/null || true)"

caps_of() {
    if [ -n "${GETCAP}" ]; then
        "${GETCAP}" "$1" 2>/dev/null | sed 's/^[^ ]* //'
    fi
}

clear_caps() {
    [ -n "${SETCAP}" ] && "${SETCAP}" -r "$1" >/dev/null 2>&1
}

apply_caps() {
    _file="$1"
    _name="$2"
    [ -n "${SETCAP}" ] || return 1
    clear_caps "${_file}"
    if [ "${_name}" = "perf.plugin" ]; then
        # CAP_PERFMON exists since Linux 5.8; older kernels (including DSM 7.x's
        # 4.4 kernels) require CAP_SYS_ADMIN instead.
        _release="$(uname -r)"
        _major="${_release%%.*}"
        _minor="${_release#*.}"
        _minor="${_minor%%.*}"
        if [ "${_major:-0}" -gt 5 ] || { [ "${_major:-0}" -eq 5 ] && [ "${_minor:-0}" -ge 8 ]; }; then
            "${SETCAP}" cap_perfmon+ep "${_file}" >/dev/null 2>&1 && return 0
        fi
        "${SETCAP}" cap_sys_admin+ep "${_file}" >/dev/null 2>&1 && return 0
        return 1
    fi
    case "${_name}" in
        apps.plugin)           _caps="cap_dac_read_search,cap_sys_ptrace+ep" ;;
        debugfs.plugin)        _caps="cap_dac_read_search,cap_audit_control+ep" ;;
        go.d.plugin)           _caps="cap_dac_read_search+epi cap_net_admin+epi cap_net_raw=eip cap_net_bind_service=eip" ;;
        slabinfo.plugin)       _caps="cap_dac_read_search+ep" ;;
        systemd-journal.plugin) _caps="cap_dac_read_search+ep" ;;
        *)                     return 1 ;;
    esac
    "${SETCAP}" "${_caps}" "${_file}" >/dev/null 2>&1
}

state_of() {
    printf '%s %s' "$(stat -c "${STAT_FORMAT}" "$1" 2>/dev/null)" "$(caps_of "$1")"
}

if [ ! -d "${PLUGIN_DIR}" ]; then
    log "missing plugin directory ${PLUGIN_DIR}"
    exit 1
fi

changed=0
failed=0
missing=0

process_plugin() {
    _name="$1"
    _kind="$2"
    _file="${PLUGIN_DIR}/${_name}"
    if [ ! -f "${_file}" ]; then
        log "missing ${_name}"
        missing=$((missing + 1))
        return
    fi

    _before="$(state_of "${_file}")"
    if ! chown root:synocommunity "${_file}" 2>/dev/null; then
        log "failed to set root:synocommunity on ${_name}"
        failed=$((failed + 1))
        return
    fi

    if [ "${_kind}" = "cap" ]; then
        if ! chmod 0750 "${_file}" 2>/dev/null; then
            log "failed to set mode 750 on ${_name}"
            failed=$((failed + 1))
            return
        fi
        _expected="root:synocommunity 750"
        if ! apply_caps "${_file}" "${_name}"; then
            clear_caps "${_file}"
            log "setcap unavailable or failed for ${_name}; falling back to setuid root"
            if ! chmod 4750 "${_file}" 2>/dev/null; then
                log "failed to set mode 4750 on ${_name}"
                failed=$((failed + 1))
                return
            fi
            _expected="root:synocommunity 4750"
        elif [ -n "${GETCAP}" ] && ! "${GETCAP}" "${_file}" 2>/dev/null | grep -q 'cap_'; then
            clear_caps "${_file}"
            log "setcap did not persist capabilities on ${_name}; falling back to setuid root"
            if ! chmod 4750 "${_file}" 2>/dev/null; then
                log "failed to set mode 4750 on ${_name}"
                failed=$((failed + 1))
                return
            fi
            _expected="root:synocommunity 4750"
        fi
    else
        _mode=4750
        # local-listeners is executed unprivileged by the go.d service discovery
        # discoverer, so it still needs world-execute to be spawnable.
        [ "${_name}" = "local-listeners" ] && _mode=4755
        if ! chmod "${_mode}" "${_file}" 2>/dev/null; then
            log "failed to set mode ${_mode} on ${_name}"
            failed=$((failed + 1))
            return
        fi
        _expected="root:synocommunity ${_mode}"
    fi

    _after="$(state_of "${_file}")"
    _after_stat="$(stat -c "${STAT_FORMAT}" "${_file}" 2>/dev/null)"
    if [ "${_after_stat}" != "${_expected}" ]; then
        log "failed to verify ${_name}: expected ${_expected}, got ${_after_stat:-unreadable}"
        failed=$((failed + 1))
        return
    fi
    [ "${_before}" = "${_after}" ] || changed=$((changed + 1))
}

for PLUGIN in ${CAP_PLUGINS}; do
    process_plugin "${PLUGIN}" cap
done
for PLUGIN in ${SETUID_PLUGINS}; do
    process_plugin "${PLUGIN}" setuid
done

for FILE_NAME in ${MODE_FILES}; do
    FILE="${PLUGIN_DIR}/${FILE_NAME}"
    if [ ! -f "${FILE}" ]; then
        log "missing ${FILE_NAME}"
        missing=$((missing + 1))
        continue
    fi
    BEFORE=$(state_of "${FILE}")
    if ! chown root:synocommunity "${FILE}" 2>/dev/null; then
        log "failed to set root:synocommunity on ${FILE_NAME}"
        failed=$((failed + 1))
        continue
    fi
    if ! chmod 0750 "${FILE}" 2>/dev/null; then
        log "failed to set mode 750 on ${FILE_NAME}"
        failed=$((failed + 1))
        continue
    fi
    AFTER=$(state_of "${FILE}")
    AFTER_STAT=$(stat -c "${STAT_FORMAT}" "${FILE}" 2>/dev/null)
    if [ "${AFTER_STAT}" != "root:synocommunity 750" ]; then
        log "failed to verify ${FILE_NAME}: expected root:synocommunity 750, got ${AFTER_STAT:-unreadable}"
        failed=$((failed + 1))
        continue
    fi
    [ "${BEFORE}" = "${AFTER}" ] || changed=$((changed + 1))
done

[ "${missing}" -eq 0 ] || log "missing ${missing} helper file(s)"
if [ "${failed}" -gt 0 ]; then
    log "completed with ${failed} failure(s); ${changed} plugin(s) changed"
    exit 1
fi
log "applied helper ownership and capabilities/setuid modes; ${changed} plugin(s) changed"

# Older packages made go.d.plugin setuid root, so its SNMP diagnostics could be
# root-owned. Give those back to the package user for a clean uninstall.
SNMP_STATE="${PKG_DIR}/var/lib/netdata/snmp"
if [ -e "${SNMP_STATE}" ]; then
    find "${SNMP_STATE}" -user root -exec chown sc-netdata:synocommunity {} \;
fi
# A previous root-run go.d.plugin could also have created this root-owned baseline.
SMBIOS_STATE="${PKG_DIR}/var/lib/netdata/smbios-memory.json"
if [ -e "${SMBIOS_STATE}" ] && [ "$(stat -c %U "${SMBIOS_STATE}" 2>/dev/null)" = "root" ]; then
    chown sc-netdata:synocommunity "${SMBIOS_STATE}" 2>/dev/null
fi

# Restart when a mode or capability changed, or when the manual fallback forces
# one. At boot the helpers may already be correct, so avoid restarting a service
# that is still starting.
if [ "${changed}" -gt 0 ] || [ "${FORCE_RESTART}" -eq 1 ]; then
    if [ "${FORCE_RESTART}" -eq 1 ] || synopkg status "${PKG_NAME}" 2>/dev/null | grep -q '"status":"running"'; then
        log "restarting ${PKG_NAME} after applying helper permissions"
        synopkg restart "${PKG_NAME}" >/dev/null 2>&1 || log "failed to restart ${PKG_NAME}"
    fi
fi
