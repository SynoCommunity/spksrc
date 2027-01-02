#!/bin/sh

# Keep Prowlarr attached to the package service log across built-in updates.
# Prowlarr.Update stops the running process with SIGKILL and waits up to 10
# seconds for an external supervisor to restart it. Without this wrapper it
# starts Prowlarr itself, detaching stdout/stderr from prowlarr.log.

HOME_DIR="$1"
PROWLARR="$2"
CONFIG_DIR="$3"
SERVICE_PID_FILE="$4"
WAIT_TIMEOUT="${5:-90}"
PROWLARR_PID_FILE="${CONFIG_DIR}/prowlarr.pid"

case "${WAIT_TIMEOUT}" in
    ''|*[!0-9]*) WAIT_TIMEOUT=90 ;;
esac
if [ "${WAIT_TIMEOUT}" -gt 10 ]; then
    STOP_TIMEOUT=$((WAIT_TIMEOUT - 10))
else
    STOP_TIMEOUT="${WAIT_TIMEOUT}"
fi
[ "${STOP_TIMEOUT}" -lt 1 ] && STOP_TIMEOUT=1

child=""
child_started=0

child_running ()
{
    [ -r "/proc/${child}/stat" ] || return 1
    state=$(awk '{print $3}' "/proc/${child}/stat" 2>/dev/null)
    [ -n "${state}" ] && [ "${state}" != "Z" ]
}

stop_service ()
{
    if [ -n "${child}" ] && child_running; then
        kill -TERM "${child}" 2>/dev/null
        i=0
        while [ "${i}" -lt "${STOP_TIMEOUT}" ] && child_running; do
            sleep 1
            i=$((i + 1))
        done
        if child_running; then
            echo "Prowlarr did not stop within ${STOP_TIMEOUT}s; killing"
            kill -KILL "${child}" 2>/dev/null
        fi
        wait "${child}" 2>/dev/null
    fi
    exit 0
}

trap 'rm -f "${SERVICE_PID_FILE}" "${PROWLARR_PID_FILE}"' EXIT
trap stop_service TERM INT

while :; do
    rm -f "${PROWLARR_PID_FILE}"
    env HOME="${HOME_DIR}" "${PROWLARR}" -nobrowser -data="${CONFIG_DIR}" &
    child=$!

    if [ "${child_started}" -eq 0 ]; then
        # Wait for Prowlarr to create its PID file before reporting the service
        # as started, matching the generic start-stop-status readiness check.
        i=0
        while [ "${i}" -lt "${WAIT_TIMEOUT}" ]; do
            if ! kill -0 "${child}" 2>/dev/null; then
                break
            fi
            if [ -r "${PROWLARR_PID_FILE}" ] && [ "$(cat "${PROWLARR_PID_FILE}" 2>/dev/null)" = "${child}" ]; then
                child_started=1
                printf '%s\n' "$$" > "${SERVICE_PID_FILE}"
                break
            fi
            sleep 1
            i=$((i + 1))
        done
        if [ "${child_started}" -eq 0 ]; then
            kill -TERM "${child}" 2>/dev/null
            wait "${child}" 2>/dev/null
            exit 1
        fi
    fi

    wait "${child}" 2>/dev/null
    status=$?
    child=""

    if [ "${status}" -eq 0 ]; then
        exit 0
    fi

    if [ "${status}" -ge 128 ]; then
        echo "Prowlarr exited with status ${status}; restarting"
        sleep 1
        continue
    fi

    echo "Prowlarr exited with status ${status}"
    exit "${status}"
done
