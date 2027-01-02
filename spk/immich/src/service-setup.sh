# Configuration paths
IMMICH_CONF="/var/packages/immich/etc/immich.conf"
IMMICH_BUILD_DATA="${SYNOPKG_PKGDEST}/share/immich"

# External dependencies
NODE="/var/packages/Node.js_v26/target/usr/local/bin/node"
PYTHON="/var/packages/python314/target/bin/python3"
FFMPEG_DIR="/var/packages/ffmpeg8/target/bin"

# PostgreSQL connection
PG_HOST="localhost"
PG_PORT="5433"
PG_ADMIN_USER="${wizard_pg_username_admin}"
PG_ADMIN_PASS="${wizard_pg_password_admin}"
PG_USER="immich"
PG_DATABASE="immich"
PG_PSQL="/usr/local/bin/psql"
PG_PGDUMP="/usr/local/bin/pg_dump"

# Redis connection
REDIS_HOSTNAME="localhost"

# Service launchers
SERVER_LAUNCHER="${SYNOPKG_PKGDEST}/bin/server-launcher.js"
MLLAUNCHER="${SYNOPKG_PKGDEST}/bin/immich-ml-launcher.sh"
ML_VENV="${SYNOPKG_PKGDEST}/env-ml"

SVC_BACKGROUND=y
SVC_WRITE_PID=y

SERVICE_COMMAND=""

install_log ()
{
    local _msg_="$@"
    if [ -z "${_msg_}" ]; then
        while IFS=$'\n' read -r line; do
            install_log "${line}"
        done
    else
        echo -e "$(date +'%Y/%m/%d %H:%M:%S')\t${_msg_}" 1>&2
    fi
}

# Wrap a value as a shell single-quoted literal (safe to source)
shell_quote()
{
    printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"
}

# Escape a value for the replacement part of sed 's|...|...|'
# (backslash, ampersand and the | delimiter)
sed_escape()
{
    printf '%s' "$1" | sed -e 's/[\\&|]/\\&/g'
}

# Escape single quotes for use inside a SQL string literal
sql_escape()
{
    printf '%s' "$1" | sed "s/'/''/g"
}

setup_proxy ()
{
    [ -f /etc/proxy.conf ] || return 0
    . /etc/proxy.conf
    [ "${proxy_enabled}" = "yes" ] || return 0

    if [ -n "${http_host}" ] && [ -n "${http_port}" ]; then
        if [ "${auth_enabled}" = "yes" ] && [ -n "${proxy_user}" ]; then
            PROXY_HTTP="http://${proxy_user}:${proxy_pwd}@${http_host}:${http_port}"
        else
            PROXY_HTTP="http://${http_host}:${http_port}"
        fi
        export http_proxy="${PROXY_HTTP}"
        export HTTP_PROXY="${PROXY_HTTP}"
    fi
    if [ -n "${https_host}" ] && [ -n "${https_port}" ]; then
        if [ "${auth_enabled}" = "yes" ] && [ -n "${proxy_user}" ]; then
            PROXY_HTTPS="http://${proxy_user}:${proxy_pwd}@${https_host}:${https_port}"
        else
            PROXY_HTTPS="http://${https_host}:${https_port}"
        fi
        export https_proxy="${PROXY_HTTPS}"
        export HTTPS_PROXY="${PROXY_HTTPS}"
    fi
    install_log "Using proxy ${http_host}:${http_port} for HTTP and ${https_host}:${https_port} for HTTPS"
}

install_ml_packages()
{
    # Version bounds mirror machine-learning/pyproject.toml. uvicorn is
    # plain rather than [standard]; the extra pulls compiled event-loop
    # and http parsers with no place on DSM.
    export PIP_DISABLE_PIP_VERSION_CHECK=1
    "${ML_VENV}/bin/pip3" install --upgrade --no-cache-dir \
        "onnxruntime>=1.23.2,<2" \
        "onnx>=1.22.0" \
        "opencv-python-headless>=4.7.0.72,<5.0" \
        "huggingface-hub>=1.0,<2.0" \
        "numpy>=2.4.0,<3.0" \
        "orjson>=3.9.5" \
        "pillow>=13,<14" \
        "pillow-jxl-plugin>=1.3.8,<2.0" \
        "tokenizers>=0.15.0,<1.0" \
        "fastapi>=0.95.2,<1.0" \
        "uvicorn>=0.22.0,<1.0" \
        "gunicorn>=21.1.0" \
        "pydantic>=2.0.0,<3" \
        "pydantic-settings>=2.5.2,<3" \
        "python-multipart>=0.0.6,<1.0" \
        "rich>=13.4.2" \
        "rapidocr>=3.1.0" 2>&1
    # immich-model is not on PyPI; the wheel is prebuilt at package time
    # (see spk Makefile) so no git binary is needed here. Its <3.14 cap
    # guards the rknn/export extras, which are not installed; the consumed
    # core (constants, onnx utils, runtime) is pure Python, so bypass the
    # version check for this package only.
    # The wheel keeps version 0.2.0 even when its pinned git revision changes,
    # so force reinstallation is needed.
    "${ML_VENV}/bin/pip3" install --no-cache-dir --force-reinstall --ignore-requires-python \
        "${SYNOPKG_PKGDEST}/share/immich/wheelhouse/immich_model-0.2.0-py3-none-any.whl" 2>&1
    # rapidocr can pull in the GUI opencv-python variant, which needs libGL on
    # DSM. Only when that variant is present, remove it and restore headless.
    if "${ML_VENV}/bin/pip3" show opencv-python >/dev/null 2>&1; then
        "${ML_VENV}/bin/pip3" uninstall -y opencv-python 2>&1 || true
        "${ML_VENV}/bin/pip3" install \
            --force-reinstall \
            --no-deps \
            --no-cache-dir \
            "opencv-python-headless>=4.7.0.72,<5.0" 2>&1
    fi
}

service_prestart()
{
    if [ -f "${IMMICH_CONF}" ]; then
        set -a; . "${IMMICH_CONF}"; set +a
    fi
    export PATH="${FFMPEG_DIR}:${PATH}"

    SERVICE_COMMAND="${NODE} ${SERVER_LAUNCHER}"

    setup_proxy

    if [ "${IMMICH_CONFIG_MACHINE_LEARNING_ENABLED}" = "true" ]; then
        if [ -x "${ML_VENV}/bin/python3" ] && \
           PYTHONPATH="${SYNOPKG_PKGDEST}/share/immich/immich-ml:${PYTHONPATH}" \
           "${ML_VENV}/bin/python3" -c "from immich_ml.main import app" 2>/dev/null; then
            SERVICE_COMMAND="${SERVICE_COMMAND}
${MLLAUNCHER}"
        else
            install_log "WARNING: ML dependencies incomplete; disabling machine learning for this session."
            export IMMICH_CONFIG_MACHINE_LEARNING_ENABLED=false
        fi
    fi
}

validate_preinst ()
{
    if [ "${SYNOPKG_PKG_STATUS}" = "INSTALL" ]; then
        PGPASSWORD="${PG_ADMIN_PASS}" ${PG_PSQL} -h "${PG_HOST}" -p "${PG_PORT}" -U "${PG_ADMIN_USER}" -d postgres -c "SELECT 1" >/dev/null 2>&1
        PG_RESULT=$?
        if [ ${PG_RESULT} -ne 0 ]; then
            PG_ERROR=$(PGPASSWORD="${PG_ADMIN_PASS}" ${PG_PSQL} -h "${PG_HOST}" -p "${PG_PORT}" -U "${PG_ADMIN_USER}" -d postgres -c "SELECT 1" 2>&1)
            if echo "${PG_ERROR}" | grep -qi "password\|authentication\|FATAL"; then
                echo "PostgreSQL authentication failed. Please check your username and password."
            else
                echo "PostgreSQL is not running or not accessible. Please ensure PostgreSQL package is installed and running."
            fi
            exit 1
        fi
    fi
}

validate_preuninst ()
{
    if [ "${SYNOPKG_PKG_STATUS}" = "UNINSTALL" ]; then
        PGPASSWORD="${PG_ADMIN_PASS}" ${PG_PSQL} -h "${PG_HOST}" -p "${PG_PORT}" -U "${PG_ADMIN_USER}" -d postgres -c "SELECT 1" >/dev/null 2>&1
        PG_RESULT=$?
        if [ ${PG_RESULT} -ne 0 ]; then
            PG_ERROR=$(PGPASSWORD="${PG_ADMIN_PASS}" ${PG_PSQL} -h "${PG_HOST}" -p "${PG_PORT}" -U "${PG_ADMIN_USER}" -d postgres -c "SELECT 1" 2>&1)
            if echo "${PG_ERROR}" | grep -qi "password\|authentication\|FATAL"; then
                echo "PostgreSQL authentication failed. Please check your username and password."
            else
                echo "PostgreSQL is not running or not accessible."
            fi
            exit 1
        fi

        if [ -n "${wizard_dbexport_path}" ]; then
            PGPASSWORD="${wizard_pg_password_immich}" ${PG_PSQL} -h "${PG_HOST}" -p "${PG_PORT}" -U "${PG_USER}" -d "${PG_DATABASE}" -c "SELECT 1" >/dev/null 2>&1
            PG_RESULT=$?
            if [ ${PG_RESULT} -ne 0 ]; then
                echo "Immich database authentication failed. Please check your database user password."
                exit 1
            fi

            parent_dir="$(dirname "${wizard_dbexport_path}")"
            if [ ! -w "${parent_dir}" ]; then
                echo "Cannot write to ${parent_dir}. Please check permissions."
                exit 1
            fi
        fi
    fi
}

service_preuninst ()
{
    if [ "${SYNOPKG_PKG_STATUS}" = "UNINSTALL" ] && [ -n "${wizard_dbexport_path}" ]; then
        mkdir -p "${wizard_dbexport_path}"
        PG_VERSION=$("${PG_PGDUMP}" --version 2>/dev/null | sed 's/.* \([0-9]*\)\..*/\1/' || echo "17")
        TIMESTAMP=$(date +%Y%m%dT%H%M%S)
        IMMICH_VERSION="${SYNOPKG_PKGVER%-*}"
        FILENAME="immich-db-backup-${TIMESTAMP}-v${IMMICH_VERSION}-pg${PG_VERSION}.sql.gz"
        PGPASSWORD="${wizard_pg_password_immich}" ${PG_PGDUMP} -h "${PG_HOST}" -p "${PG_PORT}" -U "${PG_USER}" -d "${PG_DATABASE}" | gzip > "${wizard_dbexport_path}/${FILENAME}"
    fi
}

install_immich_config()
{
    mkdir -p "$(dirname "${IMMICH_CONF}")"
    cp "${SYNOPKG_PKGDEST}/etc/immich.conf" "${IMMICH_CONF}"
    sed -i -e "s|@immich_build_data@|$(sed_escape "$(shell_quote "${IMMICH_BUILD_DATA}")")|g" \
           -e "s|@media_path@|$(sed_escape "$(shell_quote "${MEDIA_PATH}")")|g" \
           -e "s|@ml_url@|$(sed_escape "$(shell_quote "${ML_URL}")")|g" \
           -e "s|@ml_enabled@|$(sed_escape "$(shell_quote "${ML_ENABLED}")")|g" \
           -e "s|@db_password@|$(sed_escape "$(shell_quote "${DB_PASSWORD}")")|g" \
           -e "s|@db_hostname@|$(sed_escape "$(shell_quote "${PG_HOST}")")|g" \
           -e "s|@db_port@|$(sed_escape "$(shell_quote "${PG_PORT}")")|g" \
           -e "s|@db_username@|$(sed_escape "$(shell_quote "${PG_USER}")")|g" \
           -e "s|@redis_hostname@|$(sed_escape "$(shell_quote "${REDIS_HOSTNAME}")")|g" \
           "${IMMICH_CONF}"
    chmod 600 "${IMMICH_CONF}"
}

service_postinst ()
{
    if [ "${SYNOPKG_PKG_STATUS}" = "INSTALL" ]; then
        MEDIA_PATH="${SHARE_PATH}"
        for folder in encoded-video library upload profile thumbs backups; do
            mkdir -p "${MEDIA_PATH}/${folder}"
            touch "${MEDIA_PATH}/${folder}/.immich"
        done
        ML_URL=""; ML_ENABLED="false"
        if [ "${wizard_enable_ml}" = "true" ]; then
            ML_URL="http://127.0.0.1:3003"
            ML_ENABLED="true"
        fi
        DB_PASSWORD="${wizard_pg_password_immich}"
        install_immich_config

        DB_PASSWORD_SQL="$(sql_escape "${wizard_pg_password_immich}")"
        PGPASSWORD="${PG_ADMIN_PASS}" ${PG_PSQL} -h "${PG_HOST}" -p "${PG_PORT}" -U "${PG_ADMIN_USER}" -d postgres -c "CREATE USER ${PG_USER} WITH PASSWORD '${DB_PASSWORD_SQL}' SUPERUSER;" 2>/dev/null || true
        PGPASSWORD="${PG_ADMIN_PASS}" ${PG_PSQL} -h "${PG_HOST}" -p "${PG_PORT}" -U "${PG_ADMIN_USER}" -d postgres -c "CREATE DATABASE ${PG_DATABASE} OWNER ${PG_USER};" 2>/dev/null || true
        for ext in vector unaccent cube earthdistance pg_trgm uuid-ossp; do
            PGPASSWORD="${PG_ADMIN_PASS}" ${PG_PSQL} -h "${PG_HOST}" -p "${PG_PORT}" -U "${PG_ADMIN_USER}" -d "${PG_DATABASE}" -c "CREATE EXTENSION IF NOT EXISTS \"${ext}\";" 2>/dev/null || true
        done

        if [ "${wizard_enable_ml}" = "true" ]; then
            setup_proxy
            ${PYTHON} -m venv "${ML_VENV}" 2>&1
            if [ "${wizard_enable_pip_mirror}" = "true" ] && [ -n "${wizard_pip_index_url}" ]; then
                "${ML_VENV}/bin/pip3" config set \
                    --site \
                    global.index-url \
                    "${wizard_pip_index_url}"
            fi
            install_ml_packages
        fi
    fi
}

service_save ()
{
    # Preserve ML virtualenv across upgrade (target dir is replaced)
    [ -d "${ML_VENV}" ] && cp -a "${ML_VENV}" "${SYNOPKG_TEMP_UPGRADE_FOLDER}/env-ml"
}

service_restore ()
{
    # Restore ML virtualenv after upgrade
    if [ -d "${SYNOPKG_TEMP_UPGRADE_FOLDER}/env-ml" ] && [ ! -d "${ML_VENV}" ]; then
        cp -a "${SYNOPKG_TEMP_UPGRADE_FOLDER}/env-ml" "${ML_VENV}"
        rm -rf "${SYNOPKG_TEMP_UPGRADE_FOLDER}/env-ml"
    fi
}

service_postupgrade ()
{
    if [ ! -f "${IMMICH_CONF}" ]; then
        DB_PASSWORD=""
        [ -f "${SYNOPKG_PKGVAR}/db_password" ] && DB_PASSWORD="$(cat "${SYNOPKG_PKGVAR}/db_password")"
        ML_URL=""; ML_ENABLED="false"
        [ -x "${ML_VENV}/bin/python3" ] && ML_URL="http://127.0.0.1:3003" && ML_ENABLED="true"
        MEDIA_PATH=""
        for SHARE in "/var/packages/${SYNOPKG_PKGNAME}/shares/"*/; do
            [ -d "${SHARE}" ] && MEDIA_PATH="$(realpath "${SHARE}")" && break
        done
        install_immich_config
        rm -f "${SYNOPKG_PKGVAR}/db_password"
    else
        # v4 moved the machine learning settings to system config overrides
        sed -i \
            -e 's/^IMMICH_MACHINE_LEARNING_ENABLED=/IMMICH_CONFIG_MACHINE_LEARNING_ENABLED=/' \
            -e 's/^IMMICH_MACHINE_LEARNING_URL=/IMMICH_CONFIG_MACHINE_LEARNING_URLS=/' \
            "${IMMICH_CONF}"
    fi

    # Upgrade ML wheels if ML is installed
    if [ -x "${ML_VENV}/bin/python3" ]; then
        setup_proxy
        # 3.2.0 dropped insightface (replaced by onnx); remove the
        # leftover wheel on upgrade so it does not linger in the venv
        if "${ML_VENV}/bin/pip3" show insightface >/dev/null 2>&1; then
            echo "Removing obsolete insightface wheel."
            "${ML_VENV}/bin/pip3" uninstall -y insightface 2>&1 || true
        fi
        # 3.3.1 dropped aiocache; remove the leftover wheel on upgrade
        # so it does not linger in the venv
        if "${ML_VENV}/bin/pip3" show aiocache >/dev/null 2>&1; then
            echo "Removing obsolete aiocache wheel."
            "${ML_VENV}/bin/pip3" uninstall -y aiocache 2>&1 || true
        fi
        install_ml_packages
    fi
}

service_postuninst ()
{
    if [ "${SYNOPKG_PKG_STATUS}" = "UNINSTALL" ]; then
        PGPASSWORD="${PG_ADMIN_PASS}" ${PG_PSQL} -h "${PG_HOST}" -p "${PG_PORT}" -U "${PG_ADMIN_USER}" -d postgres -c "DROP DATABASE IF EXISTS ${PG_DATABASE};" 2>/dev/null || true
        PGPASSWORD="${PG_ADMIN_PASS}" ${PG_PSQL} -h "${PG_HOST}" -p "${PG_PORT}" -U "${PG_ADMIN_USER}" -d postgres -c "DROP USER IF EXISTS ${PG_USER};" 2>/dev/null || true
        rm -f "${IMMICH_CONF}"
        rm -rf "${ML_VENV}" 2>/dev/null || true
    fi
}
