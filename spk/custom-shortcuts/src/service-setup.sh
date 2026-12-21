# Custom Shortcuts service. The backend listens on a unix socket in the package var directory (DSM's nginx proxies
# /custom-shortcuts to it, see etc/custom-shortcuts.mustache), keeps the list in SQLite and writes DSM's app config.

CS_HOME="${SYNOPKG_PKGDEST}/share/custom-shortcuts"
NODE_BIN="/var/packages/Node.js_v22/target/usr/local/bin/node"
MIN_NODE="22.13.0"          # built-in node:sqlite
CS_SOCK="${SYNOPKG_PKGVAR}/custom-shortcuts.sock"

# Node.js must be v22 and at least MIN_NODE
node_ok () {
    v=$("${NODE_BIN}" --version 2>/dev/null | sed 's/^v//')
    [ -n "${v}" ] || return 1
    [ "$(printf '%s\n%s\n' "${MIN_NODE}" "${v}" | sort -V | head -n 1)" = "${MIN_NODE}" ] && [ "${v%%.*}" -eq 22 ]
}

SERVICE_COMMAND="${NODE_BIN} --disable-warning=ExperimentalWarning ${CS_HOME}/server.js --socket ${CS_SOCK} --db ${SYNOPKG_PKGVAR}/shortcuts.db --ui-dir ${SYNOPKG_PKGDEST}/app --base-config ${CS_HOME}/base-config.json --web ${CS_HOME}/web"
SVC_CWD="${CS_HOME}"
SVC_BACKGROUND=y
SVC_WRITE_PID=y

# nginx workers run as user 'http'. The socket directory is group 'http' with the setgid bit (mode 2770), so the socket
# (mode 0660, see server.js) belongs to sc-custom-shortcuts:http: nginx can connect, other local users cannot, so DSM's
# Access Control Profile and nginx cannot be bypassed by talking to the socket directly. The package user can do this
# itself on every start because it joins group http (SYSTEM_GROUP in the Makefile -> join-groupname).
restrict_socket_dir () {
    chgrp http "${SYNOPKG_PKGVAR}" && chmod 2770 "${SYNOPKG_PKGVAR}"
}

service_prestart () {
    rm -f "${CS_SOCK}"
    if ! node_ok; then
        echo "Node.js v22 >= ${MIN_NODE} is required (install or update the Node.js v22 package in Package Center)"
        exit 1    # the start wrapper ignores a return value; exit stops the start
    fi
    if ! restrict_socket_dir; then
        echo "Cannot give ${SYNOPKG_PKGVAR} to group http (the package user must be in group http)"
        exit 1
    fi
    umask 007
}
