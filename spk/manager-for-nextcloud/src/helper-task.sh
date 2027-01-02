#!/bin/sh
# Boot-up task of Manager for Nextcloud: runs the package's program as a helper
# with root rights. The helper takes requests of a fixed list from the
# package's own account over a local socket and checks each of them.
#
# This script belongs to root. It holds the SHA-256 of the program it was built
# with, starts only a root-owned copy with that checksum, and so nothing the
# package's account could have put in its place.
PKG=manager-for-nextcloud
TRUSTED=@SHA256@
SELF="/var/packages/${PKG}/scripts/scheduled_task_bootup"
BIN="/var/packages/${PKG}/target/bin/ncmanager"
RUN=/run/ncm-helper-community
PATH=/usr/syno/sbin:/usr/syno/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
umask 077

if [ "$1" = start ]; then
    # Task Scheduler waits for its command: go on in the background.
    setsid /bin/sh "${SELF}" run </dev/null >/dev/null 2>&1 &
    exit 0
fi

# Only one at a time; the one that runs notices a new version by itself.
PID=$(cat "${RUN}/task.pid" 2>/dev/null)
if [ -n "${PID}" ] && [ "${PID}" != "$$" ] && grep -q "${SELF}" "/proc/${PID}/cmdline" 2>/dev/null; then
    exit 0
fi

GID=$(awk -F: -v u="sc-${PKG}" '$1 == u { print $4 }' /etc/passwd)
[ -n "${GID}" ] || exit 1
mkdir -p "${RUN}"
chown "root:${GID}" "${RUN}"
chmod 750 "${RUN}"
echo "$$" > "${RUN}/task.pid"
OWN=$(sha256sum "${SELF}" | cut -d' ' -f1)

# What the application shows about this task.
state()
{
    printf '{"state":"%s","sha256":"%s","time":%s}\n' "$1" "${TRUSTED}" "$(date +%s)" > "${RUN}/task.json"
    chgrp "${GID}" "${RUN}/task.json"
    chmod 640 "${RUN}/task.json"
}

while :; do
    if [ ! -d "/var/packages/${PKG}" ]; then
        rm -rf "${RUN}"
        exit 0
    fi
    # After an upgrade: go on with the script of the new version, which has the
    # checksum of the new program. Only a complete file that belongs to root.
    if [ "$(stat -c '%u' "${SELF}" 2>/dev/null)" = 0 ] && \
       [ "$(tail -n 1 "${SELF}")" = "# end" ] && \
       [ "$(sha256sum "${SELF}" | cut -d' ' -f1)" != "${OWN}" ]; then
        exec /bin/sh "${SELF}" run
    fi
    if cp "${BIN}" "${RUN}/ncm.new" 2>/dev/null; then
        if [ "$(sha256sum "${RUN}/ncm.new" | cut -d' ' -f1)" = "${TRUSTED}" ]; then
            mv -f "${RUN}/ncm.new" "${RUN}/ncm"
            chmod 700 "${RUN}/ncm"
            state running
            # Ends when the package's program changes or the package is gone.
            "${RUN}/ncm" helper --package "${PKG}" --socket "${RUN}/helper.sock"
            state stopped
            sleep 2
            continue
        fi
        rm -f "${RUN}/ncm.new"
        state needs_approval
    else
        state missing
    fi
    sleep 15
done
# end
