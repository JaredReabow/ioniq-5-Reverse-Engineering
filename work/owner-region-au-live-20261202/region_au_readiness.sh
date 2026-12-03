#!/bin/sh
# Wait only for the three owner recovery services and wired SSH readiness.
# The systemd unit supplies a fixed 60-second bound before running the pinned
# loader hook; the optional bound and proc path keep this helper testable.
set -u
LC_ALL=C
export LC_ALL

TIMEOUT=${1:-60}
PROC=${AU_READY_PROC:-/proc}
SYSTEMCTL=${AU_READY_SYSTEMCTL:-systemctl}
SLEEP=${AU_READY_SLEEP:-sleep}
SERVICES='ioniq-owner-ethernet.service ioniq-owner-auth.service ioniq-owner-web.service'

usage() {
    printf 'usage: %s [timeout-seconds 1..120]\n' "$0" >&2
    exit 64
}

[ "$#" -le 1 ] || usage
case $TIMEOUT in ''|*[!0-9]*) usage ;; esac
[ "$TIMEOUT" -ge 1 ] && [ "$TIMEOUT" -le 120 ] || usage

command -v "$SYSTEMCTL" >/dev/null 2>&1 || {
    printf 'au-readiness: systemctl unavailable: %s\n' "$SYSTEMCTL" >&2
    exit 1
}
command -v "$SLEEP" >/dev/null 2>&1 || {
    printf 'au-readiness: sleep unavailable: %s\n' "$SLEEP" >&2
    exit 1
}

tcp_listener() {
    table=$1
    [ -f "$table" ] || return 1
    while read -r _ local_addr _ state _rest; do
        case "$local_addr" in
            01002A0A:0016|00000000:0016|0000000000000000FFFF000001002A0A:0016)
                [ "$state" = 0A ] && return 0
                ;;
        esac
    done <"$table"
    return 1
}

wired_recovery() {
    tcp_listener "$PROC/net/tcp" && return 0
    tcp_listener "$PROC/net/tcp6"
}

pending_services() {
    PENDING_SERVICES=
    for service in $SERVICES; do
        if ! "$SYSTEMCTL" is-active --quiet "$service" >/dev/null 2>&1; then
            PENDING_SERVICES="${PENDING_SERVICES}${PENDING_SERVICES:+ }$service"
        fi
    done
}

remaining=$TIMEOUT
while :; do
    pending_services
    if [ -z "$PENDING_SERVICES" ] && wired_recovery; then
        printf 'au-readiness: ready units=ioniq-owner-ethernet.service,ioniq-owner-auth.service,ioniq-owner-web.service listener=10.42.0.1:22\n'
        exit 0
    fi

    if [ "$remaining" -eq 0 ]; then
        inactive=${PENDING_SERVICES:-none}
        if wired_recovery; then
            listener=available
        else
            listener=10.42.0.1:22-unavailable
        fi
        printf 'au-readiness: timeout after %ss; inactive=%s; listener=%s\n' \
            "$TIMEOUT" "$inactive" "$listener" >&2
        exit 1
    fi

    "$SLEEP" 1 || {
        printf 'au-readiness: sleep failed while waiting for units and listener\n' >&2
        exit 1
    }
    remaining=$((remaining - 1))
done
