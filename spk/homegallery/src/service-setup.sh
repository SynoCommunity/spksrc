SVC_BACKGROUND=y
SVC_WRITE_PID=y
SVC_KEEP_LOG=y

PYTHON_DIR="/var/packages/@@PYTHON_PACKAGE@@/target/bin"
APP_DIR="${SYNOPKG_PKGDEST}/share/homegallery"
PYTHON="${SYNOPKG_PKGDEST}/env/bin/python3"

PATH="${SYNOPKG_PKGDEST}/env/bin:${PYTHON_DIR}:${PATH}"
export HOME_GALLERY_CONFIG_FILE="${SYNOPKG_PKGVAR}/config.json"
export HOME_GALLERY_DATA_DIR="${SYNOPKG_PKGVAR}/data"
export HOME_GALLERY_DSM_UI_CONFIG="${SYNOPKG_PKGDEST}/app/config"
export HOME_GALLERY_BIND_ADDRESS=127.0.0.1
export AUTH_MODE=dsm
export PORT="${SERVICE_PORT:-3081}"
SVC_CWD="${APP_DIR}"
SERVICE_COMMAND="${PYTHON} app.py"

get_dsm_https_port ()
{
    local value=""
    if command -v synogetkeyvalue >/dev/null 2>&1; then
        value="$(synogetkeyvalue /etc.defaults/synoinfo.conf httpsport 2>/dev/null || true)"
    fi
    case "${value}" in
        ''|*[!0-9]*) value=5001 ;;
    esac
    printf '%s' "${value}"
}

write_package_config ()
{
    local launch_url="${wizard_home_gallery_url:-}"
    local authority=""
    local host=""

    case "${launch_url}" in
        https://*:[0-9]*) ;;
        *)
            echo "Home Gallery requires an HTTPS reverse-proxy URL including its port."
            return 1
            ;;
    esac

    authority="${launch_url#https://}"
    host="${authority%%:*}"
    if [ -z "${host}" ]; then
        echo "Home Gallery could not determine the DSM hostname."
        return 1
    fi

    HOME_GALLERY_LAUNCH_URL="${launch_url}" \
    SYNOLOGY_URL="https://${host}:$(get_dsm_https_port)" \
    "${PYTHON}" "${APP_DIR}/app.py" --write-package-config

    if [ -f "${HOME_GALLERY_DSM_UI_CONFIG}" ]; then
        sed -i 's#images/icon_{0}\.png#images/homegallery-{0}.png#g' "${HOME_GALLERY_DSM_UI_CONFIG}"
    fi
}

sync_package_ui ()
{
    HOME_GALLERY_CONFIG_FILE="${HOME_GALLERY_CONFIG_FILE}" \
    HOME_GALLERY_DSM_UI_CONFIG="${HOME_GALLERY_DSM_UI_CONFIG}" \
    "${PYTHON}" "${APP_DIR}/app.py" --sync-package-ui

    if [ -f "${HOME_GALLERY_DSM_UI_CONFIG}" ]; then
        sed -i 's#images/icon_{0}\.png#images/homegallery-{0}.png#g' "${HOME_GALLERY_DSM_UI_CONFIG}"
    fi
}

service_postinst ()
{
    install_python_virtualenv
    install_python_wheels
    install -m 700 -d "${SYNOPKG_PKGVAR}/data"

    if [ "${SYNOPKG_PKG_STATUS}" = "INSTALL" ]; then
        write_package_config
    else
        sync_package_ui
    fi
}

service_prestart ()
{
    SVC_CWD="${APP_DIR}"
    SERVICE_COMMAND="${PYTHON} app.py"
}
