# ChronoSynoWebBrowser: package specific variables and functions

# Python 3 (3.7 or later) shipped with DSM 7, Python 3.x packages as fallback
find_python ()
{
    for p in /usr/bin/python3 /bin/python3 /usr/local/bin/python3 \
             /var/packages/Python3.11/target/usr/bin/python3 \
             /var/packages/Python3.9/target/usr/bin/python3; do
        if [ -x "$p" ] && "$p" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 7) else 1)' 2>/dev/null; then
            echo "$p"
            return 0
        fi
    done
    return 1
}

PYTHON=$(find_python)
APP="${SYNOPKG_PKGDEST}/app/chronosyno.py"
CONFIG="${SYNOPKG_PKGVAR}/config.json"

SERVICE_COMMAND="${PYTHON} -u ${APP} --config ${CONFIG}"
SVC_BACKGROUND=y
SVC_WRITE_PID=y

validate_preinst ()
{
    if [ -z "${PYTHON}" ]; then
        echo "Python 3 (3.7 or later) was not found on this NAS. Install Python 3 from the Package Center, then try again." >> "${SYNOPKG_TEMP_LOGFILE}"
        exit 1
    fi
    if [ "${SYNOPKG_PKG_STATUS}" = "INSTALL" ]; then
        if [ -z "${wizard_password}" ] || [ ${#wizard_password} -lt 8 ]; then
            echo "The password must contain at least 8 characters." >> "${SYNOPKG_TEMP_LOGFILE}"
            exit 1
        fi
        if [ "${wizard_password}" != "${wizard_password_confirm}" ]; then
            echo "The two passwords do not match." >> "${SYNOPKG_TEMP_LOGFILE}"
            exit 1
        fi
    fi
}

service_postinst ()
{
    chmod 755 "${SYNOPKG_PKGDEST}/bin/"*.sh "${APP}" "${SYNOPKG_PKGDEST}/ui/launch.cgi" 2>/dev/null
    mkdir -p "${SYNOPKG_PKGVAR}/tickets"
    chmod 700 "${SYNOPKG_PKGVAR}/tickets"

    if [ "${SYNOPKG_PKG_STATUS}" = "INSTALL" ] && [ -n "${wizard_password}" ]; then
        CSW_PASSWORD="${wizard_password}" "${PYTHON}" "${APP}" --config "${CONFIG}" --set-password
    fi

    # Launch configuration used by the DSM "Open" button
    "${PYTHON}" "${APP}" --config "${CONFIG}" --write-launch
}

service_prestart ()
{
    # One-time launch tickets written by ui/launch.cgi
    mkdir -p "${SYNOPKG_PKGVAR}/tickets"
    chmod 700 "${SYNOPKG_PKGVAR}/tickets"
}
