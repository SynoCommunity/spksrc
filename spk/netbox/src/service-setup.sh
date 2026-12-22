umask 077
export SYNOPKG_PKGVAR SYNOPKG_PKGDEST SERVICE_PORT
export HOME="${SYNOPKG_PKGVAR}"
export PYTHONNOUSERSITE=1 MALLOC_ARENA_MAX=2
export PATH="${SYNOPKG_PKGDEST}/env/bin:/var/packages/python312/target/bin:${PATH}"

NETBOX_DIR="${SYNOPKG_PKGDEST}/share/netbox"
SERVICE_COMMAND="${SYNOPKG_PKGDEST}/env/bin/python ${NETBOX_DIR}/service.py"
SVC_CWD="${NETBOX_DIR}/netbox"
SVC_BACKGROUND=y
SVC_WRITE_PID=y
SVC_WAIT_TIMEOUT=45

# The DSM 7 installer pipes service_postinst through install_log. Fail the
# installation if either the bootstrap or the logging side fails.
case "$0" in
    */postinst) set -eo pipefail ;;
esac

validate_preinst ()
{
    if [ "${SYNOPKG_PKG_STATUS}" = INSTALL ] && [ ! -f "${SYNOPKG_PKGVAR}/instance.json" ]; then
        port=${wizard_pg_port:-5433}
        case "$port" in
            ''|*[!0-9]*|0*) echo "Invalid PostgreSQL port."; exit 1 ;;
        esac
        if [ "${#port}" -gt 5 ] || [ "$port" -lt 1024 ] || [ "$port" -gt 65535 ] || [ "$port" -eq 5432 ]; then
            echo "Choose a port from 1024 to 65535, excluding DSM's system port 5432."
            exit 1
        fi
        # Check the server before creating any objects. Use the packaged client,
        # since DSM's psql and PostgreSQL are reserved for system services.
        result=$(PGPASSWORD="${wizard_pg_password}" /var/packages/postgresql/target/bin/psql \
            -X -w -h 127.0.0.1 -p "$port" -U "${wizard_pg_user}" -d postgres \
            -At -v ON_ERROR_STOP=1 -v db="${wizard_db}" <<'SQL'
SELECT CASE
    WHEN current_setting('server_version_num')::int NOT BETWEEN 150000 AND 179999
        THEN 'Use PostgreSQL 15 to 17 with the bundled version 17 backup client.'
    WHEN NOT EXISTS (SELECT FROM pg_available_extensions WHERE name = 'ltree')
        THEN 'NetBox requires ltree. Install a PostgreSQL build that includes this extension.'
    WHEN EXISTS (SELECT FROM pg_database WHERE datname = :'db')
      OR EXISTS (SELECT FROM pg_roles WHERE rolname = :'db')
        THEN 'Database or role already exists. Choose a new name.'
    ELSE 'ready'
END;
SQL
        ) || {
            echo "Cannot access PostgreSQL. Check the port and administrator credentials."
            exit 1
        }
        if [ "$result" != ready ]; then
            echo "$result"
            exit 1
        fi
    fi
}

service_postinst ()
{
    env_dir="${SYNOPKG_PKGDEST}/env"
    unset PYTHONHOME PYTHONPATH
    /var/packages/python312/target/bin/python3 -m venv "${env_dir}"
    "${env_dir}/bin/python" -m pip --isolated install --disable-pip-version-check --no-cache-dir \
        --no-index --no-deps --require-hashes --find-links "${NETBOX_DIR}/wheels" \
        -r "${NETBOX_DIR}/requirements.txt" >&2
    "${env_dir}/bin/python" -m pip check >&2
    "${env_dir}/bin/python" "${NETBOX_DIR}/bootstrap.py"
}
