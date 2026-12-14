#!/bin/sh
# Create a package's scheduled tasks and run its post-install hook. Run by the
# temporary root boot-up guard task the wizard creates and runs at once; that task
# deletes itself once this script is over, whatever its outcome.
DATA="$1"
. "$DATA" || exit 1
PKG_DIR=/var/packages/${PKG_NAME}
SYNOWEBAPI=/usr/syno/bin/synowebapi
LOG=/var/log/packages/${PKG_NAME}.log
P=$(printf '\045')

log() {
    echo "$(date "+${P}Y/${P}m/${P}d ${P}H:${P}M:${P}S")	install guard: $*" >> "${LOG}"
}

# Logged, and notified: the wizard is over, nobody would see it otherwise.
notify() {
    log "$*"
    /usr/syno/bin/synodsmnotify @administrators "${PKG_NAME}" "$*" >/dev/null 2>&1
}

if "${SYNOWEBAPI}" --help 2>&1 | grep -q -- '--exec-fastwebapi'; then
    api() { "${SYNOWEBAPI}" --exec-fastwebapi "$@"; }
    q() { printf '%s' "$1"; }
else
    api() { "${SYNOWEBAPI}" --exec "$@" runner=root; }
    q() { printf '"%s"' "$1"; }
fi

i=0
while [ ! -f "${PKG_DIR}/INFO" ] || \
      ! grep -q "^version=\"${PKG_VERSION}\"$" "${PKG_DIR}/INFO" 2>/dev/null || \
      [ -e "${PKG_DIR}/installing" ]; do
    i=$((i + 1))
    if [ "${i}" -gt 600 ]; then
        notify "Its scheduled tasks were not created: ${PKG_NAME} ${PKG_VERSION} was not installed within 10 minutes. Install it again, or create the tasks by hand in Task Scheduler."
        exit 0
    fi
    sleep 1
done

printf '%s\n' "${TASK_LINES}" | while IFS='|' read -r EVENT NAME FILE ARGS; do
    [ -n "${NAME}" ] || continue
    OPERATION="/bin/sh ${FILE} ${ARGS}"
    # Delete, then create. Through synowebapi (DSM 7.1 and 7.4), get on a missing task
    # reports it found, and set reports success and creates nothing.
    api api=SYNO.Core.EventScheduler method=delete version=1 task_name="$(q "${NAME}")" >/dev/null 2>&1
    RESULT=$(api api=SYNO.Core.EventScheduler method=create version=1 \
        task_name="$(q "${NAME}")" owner='{"0":"root"}' event="$(q "${EVENT}")" \
        enable=true depend_on_task="$(q '')" notify_enable=false notify_mail="$(q '')" \
        notify_if_error=false description="$(q "${NAME}")" operation_type="$(q script)" \
        operation="$(q "${OPERATION}")" 2>&1)
    case "${RESULT}" in
        *'"success":true'*|*'"success": true'*|*'"success" : true'*) ;;
        *) notify "The scheduled task ${NAME} could not be created: ${RESULT}" ;;
    esac
done

log "created scheduled tasks for ${PKG_NAME} ${PKG_VERSION}"

case "${TASK_LINES}" in
    *"bootup|"*)
        BOOT=$(printf '%s\n' "${TASK_LINES}" | awk -F'|' '$1 == "bootup" { print $3 "|" $4; exit }')
        BOOT_FILE=${BOOT%%|*}
        BOOT_ARGS=${BOOT#*|}
        /bin/sh "${BOOT_FILE}" ${BOOT_ARGS}
        ;;
esac

if [ -n "${POSTINSTALL_FILE}" ]; then
    /bin/sh "${POSTINSTALL_FILE}" ${POSTINSTALL_ARGS}
    [ "$?" -eq 0 ] || notify "The post-install script of ${PKG_NAME} failed, see ${LOG}"
fi
exit 0
