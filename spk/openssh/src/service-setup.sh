# OpenSSH sshd service setup, DSM 6: the package runs sshd as root.
# DSM 7 starts it from root scheduled tasks instead: see openssh-task.sh.

SSHD_ETC="${SYNOPKG_PKGVAR}/etc"
SSHD_CONFIG="${SSHD_ETC}/sshd_config"
# Set by PidFile in sshd_config; sshd daemonizes itself
PID_FILE="${SSHD_ETC}/sshd.pid"
SSHD="${SYNOPKG_PKGDEST}/sbin/sshd"

SERVICE_COMMAND="${SSHD} -f ${SSHD_CONFIG}"

service_prestart()
{
    mkdir -p "${SSHD_ETC}" "${SYNOPKG_PKGDEST}/var/empty"
    chown root:root "${SYNOPKG_PKGDEST}/var/empty"
    chmod 755 "${SYNOPKG_PKGDEST}/var/empty"
    [ -f "${SSHD_ETC}/ssh_host_ed25519_key" ] || \
        "${SYNOPKG_PKGDEST}/bin/ssh-keygen" -q -t ed25519 -N "" -f "${SSHD_ETC}/ssh_host_ed25519_key"
    [ -f "${SSHD_CONFIG}" ] || \
        sed "s|@VAR@|${SYNOPKG_PKGVAR}|g" "${SYNOPKG_PKGDEST}/share/sshd_config.tpl" > "${SSHD_CONFIG}"
    "${SSHD}" -t -f "${SSHD_CONFIG}"
}
