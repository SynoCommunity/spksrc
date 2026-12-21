# njMule service setup

NJMULE="${SYNOPKG_PKGDEST}/bin/njmule"
CONF="${SYNOPKG_PKGVAR}/config/njmule.properties"

SERVICE_COMMAND="${NJMULE} --config-dir ${SYNOPKG_PKGVAR}"
SVC_BACKGROUND=y
SVC_WRITE_PID=y
SVC_WAIT_TIMEOUT=60

service_postinst()
{
    if [ "${SYNOPKG_PKG_STATUS}" = "INSTALL" ]; then
        if [ -n "${SHARE_PATH}" ]; then
            share_path=$(realpath "${SHARE_PATH}" 2>/dev/null || echo "${SHARE_PATH}")
            mkdir -p "${SYNOPKG_PKGVAR}/config"
            if ! grep -q '^dirs\.incoming=' "${CONF}" 2>/dev/null; then
                printf 'dirs.incoming=%s\n' "${share_path}" >> "${CONF}"
            fi
        fi

        if [ -n "${wizard_webui_password}" ]; then
            secret="${SYNOPKG_PKGVAR}/webui-password.tmp"
            (umask 077 && printf '%s\n' "${wizard_webui_password}" > "${secret}")
            name=$(hostname)
            "${NJMULE}" --config-dir "${SYNOPKG_PKGVAR}" --webui-password --webui-password-file "${secret}" \
                --webui-lan --webui-host "${name}" --webui-host "${name}.local" > /dev/null 2> "${SYNOPKG_PKGVAR}/njmule.err"
            result=$?
            rm -f "${secret}"
            if [ "${result}" -ne 0 ]; then
                cat "${SYNOPKG_PKGVAR}/njmule.err"
                [ -n "${SYNOPKG_TEMP_LOGFILE}" ] && cat "${SYNOPKG_PKGVAR}/njmule.err" >> "${SYNOPKG_TEMP_LOGFILE}"
                return 1
            fi
        fi
    fi
}
