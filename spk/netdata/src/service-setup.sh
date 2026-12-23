SVC_BACKGROUND=y

# The python.d plugin finds Python 3 on PATH; python314 is a package dependency.
PYTHON_DIR="/var/packages/python314/target/bin"
export PATH="${PYTHON_DIR}:${PATH}"

SERVICE_COMMAND="env NETDATA_RUN_DIR=${SYNOPKG_PKGVAR}/run/netdata ${SYNOPKG_PKGDEST}/usr/sbin/netdata -D -P ${PID_FILE}"

service_postinst ()
{
    mkdir -p "${SYNOPKG_PKGVAR}/lib/netdata" \
             "${SYNOPKG_PKGVAR}/log/netdata" \
             "${SYNOPKG_PKGVAR}/cache/netdata" \
             "${SYNOPKG_PKGVAR}/etc/netdata" \
             "${SYNOPKG_PKGVAR}/run/netdata"
    for config_dir in charts.d custom-plugins.d dem go.d health.d python.d scripts.d statsd.d ssl; do
        mkdir -p "${SYNOPKG_PKGVAR}/etc/netdata/${config_dir}"
        chown "${EFF_USER}:synocommunity" "${SYNOPKG_PKGVAR}/etc/netdata/${config_dir}"
    done
    chown "${EFF_USER}:synocommunity" "${SYNOPKG_PKGVAR}/run/netdata"
    chmod 0770 "${SYNOPKG_PKGVAR}/run/netdata"
    # ensure the shipped default config is writable by the service user
    if [ -f "${SYNOPKG_PKGVAR}/etc/netdata/netdata.conf" ]; then
        chown "${EFF_USER}:synocommunity" "${SYNOPKG_PKGVAR}/etc/netdata/netdata.conf"
    fi
}

service_postupgrade () { service_postinst; }
