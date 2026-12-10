TASK_NAME=@TASK_NAME@
SPEC_SHA=@GUARD_SHA@
PKG_DIR=$(dirname "$(dirname @GUARD_DATA@)")
P=$(printf '\045')

SYNOWEBAPI=/usr/syno/bin/synowebapi
if "${SYNOWEBAPI}" --help 2>&1 | grep -q -- '--exec-fastwebapi'; then
    event_api() { "${SYNOWEBAPI}" --exec-fastwebapi "$@"; }
    q() { printf "${P}s" "$1"; }
else
    event_api() { "${SYNOWEBAPI}" --exec "$@" runner=root; }
    q() { printf "\"${P}s\"" "$1"; }
fi
cleanup() {
    event_api api=SYNO.Core.EventScheduler method=delete version=1 task_name="$(q "${TASK_NAME}")" >/dev/null 2>&1
    return 0
}

guard_ready() {
    [ -f @GUARD_SH@ ] && \
    [ "$(sha256sum @GUARD_DATA@ 2>/dev/null | cut -d ' ' -f1)" = "${SPEC_SHA}" ]
}

# Wait for the package's guard files/spec. The expected spec hash changes on a
# real upgrade, so this also waits for the new package files.
i=0
while ! guard_ready && [ "${i}" -lt 600 ]; do
    i=$((i + 1))
    sleep 1
done
if ! guard_ready; then
    cleanup
    exit 0
fi
i=0
while [ -e "${PKG_DIR}/installing" ] && [ "${i}" -lt 1200 ]; do
    i=$((i + 1))
    sleep 1
done

/bin/sh @GUARD_SH@ @GUARD_DATA@
status=$?
cleanup
exit "${status}"
