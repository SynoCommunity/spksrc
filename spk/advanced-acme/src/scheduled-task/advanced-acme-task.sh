#!/bin/sh
# Boot-up task of Advanced ACME (SCHEDULED_TASK_BOOTUP), run by root: installs the
# certificates Advanced ACME has obtained or renewed in DSM, the way DSM installs its own
# Let's Encrypt certificates: locally with synowebapi, without a DSM account or 2-step
# verification.
#
#   advanced-acme-task.sh start <data folder> <run folder>
#
# "start" leaves an instance in the background, which takes over from an older one (after
# an upgrade). Every few seconds it looks for requests in <data folder>/queue. While there
# is nothing to do it does not touch the disks: the folder is read from the cache, and
# results go to <run folder>, in RAM. It ends once the package is uninstalled.
#
# The package user owns <data folder>. Root checks what it reads from there, never writes
# to it and runs nothing from the package. <run folder> belongs to root.
PKG=advanced-acme
PKG_USER=sc-$PKG
ACTION="$1"
Q="$2"
R="$3"
INTERVAL=5
# Seconds the package must stay missing: an upgrade replaces it only for a moment.
GRACE=120
PATH=/usr/bin:/bin:/usr/sbin:/sbin:/usr/syno/bin:/usr/syno/sbin
export PATH
umask 022

api() { synowebapi --exec "$@" 2>/dev/null | sed -n '/^{/,$p'; }

# put FILE TEXT: replace a result file atomically.
put() {
    _t="$(mktemp "$R/.tmp.XXXXXX")" || return 1
    printf '%s\n' "$2" >"$_t" && chmod 644 "$_t" && mv -f "$_t" "$R/$1"
}

heartbeat() {
    put heartbeat "time=$(date +%s)
error=$1"
}

# Certificate list for the target choice in Advanced ACME (names only, no keys): at
# start, after an installation and when Advanced ACME asks for it.
list_certs() {
    _c="$(api api=SYNO.Core.Certificate.CRT method=list version=1)"
    _j="$(printf '%s' "$_c" | jq -c '{certificates: [.data.certificates[]? | {desc, id, is_default, renewable,
        subject: {common_name: .subject.common_name}, valid_till, services: [.services[]? | {display_name}]}]}')" &&
        [ -n "$_j" ] && put certs.json "$_j"
    : >"$R/.listed"
}

# field NAME: a value of the request in $data.
field() { printf '%s\n' "$data" | sed -n "s/^$1=//p" | head -n1; }

# install_cert: import the certificate of the request in $data, set status, code and cid.
install_cert() {
    status=fail
    code=""
    cid=""
    for f in key cert chain; do
        field "${f}_b64" | base64 -d >"$WORK/$f.pem" 2>/dev/null
    done
    desc="$(field desc_b64 | base64 -d 2>/dev/null)"
    if ! openssl x509 -noout -in "$WORK/cert.pem" 2>/dev/null ||
        ! openssl pkey -noout -in "$WORK/key.pem" 2>/dev/null; then
        code=invalid_cert
        return
    fi
    if [ "${#desc}" -gt 120 ] || printf '%s' "$desc" | tr -d '\n' | grep -q '[[:cntrl:]]' ||
        [ "$(printf '%s' "$desc" | wc -l)" -gt 0 ]; then
        code=invalid_desc
        return
    fi
    # Empty description: the DSM default certificate. Replacing a certificate keeps the
    # services that use it.
    cid="$(api api=SYNO.Core.Certificate.CRT method=list version=1 | jq -r --arg d "$desc" \
        '[.data.certificates[]? | select(if $d == "" then .is_default == true else .desc == $d end)][0].id // empty')"
    case "$cid" in *[!A-Za-z0-9]*) cid="" ;; esac
    set -- api=SYNO.Core.Certificate method=import version=1 "key_tmp=\"$WORK/key.pem\"" \
        "cert_tmp=\"$WORK/cert.pem\"" "desc=$(jq -n --arg d "$desc" '$d')"
    openssl x509 -noout -in "$WORK/chain.pem" 2>/dev/null && set -- "$@" "inter_cert_tmp=\"$WORK/chain.pem\""
    [ -n "$cid" ] && set -- "$@" "id=\"$cid\""
    out="$(api "$@")"
    if [ "$(printf '%s' "$out" | jq -r '.success')" = true ]; then
        status=ok
        [ -n "$cid" ] || cid="$(printf '%s' "$out" | jq -r '.data.id // empty')"
    else
        code="$(printf '%s' "$out" | jq -r '.error.code // "unknown"')"
    fi
}

# install_requests: import the certificates Advanced ACME has handed over.
install_requests() {
    for req in "$Q"/queue/*.req; do
        [ -f "$req" ] || continue
        name="${req##*/}"
        name="${name%.req}"
        case "$name" in '' | *[!A-Za-z0-9._-]*) continue ;; esac
        # Read as the package user: a link in its folder then shows nothing the package
        # could not read itself.
        data="$(su -s /bin/sh "$PKG_USER" -c "head -c 262144 '$Q/queue/$name.req'" 2>/dev/null)"
        nonce="$(field nonce)"
        case "$nonce" in '' | *[!A-Za-z0-9]*) continue ;; esac
        # Done already; Advanced ACME has not picked up the result yet.
        [ "$(sed -n 's/^nonce=//p' "$R/$name.result" 2>/dev/null)" = "$nonce" ] && continue

        install_cert
        rm -f "$WORK/key.pem" "$WORK/cert.pem" "$WORK/chain.pem"
        put "$name.result" "nonce=$nonce
status=$status
code=$code
id=$cid
time=$(date +%s)"
        [ "$status" = ok ] && list_certs
    done
}

watch() {
    mkdir -p "$R" && chown root:root "$R" && chmod 755 "$R" || exit 1
    put pid "$$"
    if ! command -v jq >/dev/null 2>&1; then
        heartbeat jq_missing
        exit 1
    fi
    # Private folder for the files synowebapi imports.
    WORK="$(mktemp -d /tmp/advanced-acme.XXXXXX)" || exit 1
    list_certs
    heartbeat
    gone=0
    beat=0
    while :; do
        # A newer instance has taken over.
        owner=""
        read -r owner <"$R/pid" 2>/dev/null
        if [ "$owner" != "$$" ]; then
            rmdir "$WORK"
            exit 0
        fi
        if [ -d "/var/packages/$PKG" ]; then
            gone=0
        else
            gone=$((gone + INTERVAL))
            if [ "$gone" -ge "$GRACE" ]; then
                # Without a time, Advanced ACME takes the task as not set up.
                put heartbeat "ended=uninstalled"
                rmdir "$WORK"
                exit 0
            fi
        fi

        install_requests
        [ -e "$Q/list" ] && [ "$Q/list" -nt "$R/.listed" ] && list_certs
        beat=$((beat + INTERVAL))
        if [ "$beat" -ge 60 ]; then
            heartbeat
            beat=0
        fi
        sleep "$INTERVAL"
    done
}

case "$ACTION:$Q:$R" in
    start:/*:/run/?*)
        # Task Scheduler and the install guard wait for this script: detach.
        setsid /bin/sh "$0" watch "$Q" "$R" </dev/null >/dev/null 2>&1 &
        ;;
    watch:/*:/run/?*)
        watch
        ;;
    *)
        echo "usage: $0 start <data folder> /run/<folder>" >&2
        exit 1
        ;;
esac
exit 0
