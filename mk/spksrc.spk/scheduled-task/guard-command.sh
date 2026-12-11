TASK_NAME=@TASK_NAME@
SPEC_SHA=@GUARD_SHA@
SCRIPT_SHA=@GUARD_SH_SHA@
PKG_DIR=$(dirname "$(dirname @GUARD_DATA@)")
PKG_NAME=$(basename "${PKG_DIR}")
P=$(printf '\045')

# A timeout is logged to the package's log, beside the installer's lines, and notified:
# the wizard already said the tasks were on their way.
notify() {
    echo "$(date "+${P}Y/${P}m/${P}d ${P}H:${P}M:${P}S")	install guard: $1" >> "/var/log/packages/${PKG_NAME}.log"
    /usr/syno/bin/synodsmnotify @administrators "${PKG_NAME}" "$1" >/dev/null 2>&1
}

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

# Both the guard script and its data, checked against the hashes of this build.
guard_ready() {
    [ "$(sha256sum @GUARD_SH@ 2>/dev/null | cut -d ' ' -f1)" = "${SCRIPT_SHA}" ] && \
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
    notify "Its scheduled tasks were not created: the package was not installed within 10 minutes. Install it again, or create the tasks by hand in Task Scheduler."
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
