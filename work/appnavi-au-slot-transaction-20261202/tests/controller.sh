#!/bin/sh
set -eu

BASE=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
CTL="$BASE/bin/au-slot-ctl.sh"
TMPROOT=$(mktemp -d "${TMPDIR:-/tmp}/au-slot-ctl-tests.XXXXXX")
trap 'rm -rf "$TMPROOT"' EXIT HUP INT TERM

PASS=0
CTL_RC=0
MAP_SHA=f5414e71d4e81a4b6cd85d1d41eda5edcc0833e0743e7b1a29178bc93d576c1c

ok() {
    PASS=$((PASS + 1))
    printf 'PASS %s\n' "$1"
}

fail() {
    printf 'FAIL %s\n' "$1" >&2
    exit 1
}

sha() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{print $1}'
    else
        shasum -a 256 "$1" | awk '{print $1}'
    fi
}

mode_of() {
    if stat -c '%a' "$1" >/dev/null 2>&1; then
        stat -c '%a' "$1"
    else
        stat -f '%Lp' "$1"
    fi
}

make_stubs() {
    cat >"$TMPROOT/target-wrapper.sh" <<'EOF'
#!/bin/sh
[ "$#" -eq 1 ] || exit 64
exec /bin/sh -c "$1"
EOF
    chmod 755 "$TMPROOT/target-wrapper.sh"

    cat >"$TMPROOT/stub-tx.sh" <<'EOF'
#!/bin/sh
set -eu
ROOT=/
STATE=
ACTION=
while [ "$#" -gt 0 ]; do
    case "$1" in
        --root)
            ROOT=$2
            shift 2
            ;;
        --state)
            STATE=$2
            shift 2
            ;;
        verify|activate|rollback)
            ACTION=$1
            shift
            ;;
        *)
            shift
            ;;
    esac
done

case "$ROOT" in
    /) ROOT= ;;
    */) ROOT=${ROOT%/} ;;
esac
POINTER="$ROOT/update/activeNaviPath"

printf '%s\n' "$ACTION" >>"${CTL_TEST_CALL_LOG:-/dev/null}"

case "$ACTION" in
    verify)
        if [ "${CTL_TEST_VERIFY_FAIL:-0}" = 1 ]; then
            printf 'stub verify failed\n' >&2
            exit 9
        fi
        printf 'au-slot-tx 1.1.0\nstub VERIFIED\n'
        exit 0
        ;;
    activate)
        case "${CTL_TEST_ACTIVATE_SCENARIO:-normal}" in
            normal)
                printf '%s' /navi/Bin/AppNavi >"$POINTER"
                printf 'activated\n' >"$STATE/status"
                printf 'au-slot-tx 1.1.0\nstub ACTIVATED\n'
                exit 0
                ;;
            fail_stock)
                printf 'stub activation failed before pointer\n' >&2
                exit 7
                ;;
            fail_au)
                printf '%s' /navi/Bin/AppNavi >"$POINTER"
                printf 'stub activation failed after pointer\n' >&2
                exit 7
                ;;
            post_status_bad)
                printf '%s' /navi/Bin/AppNavi >"$POINTER"
                printf 'prepared\n' >"$STATE/status"
                printf 'stub activation returned success with stale status\n'
                exit 0
                ;;
            post_pointer_foreign)
                printf '%s' /navi/Bin/NotAppNavi >"$POINTER"
                printf 'activated\n' >"$STATE/status"
                printf 'stub activation returned success with foreign pointer\n'
                exit 0
                ;;
            update_mode_bad)
                printf '%s' /navi/Bin/AppNavi >"$POINTER"
                printf 'activated\n' >"$STATE/status"
                cp "$ROOT/mounts_update_ro" "$ROOT/mounts"
                printf 'stub activation returned success with update ro\n'
                exit 0
                ;;
            *)
                printf 'unknown stub activation scenario\n' >&2
                exit 66
                ;;
        esac
        ;;
    rollback)
        if [ "${CTL_TEST_ROLLBACK_FAIL:-0}" = 1 ]; then
            printf 'stub rollback failed\n' >&2
            exit 8
        fi
        cp "$STATE/pointer.preimage" "$POINTER"
        printf 'rolled-back\n' >"$STATE/status"
        if [ "${CTL_TEST_ROLLBACK_RESTORE_MOUNTS:-0}" = 1 ]; then
            cp "$ROOT/mounts_rw" "$ROOT/mounts"
        fi
        printf 'au-slot-tx 1.1.0\nstub ROLLED BACK\n'
        exit 0
        ;;
    *)
        printf 'unknown stub action\n' >&2
        exit 65
        ;;
esac
EOF
    chmod 755 "$TMPROOT/stub-tx.sh"
}

new_case() {
    CASE=$1
    ROOT="$CASE/root"
    STATE="$ROOT/rw_data/au-state"
    mkdir -p "$ROOT/update" "$ROOT/navi/Bin" "$ROOT/navi2/Bin" \
        "$STATE" "$CASE/runs"
    printf 'stock fixture\n' >"$ROOT/navi2/Bin/AppNavi"
    printf 'AU fixture\n' >"$ROOT/navi/Bin/AppNavi"
    chmod 755 "$ROOT/navi/Bin/AppNavi" "$ROOT/navi2/Bin/AppNavi"
    printf '%s\n' 'boot-123' >"$ROOT/boot_id"

    printf 'fake %s ext4 rw 0 0\n' "$ROOT/update" >"$ROOT/mounts_rw"
    printf 'fake %s ext4 ro 0 0\n' "$ROOT/navi" >>"$ROOT/mounts_rw"
    printf 'fake %s ext4 ro 0 0\n' "$ROOT/navi2" >>"$ROOT/mounts_rw"
    printf 'fake %s ext4 ro 0 0\n' "$ROOT/update" >"$ROOT/mounts_update_ro"
    printf 'fake %s ext4 ro 0 0\n' "$ROOT/navi" >>"$ROOT/mounts_update_ro"
    printf 'fake %s ext4 ro 0 0\n' "$ROOT/navi2" >>"$ROOT/mounts_update_ro"
    cp "$ROOT/mounts_rw" "$ROOT/mounts"

    printf '%s' /navi2/Bin/AppNavi >"$ROOT/update/activeNaviPath"
    printf 'fixture manifest\n' >"$STATE/installed.tsv"
    printf '%s' /navi2/Bin/AppNavi >"$STATE/pointer.preimage"
    sha "$STATE/pointer.preimage" >"$STATE/pointer.preimage.sha256"
    printf '700\t0\t0\t-\n' >"$STATE/pointer.preimage.meta"
    sha "$STATE/pointer.preimage" >"$STATE/pointer.before.sha256"
    sha "$ROOT/navi2/Bin/AppNavi" >"$STATE/stock-appnavi.sha256"
    printf '%s\n' "$MAP_SHA" >"$STATE/map-zip.sha256"
    sha "$ROOT/navi/Bin/AppNavi" >"$STATE/appnavi-executable.sha256"
    printf 'prepared\n' >"$STATE/status"
    {
        printf 'version=1.0.6\n'
        printf 'status=prepared\n'
        printf 'installed_manifest_sha256=%s\n' "$(sha "$STATE/installed.tsv")"
        printf 'pointer_preimage_sha256=%s\n' "$(sha "$STATE/pointer.preimage")"
    } >"$STATE/transaction.env"
    : >"$CASE/calls"
}

run_ctl() {
    _case=$1
    shift
    if CTL_TEST_CALL_LOG="$_case/calls" \
        "$CTL" \
        --state "$STATE" \
        --tx "$TMPROOT/stub-tx.sh" \
        --target-run "$TMPROOT/target-wrapper.sh" \
        --expect-boot-id boot-123 \
        --expect-tx-sha "$(sha "$TMPROOT/stub-tx.sh")" \
        --stock-appnavi-sha "$(sha "$ROOT/navi2/Bin/AppNavi")" \
        --au-appnavi-sha "$(sha "$ROOT/navi/Bin/AppNavi")" \
        --target-root "$ROOT" \
        --boot-id-file "$ROOT/boot_id" \
        --proc-mounts "$ROOT/mounts" \
        --runs "$_case/runs" \
        "$@" >"$_case/controller.out" 2>"$_case/controller.err"; then
        CTL_RC=0
    else
        CTL_RC=$?
    fi
}

receipt_path() {
    sed -n 's/^RECEIPT=//p' "$CASE/controller.out" | sed -n '1p'
}

assert_result() {
    _receipt=$(receipt_path)
    [ -n "$_receipt" ] || fail "receipt path missing"
    grep -q "^result=$1\$" "$_receipt/receipt.env" ||
        fail "expected result $1"
}

assert_no_pending() {
    find "$CASE/runs" -maxdepth 1 -name '.pending.*' | grep . >/dev/null &&
        fail "pending receipt remains"
    return 0
}

make_stubs

# Default is dry-run and performs only the read-only verifier.
new_case "$TMPROOT/dry"
run_ctl "$CASE"
if [ "$CTL_RC" -ne 0 ]; then
    cat "$CASE/controller.err" >&2 || :
    fail "dry-run exited $CTL_RC"
fi
[ "$(cat "$CASE/calls")" = verify ] || fail "dry-run did not stop at verify"
assert_result DRY_RUN_OK
RECEIPT=$(receipt_path)
[ "$(grep -c '^result=DRY_RUN_OK$' "$RECEIPT/receipt.env")" = 1 ] ||
    fail "dry-run result was not recorded exactly once"
[ "$(grep -c '^controller_version=' "$RECEIPT/receipt.env")" = 1 ] ||
    fail "controller version was not recorded exactly once"
[ "$(mode_of "$RECEIPT")" = 700 ] || fail "receipt directory is not 0700"
[ "$(mode_of "$RECEIPT/receipt.env")" = 600 ] ||
    fail "receipt file is not 0600"
[ "$(cat "$RECEIPT/activate.rc")" = not-run ] ||
    fail "dry-run did not record activate not-run"
[ "$(cat "$ROOT/update/activeNaviPath")" = /navi2/Bin/AppNavi ] ||
    fail "dry-run changed pointer"
assert_no_pending
ok "default dry-run is verifier-only and writes an atomic 0700 receipt"

# Wrong boot ID is refused before any transaction command.
new_case "$TMPROOT/boot"
CTL_TEST_CALL_LOG="$CASE/calls"
if "$CTL" --state "$STATE" --tx "$TMPROOT/stub-tx.sh" \
    --target-run "$TMPROOT/target-wrapper.sh" \
    --expect-boot-id wrong-boot \
    --expect-tx-sha "$(sha "$TMPROOT/stub-tx.sh")" \
    --stock-appnavi-sha "$(sha "$ROOT/navi2/Bin/AppNavi")" \
    --au-appnavi-sha "$(sha "$ROOT/navi/Bin/AppNavi")" \
    --target-root "$ROOT" --boot-id-file "$ROOT/boot_id" \
    --proc-mounts "$ROOT/mounts" --runs "$CASE/runs" \
    >"$CASE/controller.out" 2>"$CASE/controller.err"; then
    CTL_RC=0
else
    CTL_RC=$?
fi
[ "$CTL_RC" -eq 2 ] || fail "wrong boot ID exit $CTL_RC"
[ ! -s "$CASE/calls" ] || fail "wrong boot ID invoked transaction script"
assert_result REFUSED
ok "wrong target boot ID is refused before transaction execution"

# Wrong transaction SHA is refused.
new_case "$TMPROOT/txsha"
if "$CTL" --state "$STATE" --tx "$TMPROOT/stub-tx.sh" \
    --target-run "$TMPROOT/target-wrapper.sh" \
    --expect-boot-id boot-123 \
    --expect-tx-sha 0000000000000000000000000000000000000000000000000000000000000000 \
    --stock-appnavi-sha "$(sha "$ROOT/navi2/Bin/AppNavi")" \
    --au-appnavi-sha "$(sha "$ROOT/navi/Bin/AppNavi")" \
    --target-root "$ROOT" --boot-id-file "$ROOT/boot_id" \
    --proc-mounts "$ROOT/mounts" --runs "$CASE/runs" \
    >"$CASE/controller.out" 2>"$CASE/controller.err"; then
    CTL_RC=0
else
    CTL_RC=$?
fi
[ "$CTL_RC" -eq 2 ] || fail "wrong tx SHA exit $CTL_RC"
[ ! -s "$CASE/calls" ] || fail "wrong tx SHA invoked transaction"
assert_result REFUSED
ok "transaction script SHA mismatch is refused"

# Stale prepared state and manifest drift are refused.
new_case "$TMPROOT/state"
printf 'activated\n' >"$STATE/status"
run_ctl "$CASE"
[ "$CTL_RC" -eq 2 ] || fail "stale state exit $CTL_RC"
assert_result REFUSED

new_case "$TMPROOT/manifest"
printf 'drifted\n' >"$STATE/installed.tsv"
run_ctl "$CASE"
[ "$CTL_RC" -eq 2 ] || fail "manifest drift exit $CTL_RC"
assert_result REFUSED
ok "non-prepared and drifted state are refused"

# Both the existing live state version and the fresh-bundle version are
# admitted; superseded 1.1.2 and arbitrary versions remain refused before
# verify or activation.
new_case "$TMPROOT/state-106"
run_ctl "$CASE"
[ "$CTL_RC" -eq 0 ] || fail "state 1.0.6 exit $CTL_RC"
[ "$(cat "$CASE/calls")" = verify ] || fail "state 1.0.6 did not reach verify"
RECEIPT=$(receipt_path)
grep -q '^preflight.state_version=1.0.6$' "$RECEIPT/receipt.env" ||
    fail "state 1.0.6 was not recorded"
assert_result DRY_RUN_OK

new_case "$TMPROOT/state-113"
sed 's/^version=1\.0\.6$/version=1.1.3/' "$STATE/transaction.env" \
    >"$STATE/transaction.env.new"
mv "$STATE/transaction.env.new" "$STATE/transaction.env"
run_ctl "$CASE"
[ "$CTL_RC" -eq 0 ] || fail "state 1.1.3 exit $CTL_RC"
[ "$(cat "$CASE/calls")" = verify ] || fail "state 1.1.3 did not reach verify"
RECEIPT=$(receipt_path)
grep -q '^preflight.state_version=1.1.3$' "$RECEIPT/receipt.env" ||
    fail "state 1.1.3 was not recorded"
assert_result DRY_RUN_OK

new_case "$TMPROOT/state-112"
sed 's/^version=1\.0\.6$/version=1.1.2/' "$STATE/transaction.env" \
    >"$STATE/transaction.env.new"
mv "$STATE/transaction.env.new" "$STATE/transaction.env"
run_ctl "$CASE"
[ "$CTL_RC" -eq 2 ] || fail "state 1.1.2 exit $CTL_RC"
[ ! -s "$CASE/calls" ] || fail "state 1.1.2 invoked transaction"
assert_result REFUSED

new_case "$TMPROOT/state-arbitrary"
sed 's/^version=1\.0\.6$/version=9.9.9/' "$STATE/transaction.env" \
    >"$STATE/transaction.env.new"
mv "$STATE/transaction.env.new" "$STATE/transaction.env"
run_ctl "$CASE"
[ "$CTL_RC" -eq 2 ] || fail "arbitrary state version exit $CTL_RC"
[ ! -s "$CASE/calls" ] || fail "arbitrary state version invoked transaction"
assert_result REFUSED
ok "state versions 1.0.6 and 1.1.3 pass; 1.1.2 and arbitrary versions refuse"

# Wrong slot mode is refused.
new_case "$TMPROOT/mount"
printf 'fake %s ext4 rw 0 0\n' "$ROOT/update" >"$ROOT/mounts"
printf 'fake %s ext4 rw 0 0\n' "$ROOT/navi" >>"$ROOT/mounts"
printf 'fake %s ext4 ro 0 0\n' "$ROOT/navi2" >>"$ROOT/mounts"
run_ctl "$CASE"
[ "$CTL_RC" -eq 2 ] || fail "navi rw exit $CTL_RC"
assert_result REFUSED
ok "non-read-only navigation slot is refused"

# A changed pointer is refused before activation.
new_case "$TMPROOT/pointer"
printf '%s' /navi/Bin/AppNavi >"$ROOT/update/activeNaviPath"
run_ctl "$CASE"
[ "$CTL_RC" -eq 2 ] || fail "AU preflight pointer exit $CTL_RC"
assert_result REFUSED
ok "changed prepared pointer is refused"

# Explicit apply succeeds once and records activate output and rc.
new_case "$TMPROOT/apply"
run_ctl "$CASE" --apply
[ "$CTL_RC" -eq 0 ] || fail "apply exit $CTL_RC"
[ "$(cat "$CASE/calls")" = activate ] || fail "apply call count/shape"
[ "$(cat "$ROOT/update/activeNaviPath")" = /navi/Bin/AppNavi ] ||
    fail "apply did not set AU pointer"
assert_result APPLIED
RECEIPT=$(receipt_path)
[ "$(cat "$RECEIPT/activate.rc")" = 0 ] || fail "activate rc not recorded"
grep -q 'stub ACTIVATED' "$RECEIPT/activate.stdout" ||
    fail "activate stdout not recorded"
assert_no_pending
ok "explicit apply activates once and records stdout/stderr/rc"

# Activation failure with a stock pointer does not roll back.
new_case "$TMPROOT/fail-stock"
CTL_TEST_ACTIVATE_SCENARIO=fail_stock
export CTL_TEST_ACTIVATE_SCENARIO
run_ctl "$CASE" --apply
unset CTL_TEST_ACTIVATE_SCENARIO 2>/dev/null || :
[ "$CTL_RC" -eq 3 ] || fail "stock failure exit $CTL_RC"
[ "$(cat "$CASE/calls")" = activate ] || fail "stock failure rolled back"
assert_result ACTIVATION_FAILED_POINTER_STOCK
ok "activation failure with stock pointer performs no rollback"

# Activation failure after pointer change performs exactly one rollback.
new_case "$TMPROOT/fail-au"
CTL_TEST_ACTIVATE_SCENARIO=fail_au
export CTL_TEST_ACTIVATE_SCENARIO
run_ctl "$CASE" --apply
unset CTL_TEST_ACTIVATE_SCENARIO 2>/dev/null || :
[ "$CTL_RC" -eq 4 ] || fail "AU failure exit $CTL_RC"
[ "$(cat "$CASE/calls")" = "activate
rollback" ] || fail "AU failure call sequence"
[ "$(cat "$ROOT/update/activeNaviPath")" = /navi2/Bin/AppNavi ] ||
    fail "AU failure was not rolled back"
assert_result ACTIVATION_FAILED_ROLLED_BACK
ok "activation failure with AU pointer rolls back exactly once"

# Successful activate return followed by failed postcheck also recovers.
new_case "$TMPROOT/postcheck"
CTL_TEST_ACTIVATE_SCENARIO=post_status_bad
export CTL_TEST_ACTIVATE_SCENARIO
run_ctl "$CASE" --apply
unset CTL_TEST_ACTIVATE_SCENARIO 2>/dev/null || :
[ "$CTL_RC" -eq 4 ] || fail "postcheck recovery exit $CTL_RC"
[ "$(cat "$CASE/calls")" = "activate
rollback" ] || fail "postcheck recovery call sequence"
[ "$(cat "$ROOT/update/activeNaviPath")" = /navi2/Bin/AppNavi ] ||
    fail "postcheck recovery did not restore stock"
assert_result ACTIVATION_FAILED_ROLLED_BACK
ok "post-activation check failure is recovered"

# A changed /update mode is caught and the original baseline is rechecked.
new_case "$TMPROOT/update-mode"
CTL_TEST_ACTIVATE_SCENARIO=update_mode_bad
CTL_TEST_ROLLBACK_RESTORE_MOUNTS=1
export CTL_TEST_ACTIVATE_SCENARIO CTL_TEST_ROLLBACK_RESTORE_MOUNTS
run_ctl "$CASE" --apply
unset CTL_TEST_ACTIVATE_SCENARIO CTL_TEST_ROLLBACK_RESTORE_MOUNTS 2>/dev/null || :
[ "$CTL_RC" -eq 4 ] || fail "update mode recovery exit $CTL_RC"
[ "$(cat "$CASE/calls")" = "activate
rollback" ] || fail "update mode recovery call sequence"
assert_result ACTIVATION_FAILED_ROLLED_BACK
ok "update mount-mode drift is detected against the pre-activation baseline"

# A foreign failed pointer cannot be auto-rolled back.
new_case "$TMPROOT/foreign"
CTL_TEST_ACTIVATE_SCENARIO=post_pointer_foreign
export CTL_TEST_ACTIVATE_SCENARIO
run_ctl "$CASE" --apply
unset CTL_TEST_ACTIVATE_SCENARIO 2>/dev/null || :
[ "$CTL_RC" -eq 5 ] || fail "foreign recovery exit $CTL_RC"
[ "$(cat "$CASE/calls")" = activate ] ||
    fail "foreign pointer automatically rolled back"
assert_result RECOVERY_REQUIRED
grep -q 'rollback' "$CASE/controller.err" ||
    fail "manual recovery command was not printed"
ok "foreign pointer stops with manual recovery required"

# Rollback failure after AU is reported and not retried.
new_case "$TMPROOT/recovery-fail"
CTL_TEST_ACTIVATE_SCENARIO=fail_au
CTL_TEST_ROLLBACK_FAIL=1
export CTL_TEST_ACTIVATE_SCENARIO CTL_TEST_ROLLBACK_FAIL
run_ctl "$CASE" --apply
unset CTL_TEST_ACTIVATE_SCENARIO CTL_TEST_ROLLBACK_FAIL 2>/dev/null || :
[ "$CTL_RC" -eq 5 ] || fail "rollback failure exit $CTL_RC"
[ "$(cat "$CASE/calls")" = "activate
rollback" ] || fail "rollback failure retried"
assert_result RECOVERY_FAILED
ok "failed recovery is reported without a second rollback"

# Explicit rollback restores the exact preimage and accepts idempotence.
new_case "$TMPROOT/rollback"
printf '%s' /navi/Bin/AppNavi >"$ROOT/update/activeNaviPath"
printf 'activated\n' >"$STATE/status"
run_ctl "$CASE" --rollback
[ "$CTL_RC" -eq 0 ] || fail "explicit rollback exit $CTL_RC"
[ "$(cat "$CASE/calls")" = rollback ] || fail "explicit rollback call count"
[ "$(cat "$ROOT/update/activeNaviPath")" = /navi2/Bin/AppNavi ] ||
    fail "explicit rollback did not restore stock"
assert_result ROLLED_BACK
ok "explicit rollback restores stock and records the receipt"

# Explicit rollback remains idempotent when the pointer is already stock.
new_case "$TMPROOT/rollback-idempotent"
run_ctl "$CASE" --rollback
[ "$CTL_RC" -eq 0 ] || fail "idempotent rollback exit $CTL_RC"
[ "$(cat "$ROOT/update/activeNaviPath")" = /navi2/Bin/AppNavi ] ||
    fail "idempotent rollback changed pointer"
assert_result ROLLED_BACK
ok "rollback is idempotent when the stock pointer is already present"

# Dry-run verifier failure is a refusal and leaves the pointer stock.
new_case "$TMPROOT/verify"
CTL_TEST_VERIFY_FAIL=1
export CTL_TEST_VERIFY_FAIL
run_ctl "$CASE"
unset CTL_TEST_VERIFY_FAIL 2>/dev/null || :
[ "$CTL_RC" -eq 2 ] || fail "verify failure exit $CTL_RC"
[ "$(cat "$CASE/calls")" = verify ] || fail "verify failure did not stop"
[ "$(cat "$ROOT/update/activeNaviPath")" = /navi2/Bin/AppNavi ] ||
    fail "verify failure changed pointer"
assert_result REFUSED
ok "dry-run verifier failure is refused without activation"

printf 'ALL CONTROLLER TESTS PASSED (%s)\n' "$PASS"
