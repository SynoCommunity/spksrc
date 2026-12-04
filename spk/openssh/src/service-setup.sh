# OpenSSH sshd service setup.
#
# DSM 6: the generic installer includes this file in scripts/service-setup and
# the package runs sshd as root through SERVICE_COMMAND/service_prestart.
#
# DSM 7: packages cannot run services as root, so this file is installed
# as share/service-setup.sh and run directly from a root Task Scheduler task:
#   /var/packages/openssh/target/share/service-setup.sh start|stop|status

if [ -n "${SYNOPKG_PKGNAME}" ]; then
    # Started by the package framework (DSM 6)
    PKG_TARGET="${SYNOPKG_PKGDEST}"
    PKG_VAR="${SYNOPKG_PKGVAR}"
else
    # Run directly (DSM 7): this file is in <target>/share and the package var
    # folder is next to <target>. Logical paths, not symlink targets.
    PKG_TARGET="$(cd "$(dirname "$0")/.." && pwd)"
    PKG_VAR="${PKG_TARGET%/*}/var"
fi

SSHD_ETC="${PKG_VAR}/etc"
SSHD_CONFIG="${SSHD_ETC}/sshd_config"
PID_FILE="${PKG_VAR}/sshd.pid"
SSHD="${PKG_TARGET}/sbin/sshd"

# sshd daemonizes itself and writes PID_FILE (see PidFile in sshd_config)
SERVICE_COMMAND="${SSHD} -f ${SSHD_CONFIG}"

sshd_prepare()
{
    mkdir -p "${SSHD_ETC}" "${PKG_TARGET}/var/empty"
    chown root:root "${PKG_TARGET}/var/empty"
    chmod 755 "${PKG_TARGET}/var/empty"
    [ -f "${SSHD_ETC}/ssh_host_ed25519_key" ] || \
        "${PKG_TARGET}/bin/ssh-keygen" -q -t ed25519 -N "" -f "${SSHD_ETC}/ssh_host_ed25519_key"
    [ -f "${SSHD_CONFIG}" ] || \
        sed "s|@VAR@|${PKG_VAR}|g" "${PKG_TARGET}/share/sshd_config.tpl" > "${SSHD_CONFIG}"
    "${SSHD}" -t -f "${SSHD_CONFIG}"
}

service_prestart()
{
    sshd_prepare
}

if [ -z "${SYNOPKG_PKGNAME}" ]; then
    # Standalone use (DSM 7 Task Scheduler)
    sshd_is_running() { [ -f "${PID_FILE}" ] && kill -0 "$(cat "${PID_FILE}")" 2>/dev/null; }

    [ "$(id -u)" = 0 ] || { echo "must run as root" >&2; exit 1; }

    case "$1" in
    start)
        sshd_is_running && { echo "already running"; exit 0; }
        sshd_prepare || exit 1
        ${SERVICE_COMMAND}
        ;;
    stop)
        sshd_is_running && kill "$(cat "${PID_FILE}")"
        ;;
    status)
        sshd_is_running && echo "running (pid $(cat "${PID_FILE}"))" || { echo "stopped"; exit 3; }
        ;;
    *)
        echo "usage: $0 start|stop|status" >&2; exit 2
        ;;
    esac
fi
