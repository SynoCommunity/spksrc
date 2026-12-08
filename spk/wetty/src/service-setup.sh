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
# Fixed Origin: nginx sends exactly this and WeTTY allows only this
WETTY_ORIGIN="http://wetty.invalid"

PROOF_SOCK="${SYNOPKG_PKGVAR}/backend/proof.sock"          # private: the sshpass stand-in -> gate

# BEGIN ssh-target
# Which sshd WeTTY signs in to, found by reading sshd_config files, so no port is fixed here: DSM's own sshd first (it keeps
# DSM's PAM: auto-block, IP blocklist, LDAP and domain accounts), else the SynoCommunity OpenSSH package's sshd (then its own
# ssh client is put first in PATH: that sshd offers only post-quantum key exchange, which DSM's ssh client cannot do).
# Decided each time the service starts.
# With the separate "WeTTY Extensions" package (wetty-exts) installed and set up (one root Task Scheduler task, see its docs), the
# sign-in needs no password: its PAM module is in DSM's /etc/pam.d/sshd (the OpenSSH package's sshd reads the same file when its
# PAM can use DSM's modules), and its "sshpass" stand-in, which WeTTY runs for the password, types the proof of the DSM session
# the gate has verified instead of a password. Without that package nothing here changes.
DSM_SSHD_CONFIG="${DSM_SSHD_CONFIG:-/etc/ssh/sshd_config}"
OPENSSH_PKG="${OPENSSH_PKG:-/var/packages/openssh}"
SEAMLESS_BIN="${SEAMLESS_BIN:-/var/packages/wetty-exts/target/bin/sshpass}"   # the stand-in, from the wetty-exts package
SEAMLESS_MODULE="${SEAMLESS_MODULE:-/usr/local/lib/wetty-exts/pam_dsm_session.so}"   # the root-owned copy the PAM line names
PAM_SSHD_FILE="${PAM_SSHD_FILE:-/etc/pam.d/sshd}"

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

# Can the sign-in use the DSM session instead of a password with this kind of sshd ("dsm" or "openssh")? Needs the wetty-exts
# sshpass stand-in, the PAM module (root-owned copy) and its line in the PAM file; the OpenSSH package's sshd must also be built with PAM.
seamless_ok () {
    [ -x "${SEAMLESS_BIN}" ] && [ -f "${SEAMLESS_MODULE}" ] && grep -qs 'pam_dsm_session\.so' "${PAM_SSHD_FILE}" || return 1
    case "$1" in
    dsm) return 0 ;;
    openssh) grep -qs 'libpam\.so' "${OPENSSH_PKG}/target/sbin/sshd" "${OPENSSH_PKG}/target/libexec/sshd-auth" "${OPENSSH_PKG}/target/libexec/sshd-session" ;;
    esac
}

# The environment prefix for the service command for a target kind
target_env () {
    path="${PATH}"
    [ "$1" = openssh ] && path="${OPENSSH_PKG}/target/bin:${path}"
    if seamless_ok "$1"; then
        echo "env PATH=${SEAMLESS_BIN%/*}:${path} WETTY_PROOF_SOCKET=${PROOF_SOCK} "
    elif [ "$1" = openssh ]; then
        echo "env PATH=${path} "
    fi
}
# END ssh-target

SSH_TARGET="$(pick_ssh_target)"
SSH_PORT="${SSH_TARGET% *}"
SSH_ENV="$(target_env "${SSH_TARGET#* }")"
# only when the sign-in uses the DSM session: the gate also answers the sshpass stand-in on this private socket
GATE_PROOF=""
SSH_PASS=""
# WeTTY runs "sshpass -p <this> ssh ..." when it has a password; the stand-in ignores the value
case "${SSH_ENV}" in *WETTY_PROOF_SOCKET*) GATE_PROOF="--proof-socket ${PROOF_SOCK} "; SSH_PASS="--ssh-pass unused " ;; esac

# Node.js must be v22 and at least MIN_NODE
node_ok () {
    v=$("${NODE_BIN}" --version 2>/dev/null | sed 's/^v//')
    [ -n "${v}" ] || return 1
    [ "$(printf '%s\n%s\n' "${MIN_NODE}" "${v}" | sort -V | head -n 1)" = "${MIN_NODE}" ] && [ "${v%%.*}" -eq 22 ]
}

# The gate starts WeTTY itself (everything after "--") and stops with it
SERVICE_COMMAND="${SSH_ENV}${NODE_BIN} ${GATE_JS} --listen ${WETTY_SOCK} --backend ${BACKEND_SOCK} ${GATE_PROOF}-- ${NODE_BIN} ${WETTY_HOME}/build/main.js --socket ${BACKEND_SOCK} --base /wetty --title WeTTY --ssh-host 127.0.0.1 --ssh-port ${SSH_PORT} --ssh-auth password ${SSH_PASS}--force-ssh --known-hosts /dev/null --ssh-config ${SSH_CONFIG} --allowed-origin ${WETTY_ORIGIN}"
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
    rm -f "${WETTY_SOCK}" "${BACKEND_SOCK}" "${PROOF_SOCK}"
    printf 'Host *\n    LogLevel ERROR\n' > "${SSH_CONFIG}"
    case "${SSH_ENV}" in *WETTY_PROOF_SOCKET*) echo "${SSH_TARGET} seamless" ;; *) echo "${SSH_TARGET}" ;; esac > "${SYNOPKG_PKGVAR}/ssh-target"   # which sshd this start chose, for troubleshooting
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
