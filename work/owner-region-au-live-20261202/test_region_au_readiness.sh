#!/bin/sh
# Synthetic readiness tests: no systemd, network listener or device is used.
set -u
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
TOOL=$HERE/region_au_readiness.sh
TMP=$(mktemp -d "${TMPDIR:-/tmp}/au-readiness.XXXXXX") || exit 1
trap 'rm -rf "$TMP"' EXIT HUP INT TERM

BIN=$TMP/bin
PROC=$TMP/proc
mkdir -p "$BIN" "$PROC/net"
ACTIVE=$TMP/active-units
SYSTEMCTL_LOG=$TMP/systemctl.log
SLEEP_COUNT=$TMP/sleep-count
EXPECTED=$TMP/expected.log

cat >"$BIN/systemctl" <<'EOF'
#!/bin/sh
[ "$#" -eq 3 ] || exit 2
[ "$1" = is-active ] && [ "$2" = --quiet ] || exit 2
printf '%s\n' "$3" >>"$AU_READY_SYSTEMCTL_LOG"
while IFS= read -r active; do
    [ "$active" = "$3" ] && exit 0
done <"$AU_READY_ACTIVE"
exit 3
EOF
cat >"$BIN/sleep" <<'EOF'
#!/bin/sh
[ "$#" -eq 1 ] && [ "$1" = 1 ] || exit 2
count=$(cat "$AU_READY_SLEEP_COUNT")
count=$((count + 1))
printf '%s\n' "$count" >"$AU_READY_SLEEP_COUNT"
if [ "$AU_READY_LISTENER_AFTER" -gt 0 ] &&
    [ "$count" -ge "$AU_READY_LISTENER_AFTER" ]; then
    printf '  0: 01002A0A:0016 00000000:0000 0A 00000000:00000000 00:00000000 00000000 0 0 12345\n' \
        >"$AU_READY_PROC/net/tcp"
fi
exit 0
EOF
chmod 0755 "$BIN/systemctl" "$BIN/sleep"
PATH=$BIN:$PATH
AU_READY_PROC=$PROC
AU_READY_SYSTEMCTL_LOG=$SYSTEMCTL_LOG
AU_READY_ACTIVE=$ACTIVE
AU_READY_SLEEP_COUNT=$SLEEP_COUNT
export PATH AU_READY_PROC AU_READY_SYSTEMCTL_LOG AU_READY_ACTIVE AU_READY_SLEEP_COUNT

PASS=0
FAILED=0
check() {
    description=$1
    shift
    if "$@"; then
        PASS=$((PASS + 1))
    else
        FAILED=$((FAILED + 1))
        printf 'FAIL: %s\n' "$description"
    fi
}
check_contains() {
    if printf '%s\n' "$1" | grep -F -- "$2" >/dev/null 2>&1; then
        PASS=$((PASS + 1))
    else
        FAILED=$((FAILED + 1))
        printf 'FAIL: expected [%s] in output: %s\n' "$2" "$1"
    fi
}

reset_fixture() {
    cat >"$ACTIVE" <<'EOF'
ioniq-owner-ethernet.service
ioniq-owner-auth.service
ioniq-owner-web.service
EOF
    : >"$SYSTEMCTL_LOG"
    printf '0\n' >"$SLEEP_COUNT"
    : >"$PROC/net/tcp"
    : >"$PROC/net/tcp6"
}

test_delayed_listener_success() {
    reset_fixture
    AU_READY_LISTENER_AFTER=2
    export AU_READY_LISTENER_AFTER
    out=$(sh "$TOOL" 4 2>"$TMP/err")
    check_contains "$out" 'au-readiness: ready units=ioniq-owner-ethernet.service,ioniq-owner-auth.service,ioniq-owner-web.service listener=10.42.0.1:22'
    check 'listener appeared after two bounded polls' test "$(cat "$SLEEP_COUNT")" = 2
    : >"$EXPECTED"
    poll=0
    while [ "$poll" -lt 3 ]; do
        printf '%s\n' ioniq-owner-ethernet.service ioniq-owner-auth.service \
            ioniq-owner-web.service >>"$EXPECTED"
        poll=$((poll + 1))
    done
    check 'only the three owner recovery units were queried' cmp -s "$EXPECTED" "$SYSTEMCTL_LOG"
    check 'success emitted no error' test ! -s "$TMP/err"
}

test_timeout_refuses_precisely() {
    reset_fixture
    AU_READY_LISTENER_AFTER=0
    export AU_READY_LISTENER_AFTER
    if sh "$TOOL" 2 >"$TMP/out" 2>"$TMP/err"; then
        FAILED=$((FAILED + 1))
        printf 'FAIL: missing wired listener unexpectedly passed readiness\n'
    else
        rc=$?
        check 'timeout exits failure' test "$rc" = 1
    fi
    err=$(cat "$TMP/err")
    check_contains "$err" 'au-readiness: timeout after 2s; inactive=none; listener=10.42.0.1:22-unavailable'
    check 'timeout polls only the three owner recovery units' test \
        "$(wc -l <"$SYSTEMCTL_LOG" | tr -d ' ')" = 9
    check 'timeout error is written to stderr' test ! -s "$TMP/out"
}

test_delayed_listener_success
test_timeout_refuses_precisely
printf 'checks passed=%s failed=%s\n' "$PASS" "$FAILED"
[ "$FAILED" -eq 0 ]
