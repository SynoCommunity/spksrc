# WebDAV Turbo service setup

WEBDAVTURBO="${SYNOPKG_PKGDEST}/bin/webdavturbo"
CONFIG_FILE="${SYNOPKG_PKGVAR}/webdavturbo.yaml"

export HOME="${SYNOPKG_PKGVAR}"

SERVICE_COMMAND="${WEBDAVTURBO} serve -config ${CONFIG_FILE}"
SVC_BACKGROUND=y
SVC_WRITE_PID=y

# Print a value as a single-quoted YAML scalar
yaml_quote ()
{
    printf "'%s'" "$(printf '%s' "$1" | sed "s/'/''/g")"
}

# Print $1 when it is a valid TCP port, else $2
valid_port ()
{
    case "$1" in
        ''|*[!0-9]*) echo "$2" ;;
        *) if [ "$1" -ge 1 ] && [ "$1" -le 65535 ]; then echo "$1"; else echo "$2"; fi ;;
    esac
}

# HTTP port of the local DSM web server, used to verify DSM passwords
dsm_http_port ()
{
    _port=$(get_key_value /etc/synoinfo.conf admin_port 2>/dev/null)
    valid_port "${_port}" 5000
}

service_postinst ()
{
    if [ "${SYNOPKG_PKG_STATUS}" != "INSTALL" ] || [ -f "${CONFIG_FILE}" ]; then
        return 0
    fi

    _share_name="${SHARE_NAME:-webdav}"
    _share_path="${SHARE_PATH:-/var/packages/${SYNOPKG_PKGNAME}/shares/${_share_name}}"
    _group="${wizard_group:-administrators}"
    _http_port=$(valid_port "${wizard_http_port}" 5015)
    _https_port=$(valid_port "${wizard_https_port}" 5016)

    echo "Creating ${CONFIG_FILE} for share [${_share_name}] at [${_share_path}]"
    cat > "${CONFIG_FILE}" <<EOT
# WebDAV Turbo configuration. Restart the package after changes.
# Every option: ${SYNOPKG_PKGDEST}/share/webdavturbo.example.yaml

listen:
  http_port: ${_http_port}
  https_port: ${_https_port}
  tls_cert: auto

data_dir: $(yaml_quote "${SYNOPKG_PKGVAR}")

auth:
  dsm: true
  dsm_url: http://127.0.0.1:$(dsm_http_port)
  insecure_basic: lan
  # Extra networks trusted for passwords over plain HTTP, e.g. a WireGuard subnet:
  lan_networks: []

shares:
  - name: $(yaml_quote "${_share_name}")
    path: $(yaml_quote "${_share_path}")
    access:
      rw: [$(yaml_quote "@${_group}")]

durability:
  mode: batch
EOT
    chmod 600 "${CONFIG_FILE}"
}

service_prestart ()
{
    if [ ! -f "${CONFIG_FILE}" ]; then
        echo "Configuration file ${CONFIG_FILE} missing" >&2
        return 1
    fi
    "${WEBDAVTURBO}" check-config -config "${CONFIG_FILE}" || return 1
}
