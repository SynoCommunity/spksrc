# WeTTY service setup. DSM's nginx proxies /wetty (see etc/wetty.mustache) to the gate (share/wetty-gate/gate.js) on a
# unix socket in the package var directory. The gate checks that the caller has a signed-in DSM session and only then
# passes the request to WeTTY, which listens on a private socket only the package user can reach. Users sign in to this
# NAS over SSH from there.

WETTY_HOME="${SYNOPKG_PKGDEST}/share/wetty"
NODE_BIN="/var/packages/Node.js_v22/target/usr/local/bin/node"
MIN_NODE="22.23.4"          # WeTTY 4.2.x engines: ^22.23.4 || ^24.22.1 || >=26.12.1
GATE_JS="${SYNOPKG_PKGDEST}/share/wetty-gate/gate.js"
WETTY_SOCK="${SYNOPKG_PKGVAR}/wetty.sock"                  # public: nginx -> gate
BACKEND_SOCK="${SYNOPKG_PKGVAR}/backend/wetty.sock"        # private: gate -> WeTTY (directory is mode 700)
# ssh options for the local login: only errors are printed (no "Permanently added ... to the list of known hosts")
SSH_CONFIG="${SYNOPKG_PKGVAR}/ssh_config"
# The host keys of the sshd WeTTY signs in to, written at each start from that sshd's own public keys (see known_hosts_lines)
KNOWN_HOSTS="${SYNOPKG_PKGVAR}/known_hosts"
# Fixed Origin: nginx sends exactly this and WeTTY allows only this
WETTY_ORIGIN="http://wetty.invalid"

# BEGIN ssh-target
# Which sshd WeTTY signs in to, found by reading sshd_config files, so no port is fixed here. DSM's own sshd comes first (it
# keeps DSM's PAM: auto-block, IP blocklist, LDAP and domain accounts). The SynoCommunity OpenSSH package's sshd is used
# only when DSM's is not listening on loopback, and then its own ssh client is put first in PATH (that sshd offers only
# post-quantum key exchange, which DSM's ssh client cannot do). Decided each time the service starts.
DSM_SSHD_CONFIG="${DSM_SSHD_CONFIG:-/etc/ssh/sshd_config}"
OPENSSH_PKG="${OPENSSH_PKG:-/var/packages/openssh}"

# Every port the sshd_config can listen on, in file order (Port, default 22, and any ListenAddress written host:port)
sshd_ports () {
    [ -r "$1" ] || return 1
    awk '
        /^[[:space:]]*#/ { next }
        { k = tolower($1) }
        k == "match" { exit }
        k == "port" && $2 ~ /^[0-9]+$/ { ports[++np] = $2 }
        k == "listenaddress" {
            nl++; a = $2
            if (a ~ /^\[.*\]:[0-9]+$/ || (a !~ /:.*:/ && a ~ /:[0-9]+$/)) { sub(/.*:/, "", a); ex[++ne] = a } else { bare++ }
        }
        END {
            if (!np) { ports[++np] = 22 }
            if (!nl || bare) { for (i = 1; i <= np; i++) { print ports[i] } }
            for (i = 1; i <= ne; i++) { print ex[i] }
        }' "$1"
}

# Is something listening on this port where 127.0.0.1 reaches it (any IPv4 address, loopback, or IPv6 any)?
sshd_listening () {
    hex=$(printf '%04X' "$1")
    awk -v h="${hex}" '
        FNR == 1 { next }
        $4 == "0A" { n = split($2, a, ":"); if (a[n] == h && $2 ~ /^(00000000|0100007F|00000000000000000000000000000000|0000000000000000FFFF00000100007F):/) { found = 1 } }
        END { exit !found }' /proc/net/tcp /proc/net/tcp6 2>/dev/null
}

# Prints "<port> dsm" or "<port> openssh"
pick_ssh_target () {
    dsm=$(sshd_ports "${DSM_SSHD_CONFIG}")
    [ -n "${dsm}" ] || dsm=22
    for p in ${dsm}; do
        if sshd_listening "${p}"; then echo "${p} dsm"; return 0; fi
    done
    for c in "${OPENSSH_PKG}/var/etc/sshd_config" "${OPENSSH_PKG}/target/var/etc/sshd_config"; do   # DSM 7, DSM 6
        for p in $(sshd_ports "${c}"); do
            if sshd_listening "${p}"; then echo "${p} openssh"; return 0; fi
        done
    done
    set -- ${dsm}
    echo "$1 dsm"
}

# known_hosts lines for the chosen sshd, from its own public host keys (world-readable), so that ssh checks it really is that
# sshd. Without them ssh would take any server on the port: when the sshd is down (stopped, restarting, upgrading), any program
# on the NAS could listen on a port of 1024 or higher (the OpenSSH package's default port, or DSM's SSH moved to a high port) and would
# be handed the password typed in WeTTY. $1 = dsm|openssh, $2 = port
DSM_HOST_KEYS="${DSM_HOST_KEYS:-/etc/ssh}"
known_hosts_lines () {
    case "$1" in
    openssh) dirs="${OPENSSH_PKG}/var/etc ${OPENSSH_PKG}/target/var/etc" ;;   # DSM 7, DSM 6
    *) dirs="${DSM_HOST_KEYS}" ;;
    esac
    if [ "$2" = 22 ]; then host="127.0.0.1"; else host="[127.0.0.1]:$2"; fi
    for d in ${dirs}; do
        for k in "${d}"/ssh_host_*_key.pub; do
            [ -r "${k}" ] || continue
            awk -v h="${host}" 'NF >= 2 && $1 ~ /^(ssh-|ecdsa-|sk-)/ { print h, $1, $2; exit }' "${k}"
        done
    done
}
# END ssh-target

SSH_TARGET="$(pick_ssh_target)"
SSH_PORT="${SSH_TARGET% *}"
if [ "${SSH_TARGET#* }" = "openssh" ]; then
    SSH_ENV="env PATH=${OPENSSH_PKG}/target/bin:${PATH} "
else
    SSH_ENV=""
fi

# Node.js must be v22 and at least MIN_NODE
node_ok () {
    v=$("${NODE_BIN}" --version 2>/dev/null | sed 's/^v//')
    [ -n "${v}" ] || return 1
    [ "$(printf '%s\n%s\n' "${MIN_NODE}" "${v}" | sort -V | head -n 1)" = "${MIN_NODE}" ] && [ "${v%%.*}" -eq 22 ]
}

# The gate starts WeTTY itself (everything after "--") and stops with it
SERVICE_COMMAND="${SSH_ENV}${NODE_BIN} ${GATE_JS} --listen ${WETTY_SOCK} --backend ${BACKEND_SOCK} -- ${NODE_BIN} ${WETTY_HOME}/build/main.js --socket ${BACKEND_SOCK} --base /wetty --title WeTTY --ssh-host 127.0.0.1 --ssh-port ${SSH_PORT} --ssh-auth password --force-ssh --known-hosts ${KNOWN_HOSTS} --ssh-config ${SSH_CONFIG} --allowed-origin ${WETTY_ORIGIN}"
SVC_CWD="${WETTY_HOME}"
SVC_BACKGROUND=y
SVC_WRITE_PID=y

# nginx workers run as user 'http'. The socket directory is group 'http' with the setgid bit (mode 2770), so the socket
# the gate creates under umask 007 is sc-wetty:http, no access for others (a socket's execute bits mean nothing): nginx can connect, other local users cannot, and DSM's
# Access Control Profile for /wetty cannot be bypassed by talking to the socket directly. The package user can do
# this itself on every start because it joins group http (SYSTEM_GROUP in the Makefile -> join-groupname).
restrict_socket_dir () {
    chgrp http "${SYNOPKG_PKGVAR}" && chmod 2770 "${SYNOPKG_PKGVAR}"
}

service_prestart () {
    rm -f "${WETTY_SOCK}" "${BACKEND_SOCK}"
    printf 'Host *\n    LogLevel ERROR\n' > "${SSH_CONFIG}"
    # WeTTY turns strict host key checking on when it is given a known_hosts file; an sshd whose keys cannot be read is refused
    known_hosts_lines "${SSH_TARGET#* }" "${SSH_PORT}" > "${KNOWN_HOSTS}"
    [ -s "${KNOWN_HOSTS}" ] || echo "No readable host key for the ${SSH_TARGET#* } sshd: WeTTY cannot sign in (Host key verification failed) until it has one; then restart WeTTY"
    echo "${SSH_TARGET}" > "${SYNOPKG_PKGVAR}/ssh-target"   # which sshd this start chose, for troubleshooting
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
