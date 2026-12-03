#!/bin/sh
#
# Radxa-side activation controller for the Gen5W Australian AppNavi slot.
# Every target inspection or mutation is sent through TARGET_RUN as one POSIX
# shell snippet. This controller never reads Radxa-local /proc or target paths.
#

set -eu

LC_ALL=C
export LC_ALL
umask 077

CTL_VERSION=1.1.3
TX_SHA=21e9b4b2d17a254e86282f437ec19a3753e3c2bb2817027c83ddf40bf3ec62ed
STOCK_APPSHA=62d6e0b3119b99b3fe322ec3bbe03366e9f71ed40dc18b0323d2a9da0e7fa1a3
AU_APPSHA=c3f604730b398f6b338684094d88e9842dda11d66662b253d00fe4fe046ff3c4
MAP_ZIPSHA=f5414e71d4e81a4b6cd85d1d41eda5edcc0833e0743e7b1a29178bc93d576c1c
STOCK_POINTER=/navi2/Bin/AppNavi
AU_POINTER=/navi/Bin/AppNavi

STATE=
TX=
TARGET_RUN=
EXPECT_BOOT=
EXPECT_TX_SHA=$TX_SHA
STOCK_SHA=$STOCK_APPSHA
AU_SHA=$AU_APPSHA
RUN_DIR=/var/lib/ioniq-au-slot/runs
TARGET_ROOT=/
BOOT_ID_FILE=/proc/sys/kernel/random/boot_id
PROC_MOUNTS=/proc/mounts
ACTION=activate
MODE=dry-run
SELECTED=

NL='
'

usage() {
    cat <<'EOF'
Usage:
  au-slot-ctl.sh --state DIR --tx FILE --target-run FILE --expect-boot-id ID
                 [--apply | --rollback] [options]

Default action is a read-only dry-run of activation. --apply performs exactly
one activate call. --rollback performs exactly one rollback call.

Required:
  --state DIR             Target transaction state directory
  --tx FILE               Target au-slot-tx.sh path
  --target-run FILE       Executable wrapper accepting one POSIX shell snippet
                          argument and running it as root on the head unit
  --expect-boot-id ID     Target boot ID to pin

Pins (defaults are the qualified live v1.0.6 values):
  --expect-tx-sha SHA
  --stock-appnavi-sha SHA
  --au-appnavi-sha SHA

Optional:
  --runs DIR              Local Radxa receipt directory
                          (default /var/lib/ioniq-au-slot/runs)
  --target-root DIR       Target root (default /)
  --boot-id-file FILE     Target boot ID file
                          (default /proc/sys/kernel/random/boot_id)
  --proc-mounts FILE      Target mount table (default /proc/mounts)
  --help                  Show this help
EOF
}

die() {
    printf 'ERROR: %s\n' "$*" >&2
    exit 64
}

need_value() {
    [ -n "$2" ] || die "$1 needs a value"
}

require_abs() {
    case "$2" in
        /*) ;;
        *) die "$1 must be an absolute path" ;;
    esac
}

need_safe() {
    case "$2" in
        *"'"*|*"$NL"*) die "$1 contains an unsupported quote or newline" ;;
    esac
}

is_sha() {
    [ "${#1}" -eq 64 ] || return 1
    case "$1" in
        *[!0-9a-f]*) return 1 ;;
    esac
    return 0
}

shq() {
    need_safe "embedded value" "$1"
    printf "'%s'" "$1"
}

printf 'au-slot-ctl %s\n' "$CTL_VERSION"

while [ $# -gt 0 ]; do
    case "$1" in
        --state)
            need_value "$1" "${2:-}"
            STATE=$2
            shift 2
            ;;
        --tx)
            need_value "$1" "${2:-}"
            TX=$2
            shift 2
            ;;
        --target-run)
            need_value "$1" "${2:-}"
            TARGET_RUN=$2
            shift 2
            ;;
        --expect-boot-id)
            need_value "$1" "${2:-}"
            EXPECT_BOOT=$2
            shift 2
            ;;
        --expect-tx-sha)
            need_value "$1" "${2:-}"
            EXPECT_TX_SHA=$2
            shift 2
            ;;
        --stock-appnavi-sha)
            need_value "$1" "${2:-}"
            STOCK_SHA=$2
            shift 2
            ;;
        --au-appnavi-sha)
            need_value "$1" "${2:-}"
            AU_SHA=$2
            shift 2
            ;;
        --runs)
            need_value "$1" "${2:-}"
            RUN_DIR=$2
            shift 2
            ;;
        --target-root)
            need_value "$1" "${2:-}"
            TARGET_ROOT=$2
            shift 2
            ;;
        --boot-id-file)
            need_value "$1" "${2:-}"
            BOOT_ID_FILE=$2
            shift 2
            ;;
        --proc-mounts)
            need_value "$1" "${2:-}"
            PROC_MOUNTS=$2
            shift 2
            ;;
        --apply)
            [ -z "$SELECTED" ] || die "--apply and --rollback are mutually exclusive"
            SELECTED=apply
            MODE=apply
            ACTION=activate
            shift
            ;;
        --rollback)
            [ -z "$SELECTED" ] || die "--apply and --rollback are mutually exclusive"
            SELECTED=rollback
            MODE=rollback
            ACTION=rollback
            shift
            ;;
        --help|-h)
            usage
            exit 0
            ;;
        *)
            die "unknown option: $1"
            ;;
    esac
done

[ -n "$STATE" ] || die "--state is required"
[ -n "$TX" ] || die "--tx is required"
[ -n "$TARGET_RUN" ] || die "--target-run is required"
[ -n "$EXPECT_BOOT" ] || die "--expect-boot-id is required"
[ -x "$TARGET_RUN" ] || die "target wrapper is not executable: $TARGET_RUN"

require_abs "--state" "$STATE"
require_abs "--tx" "$TX"
require_abs "--runs" "$RUN_DIR"
require_abs "--target-root" "$TARGET_ROOT"
require_abs "--boot-id-file" "$BOOT_ID_FILE"
require_abs "--proc-mounts" "$PROC_MOUNTS"

is_sha "$EXPECT_TX_SHA" || die "--expect-tx-sha is not 64 lowercase hex characters"
is_sha "$STOCK_SHA" || die "--stock-appnavi-sha is not 64 lowercase hex characters"
is_sha "$AU_SHA" || die "--au-appnavi-sha is not 64 lowercase hex characters"

need_safe "--state" "$STATE"
need_safe "--tx" "$TX"
need_safe "--expect-boot-id" "$EXPECT_BOOT"
need_safe "--target-root" "$TARGET_ROOT"
need_safe "--boot-id-file" "$BOOT_ID_FILE"
need_safe "--proc-mounts" "$PROC_MOUNTS"

mkdir -p "$RUN_DIR" || die "cannot create receipt directory: $RUN_DIR"
chmod 700 "$RUN_DIR" || die "cannot set receipt directory mode: $RUN_DIR"

RUN_ID=$(date -u +%Y%m%dT%H%M%SZ).$$
TMP_RUN="$RUN_DIR/.pending.$$"
FINAL_RUN="$RUN_DIR/$RUN_ID"
RECEIPT="$TMP_RUN/receipt.env"
RUN_FINALIZED=0

[ ! -e "$TMP_RUN" ] || die "pending receipt already exists: $TMP_RUN"
[ ! -e "$FINAL_RUN" ] || die "receipt already exists: $FINAL_RUN"
mkdir "$TMP_RUN" || die "cannot create pending receipt"
chmod 700 "$TMP_RUN" || die "cannot set pending receipt mode"
: >"$RECEIPT" || die "cannot create receipt"

: >"$TMP_RUN/activate.stdout"
: >"$TMP_RUN/activate.stderr"
printf 'not-run\n' >"$TMP_RUN/activate.rc"
: >"$TMP_RUN/rollback.stdout"
: >"$TMP_RUN/rollback.stderr"
printf 'not-run\n' >"$TMP_RUN/rollback.rc"
: >"$TMP_RUN/verify.stdout"
: >"$TMP_RUN/verify.stderr"
printf 'not-run\n' >"$TMP_RUN/verify.rc"

receipt() {
    printf '%s\n' "$*" >>"$RECEIPT"
}

finalize_run() {
    _final_rc=$1
    [ -n "$TMP_RUN" ] || return 0
    [ "$RUN_FINALIZED" = 0 ] || return 0
    printf 'controller_exit=%s\n' "$_final_rc" >>"$RECEIPT"
    sync
    chmod 700 "$TMP_RUN" || return 1
    mv "$TMP_RUN" "$FINAL_RUN" || return 1
    RUN_FINALIZED=1
    printf 'RECEIPT=%s\n' "$FINAL_RUN"
}

on_exit() {
    _exit_rc=$?
    if [ "$RUN_FINALIZED" = 0 ] && [ -n "$TMP_RUN" ] && [ -d "$TMP_RUN" ]; then
        printf 'result=ABORTED\n' >>"$RECEIPT" 2>/dev/null || :
        finalize_run "$_exit_rc" >/dev/null 2>&1 || :
    fi
    exit "$_exit_rc"
}

trap on_exit EXIT HUP INT TERM

finish() {
    _finish_rc=$1
    finalize_run "$_finish_rc" || _finish_rc=70
    exit "$_finish_rc"
}

refuse() {
    printf 'ERROR: %s\n' "$*" >&2
    receipt "result=REFUSED"
    receipt "reason=$*"
    finish 2
}

run_target_file() {
    _rt_script=$1
    _rt_out=$2
    _rt_err=$3
    _rt_snippet=$(cat "$_rt_script") || return 1
    "$TARGET_RUN" "$_rt_snippet" >"$_rt_out" 2>"$_rt_err"
}

get_field() {
    sed -n "s/^$1=//p" "$2" | sed -n '1p'
}

append_prefixed() {
    sed "s/^/$1./" "$2" >>"$RECEIPT"
}

receipt "controller_version=$CTL_VERSION"
receipt "created_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
receipt "mode=$MODE"
receipt "action=$ACTION"
receipt "state=$STATE"
receipt "tx=$TX"
receipt "target_run=$TARGET_RUN"
receipt "target_root=$TARGET_ROOT"
receipt "boot_id_file=$BOOT_ID_FILE"
receipt "proc_mounts=$PROC_MOUNTS"
receipt "expect_boot_id=$EXPECT_BOOT"
receipt "expect_tx_sha=$EXPECT_TX_SHA"
receipt "stock_appnavi_sha=$STOCK_SHA"
receipt "au_appnavi_sha=$AU_SHA"
receipt "rollback_tx=$TX"
receipt "rollback_state=$STATE"
receipt "rollback_action=rollback"

build_preflight() {
    _bp_file=$1
    {
        printf 'ROOT=%s\n' "$(shq "$TARGET_ROOT")"
        printf 'TX=%s\n' "$(shq "$TX")"
        printf 'STATE=%s\n' "$(shq "$STATE")"
        printf 'BOOT_FILE=%s\n' "$(shq "$BOOT_ID_FILE")"
        printf 'MOUNTS=%s\n' "$(shq "$PROC_MOUNTS")"
        printf 'EXPECT_BOOT=%s\n' "$(shq "$EXPECT_BOOT")"
        printf 'EXPECT_TX=%s\n' "$(shq "$EXPECT_TX_SHA")"
        printf 'STOCK_SHA=%s\n' "$(shq "$STOCK_SHA")"
        printf 'AU_SHA=%s\n' "$(shq "$AU_SHA")"
        printf 'MAP_SHA=%s\n' "$(shq "$MAP_ZIPSHA")"
        printf 'STOCK_POINTER=%s\n' "$(shq "$STOCK_POINTER")"
        cat <<'TARGET'
set -u

fail() {
    printf 'PREFLIGHT: %s\n' "$*" >&2
    exit 1
}

if command -v sha256sum >/dev/null 2>&1; then
    hash1() {
        _hv=$(sha256sum "$1") || return 1
        printf '%s\n' "${_hv%% *}"
    }
elif command -v shasum >/dev/null 2>&1; then
    hash1() {
        _hv=$(shasum -a 256 "$1") || return 1
        printf '%s\n' "${_hv%% *}"
    }
else
    fail "no SHA256 tool"
fi

case "$ROOT" in
    /) ROOT= ;;
    */) ROOT=${ROOT%/} ;;
esac

POINTER_FILE="$ROOT/update/activeNaviPath"
NAVI="$ROOT/navi"
NAVI2="$ROOT/navi2"
ENV="$STATE/transaction.env"

[ -r "$BOOT_FILE" ] || fail "boot ID file is not readable"
BOOT_ID=$(cat "$BOOT_FILE") || fail "cannot read boot ID"
[ "$BOOT_ID" = "$EXPECT_BOOT" ] || fail "boot ID mismatch: $BOOT_ID"

TX_ACTUAL=$(hash1 "$TX") || fail "cannot hash transaction script"
[ "$TX_ACTUAL" = "$EXPECT_TX" ] || fail "transaction script SHA mismatch: $TX_ACTUAL"

[ -r "$STATE/status" ] || fail "state status is missing"
STATE_STATUS=$(cat "$STATE/status") || fail "cannot read state status"
[ "$STATE_STATUS" = prepared ] || fail "state status is not prepared: $STATE_STATUS"
[ -r "$ENV" ] || fail "transaction.env is missing"

ENV_VERSION=$(sed -n 's/^version=//p' "$ENV") || fail "cannot read state version"
case "$ENV_VERSION" in
    1.0.6|1.1.3) ;;
    *) fail "unsupported prepared state version: $ENV_VERSION" ;;
esac
ENV_STATUS=$(sed -n 's/^status=//p' "$ENV") || fail "cannot read transaction status"
[ "$ENV_STATUS" = prepared ] || fail "transaction.env status is not prepared"

MANIFEST_EXPECTED=$(sed -n 's/^installed_manifest_sha256=//p' "$ENV") ||
    fail "cannot read manifest hash"
POINTER_EXPECTED=$(sed -n 's/^pointer_preimage_sha256=//p' "$ENV") ||
    fail "cannot read pointer preimage hash"
[ -n "$MANIFEST_EXPECTED" ] || fail "manifest hash is missing"
[ -n "$POINTER_EXPECTED" ] || fail "pointer preimage hash is missing"

[ -r "$STATE/installed.tsv" ] || fail "installed.tsv is missing"
MANIFEST_ACTUAL=$(hash1 "$STATE/installed.tsv") || fail "cannot hash installed.tsv"
[ "$MANIFEST_ACTUAL" = "$MANIFEST_EXPECTED" ] || fail "installed.tsv hash mismatch"

[ -r "$STATE/pointer.preimage" ] || fail "pointer preimage is missing"
[ -r "$STATE/pointer.preimage.sha256" ] || fail "pointer preimage hash is missing"
[ -r "$STATE/pointer.preimage.meta" ] || fail "pointer preimage metadata is missing"
[ -r "$STATE/pointer.before.sha256" ] || fail "pointer.before.sha256 is missing"
POINTER_ACTUAL=$(hash1 "$STATE/pointer.preimage") || fail "cannot hash pointer preimage"
[ "$POINTER_ACTUAL" = "$POINTER_EXPECTED" ] || fail "pointer preimage hash mismatch"
[ "$(cat "$STATE/pointer.preimage.sha256")" = "$POINTER_ACTUAL" ] ||
    fail "pointer preimage hash record mismatch"
[ "$(cat "$STATE/pointer.before.sha256")" = "$POINTER_ACTUAL" ] ||
    fail "pointer.before hash mismatch"
[ "$(cat "$STATE/pointer.preimage")" = "$STOCK_POINTER" ] ||
    fail "captured pointer preimage is not stock"

[ -r "$STATE/stock-appnavi.sha256" ] || fail "stock AppNavi pin is missing"
[ -r "$STATE/map-zip.sha256" ] || fail "map ZIP pin is missing"
[ -r "$STATE/appnavi-executable.sha256" ] || fail "AU AppNavi pin is missing"
[ "$(cat "$STATE/stock-appnavi.sha256")" = "$STOCK_SHA" ] ||
    fail "recorded stock AppNavi pin mismatch"
[ "$(cat "$STATE/map-zip.sha256")" = "$MAP_SHA" ] ||
    fail "recorded map ZIP pin mismatch"
[ "$(cat "$STATE/appnavi-executable.sha256")" = "$AU_SHA" ] ||
    fail "recorded AU AppNavi pin mismatch"

[ -r "$POINTER_FILE" ] || fail "active pointer is missing"
POINTER_NOW=$(cat "$POINTER_FILE") || fail "cannot read active pointer"
[ "$POINTER_NOW" = "$STOCK_POINTER" ] || fail "active pointer is not stock"
POINTER_NOW_SHA=$(hash1 "$POINTER_FILE") || fail "cannot hash active pointer"
[ "$POINTER_NOW_SHA" = "$POINTER_ACTUAL" ] || fail "active pointer changed after prepare"

[ -f "$NAVI/Bin/AppNavi" ] || fail "navi AppNavi is missing"
[ -f "$NAVI2/Bin/AppNavi" ] || fail "navi2 AppNavi is missing"
NAVI_SHA=$(hash1 "$NAVI/Bin/AppNavi") || fail "cannot hash navi AppNavi"
NAVI2_SHA=$(hash1 "$NAVI2/Bin/AppNavi") || fail "cannot hash navi2 AppNavi"
[ "$NAVI_SHA" = "$AU_SHA" ] || fail "navi AppNavi hash mismatch"
[ "$NAVI2_SHA" = "$STOCK_SHA" ] || fail "navi2 AppNavi hash mismatch"

mount_mode() {
    _opts=
    while IFS=' ' read -r _device _path _type _options _rest; do
        [ "$_path" = "$1" ] || continue
        _opts=$_options
        break
    done <"$MOUNTS"
    [ -n "$_opts" ] || return 1
    case ",$_opts," in
        *,rw,*) printf 'rw\n'; return 0 ;;
        *,ro,*) printf 'ro\n'; return 0 ;;
    esac
    return 1
}

NAVI_MODE=$(mount_mode "$NAVI") || fail "navi is not mounted"
NAVI2_MODE=$(mount_mode "$NAVI2") || fail "navi2 is not mounted"
UPDATE_MODE=$(mount_mode "$ROOT/update") || fail "update is not mounted"
[ "$NAVI_MODE" = ro ] || fail "navi is not read-only"
[ "$NAVI2_MODE" = ro ] || fail "navi2 is not read-only"

printf 'boot_id=%s\n' "$BOOT_ID"
printf 'tx_sha=%s\n' "$TX_ACTUAL"
printf 'state_status=%s\n' "$STATE_STATUS"
printf 'state_version=%s\n' "$ENV_VERSION"
printf 'transaction_env_sha256=%s\n' "$(hash1 "$ENV")"
printf 'installed_sha256=%s\n' "$MANIFEST_ACTUAL"
printf 'pointer_preimage_sha256=%s\n' "$POINTER_ACTUAL"
printf 'pointer_sha256=%s\n' "$POINTER_NOW_SHA"
printf 'navi_appnavi_sha256=%s\n' "$NAVI_SHA"
printf 'navi2_appnavi_sha256=%s\n' "$NAVI2_SHA"
printf 'navi_mode=%s\n' "$NAVI_MODE"
printf 'navi2_mode=%s\n' "$NAVI2_MODE"
printf 'update_mode=%s\n' "$UPDATE_MODE"
TARGET
    } >"$_bp_file"
}

build_recovery_preflight() {
    _br_file=$1
    {
        printf 'ROOT=%s\n' "$(shq "$TARGET_ROOT")"
        printf 'TX=%s\n' "$(shq "$TX")"
        printf 'STATE=%s\n' "$(shq "$STATE")"
        printf 'BOOT_FILE=%s\n' "$(shq "$BOOT_ID_FILE")"
        printf 'MOUNTS=%s\n' "$(shq "$PROC_MOUNTS")"
        printf 'EXPECT_BOOT=%s\n' "$(shq "$EXPECT_BOOT")"
        printf 'EXPECT_TX=%s\n' "$(shq "$EXPECT_TX_SHA")"
        printf 'STOCK_SHA=%s\n' "$(shq "$STOCK_SHA")"
        cat <<'TARGET'
set -u

fail() {
    printf 'RECOVERY PREFLIGHT: %s\n' "$*" >&2
    exit 1
}

if command -v sha256sum >/dev/null 2>&1; then
    hash1() {
        _hv=$(sha256sum "$1") || return 1
        printf '%s\n' "${_hv%% *}"
    }
else
    hash1() {
        _hv=$(shasum -a 256 "$1") || return 1
        printf '%s\n' "${_hv%% *}"
    }
fi

case "$ROOT" in
    /) ROOT= ;;
    */) ROOT=${ROOT%/} ;;
esac

POINTER_FILE="$ROOT/update/activeNaviPath"
NAVI="$ROOT/navi"
NAVI2="$ROOT/navi2"

[ -r "$BOOT_FILE" ] || fail "boot ID file is not readable"
BOOT_ID=$(cat "$BOOT_FILE") || fail "cannot read boot ID"
[ "$BOOT_ID" = "$EXPECT_BOOT" ] || fail "boot ID mismatch: $BOOT_ID"
TX_ACTUAL=$(hash1 "$TX") || fail "cannot hash transaction script"
[ "$TX_ACTUAL" = "$EXPECT_TX" ] || fail "transaction script SHA mismatch: $TX_ACTUAL"

[ -r "$STATE/pointer.preimage" ] || fail "pointer preimage is missing"
[ -r "$STATE/pointer.preimage.sha256" ] || fail "pointer preimage hash is missing"
[ -r "$STATE/pointer.preimage.meta" ] || fail "pointer preimage metadata is missing"
PREIMAGE_SHA=$(hash1 "$STATE/pointer.preimage") || fail "cannot hash pointer preimage"
[ "$(cat "$STATE/pointer.preimage.sha256")" = "$PREIMAGE_SHA" ] ||
    fail "pointer preimage hash record mismatch"
[ "$(cat "$STATE/pointer.preimage")" = /navi2/Bin/AppNavi ] ||
    fail "pointer preimage is not stock"

[ -r "$POINTER_FILE" ] || fail "active pointer is missing"
CURRENT_POINTER=$(cat "$POINTER_FILE") || fail "cannot read active pointer"
case "$CURRENT_POINTER" in
    /navi2/Bin/AppNavi|/navi/Bin/AppNavi) ;;
    *) fail "active pointer is foreign: $CURRENT_POINTER" ;;
esac

[ -f "$NAVI2/Bin/AppNavi" ] || fail "navi2 AppNavi is missing"
NAVI2_SHA=$(hash1 "$NAVI2/Bin/AppNavi") || fail "cannot hash navi2 AppNavi"
[ "$NAVI2_SHA" = "$STOCK_SHA" ] || fail "navi2 AppNavi hash mismatch"

if [ -f "$NAVI/Bin/AppNavi" ]; then
    NAVI_SHA=$(hash1 "$NAVI/Bin/AppNavi") || NAVI_SHA=-
else
    NAVI_SHA=-
fi

mount_mode() {
    _opts=
    while IFS=' ' read -r _device _path _type _options _rest; do
        [ "$_path" = "$1" ] || continue
        _opts=$_options
        break
    done <"$MOUNTS"
    [ -n "$_opts" ] || return 1
    case ",$_opts," in
        *,rw,*) printf 'rw\n'; return 0 ;;
        *,ro,*) printf 'ro\n'; return 0 ;;
    esac
    return 1
}

NAVI_MODE=$(mount_mode "$NAVI") || NAVI_MODE=-
NAVI2_MODE=$(mount_mode "$NAVI2") || NAVI2_MODE=-
UPDATE_MODE=$(mount_mode "$ROOT/update") || UPDATE_MODE=-

ENV_SHA=-
[ ! -r "$STATE/transaction.env" ] || ENV_SHA=$(hash1 "$STATE/transaction.env")
INSTALLED_SHA=-
[ ! -r "$STATE/installed.tsv" ] || INSTALLED_SHA=$(hash1 "$STATE/installed.tsv")

printf 'boot_id=%s\n' "$BOOT_ID"
printf 'tx_sha=%s\n' "$TX_ACTUAL"
printf 'transaction_env_sha256=%s\n' "$ENV_SHA"
printf 'installed_sha256=%s\n' "$INSTALLED_SHA"
printf 'pointer_preimage_sha256=%s\n' "$PREIMAGE_SHA"
printf 'current_pointer=%s\n' "$CURRENT_POINTER"
printf 'navi_appnavi_sha256=%s\n' "$NAVI_SHA"
printf 'navi2_appnavi_sha256=%s\n' "$NAVI2_SHA"
printf 'navi_mode=%s\n' "$NAVI_MODE"
printf 'navi2_mode=%s\n' "$NAVI2_MODE"
printf 'update_mode=%s\n' "$UPDATE_MODE"
TARGET
    } >"$_br_file"
}

build_verify() {
    _bv_file=$1
    {
        printf 'ROOT=%s\n' "$(shq "$TARGET_ROOT")"
        printf 'TX=%s\n' "$(shq "$TX")"
        printf 'STATE=%s\n' "$(shq "$STATE")"
        printf 'MOUNTS=%s\n' "$(shq "$PROC_MOUNTS")"
        cat <<'TARGET'
set -u
case "$ROOT" in
    /) ROOT= ;;
    */) ROOT=${ROOT%/} ;;
esac
AU_TX_PROC_MOUNTS=$MOUNTS
export AU_TX_PROC_MOUNTS
exec "$TX" --root "$ROOT" --state "$STATE" verify
TARGET
    } >"$_bv_file"
}

build_action() {
    _ba_file=$1
    _ba_action=$2
    {
        printf 'ROOT=%s\n' "$(shq "$TARGET_ROOT")"
        printf 'TX=%s\n' "$(shq "$TX")"
        printf 'STATE=%s\n' "$(shq "$STATE")"
        printf 'MOUNTS=%s\n' "$(shq "$PROC_MOUNTS")"
        printf 'ACTION=%s\n' "$(shq "$_ba_action")"
        cat <<'TARGET'
set -u
case "$ROOT" in
    /) ROOT= ;;
    */) ROOT=${ROOT%/} ;;
esac
AU_TX_PROC_MOUNTS=$MOUNTS
export AU_TX_PROC_MOUNTS
exec "$TX" --root "$ROOT" --state "$STATE" "$ACTION"
TARGET
    } >"$_ba_file"
}

build_postcheck() {
    _bpc_file=$1
    _bpc_action=$2
    _bpc_expected_pointer=$3
    _bpc_expected_status=$4
    _bpc_pre_env=$5
    _bpc_pre_installed=$6
    _bpc_pre_preimage=$7
    _bpc_pre_update=$8
    {
        printf 'ROOT=%s\n' "$(shq "$TARGET_ROOT")"
        printf 'STATE=%s\n' "$(shq "$STATE")"
        printf 'BOOT_FILE=%s\n' "$(shq "$BOOT_ID_FILE")"
        printf 'MOUNTS=%s\n' "$(shq "$PROC_MOUNTS")"
        printf 'EXPECT_BOOT=%s\n' "$(shq "$EXPECT_BOOT")"
        printf 'EXPECT_TX=%s\n' "$(shq "$EXPECT_TX_SHA")"
        printf 'TX=%s\n' "$(shq "$TX")"
        printf 'STOCK_SHA=%s\n' "$(shq "$STOCK_SHA")"
        printf 'AU_SHA=%s\n' "$(shq "$AU_SHA")"
        printf 'EXPECTED_POINTER=%s\n' "$(shq "$_bpc_expected_pointer")"
        printf 'EXPECTED_STATUS=%s\n' "$(shq "$_bpc_expected_status")"
        printf 'PRE_ENV=%s\n' "$(shq "$_bpc_pre_env")"
        printf 'PRE_INSTALLED=%s\n' "$(shq "$_bpc_pre_installed")"
        printf 'PRE_PREIMAGE=%s\n' "$(shq "$_bpc_pre_preimage")"
        printf 'PRE_UPDATE=%s\n' "$(shq "$_bpc_pre_update")"
        cat <<'TARGET'
set -u

fail() {
    printf 'POSTCHECK: %s\n' "$*" >&2
    exit 1
}

if command -v sha256sum >/dev/null 2>&1; then
    hash1() {
        _hv=$(sha256sum "$1") || return 1
        printf '%s\n' "${_hv%% *}"
    }
else
    hash1() {
        _hv=$(shasum -a 256 "$1") || return 1
        printf '%s\n' "${_hv%% *}"
    }
fi

case "$ROOT" in
    /) ROOT= ;;
    */) ROOT=${ROOT%/} ;;
esac

POINTER_FILE="$ROOT/update/activeNaviPath"
NAVI="$ROOT/navi"
NAVI2="$ROOT/navi2"

[ -r "$BOOT_FILE" ] || fail "boot ID file is not readable"
BOOT_ID=$(cat "$BOOT_FILE") || fail "cannot read boot ID"
[ "$BOOT_ID" = "$EXPECT_BOOT" ] || fail "boot ID changed: $BOOT_ID"
TX_ACTUAL=$(hash1 "$TX") || fail "cannot hash transaction script"
[ "$TX_ACTUAL" = "$EXPECT_TX" ] || fail "transaction script SHA changed: $TX_ACTUAL"

[ -r "$POINTER_FILE" ] || fail "active pointer is missing"
POINTER_NOW=$(cat "$POINTER_FILE") || fail "cannot read active pointer"
[ "$POINTER_NOW" = "$EXPECTED_POINTER" ] ||
    fail "pointer mismatch: $POINTER_NOW"

if [ -n "$EXPECTED_STATUS" ]; then
    [ -r "$STATE/status" ] || fail "state status is missing"
    [ "$(cat "$STATE/status")" = "$EXPECTED_STATUS" ] ||
        fail "state status mismatch: $(cat "$STATE/status")"
fi

[ -f "$NAVI/Bin/AppNavi" ] || fail "navi AppNavi is missing"
[ -f "$NAVI2/Bin/AppNavi" ] || fail "navi2 AppNavi is missing"
NAVI_SHA=$(hash1 "$NAVI/Bin/AppNavi") || fail "cannot hash navi AppNavi"
NAVI2_SHA=$(hash1 "$NAVI2/Bin/AppNavi") || fail "cannot hash navi2 AppNavi"
[ "$NAVI_SHA" = "$AU_SHA" ] || fail "navi AppNavi hash mismatch"
[ "$NAVI2_SHA" = "$STOCK_SHA" ] || fail "navi2 AppNavi hash mismatch"

[ -r "$STATE/transaction.env" ] || fail "transaction.env is missing"
[ -r "$STATE/installed.tsv" ] || fail "installed.tsv is missing"
[ -r "$STATE/pointer.preimage" ] || fail "pointer preimage is missing"
ENV_SHA=$(hash1 "$STATE/transaction.env") || fail "cannot hash transaction.env"
INSTALLED_SHA=$(hash1 "$STATE/installed.tsv") || fail "cannot hash installed.tsv"
PREIMAGE_SHA=$(hash1 "$STATE/pointer.preimage") || fail "cannot hash pointer preimage"
[ "$ENV_SHA" = "$PRE_ENV" ] || fail "transaction.env changed"
[ "$INSTALLED_SHA" = "$PRE_INSTALLED" ] || fail "installed.tsv changed"
[ "$PREIMAGE_SHA" = "$PRE_PREIMAGE" ] || fail "pointer preimage changed"

mount_mode() {
    _opts=
    while IFS=' ' read -r _device _path _type _options _rest; do
        [ "$_path" = "$1" ] || continue
        _opts=$_options
        break
    done <"$MOUNTS"
    [ -n "$_opts" ] || return 1
    case ",$_opts," in
        *,rw,*) printf 'rw\n'; return 0 ;;
        *,ro,*) printf 'ro\n'; return 0 ;;
    esac
    return 1
}

NAVI_MODE=$(mount_mode "$NAVI") || fail "navi is not mounted"
NAVI2_MODE=$(mount_mode "$NAVI2") || fail "navi2 is not mounted"
UPDATE_MODE=$(mount_mode "$ROOT/update") || fail "update is not mounted"
[ "$NAVI_MODE" = ro ] || fail "navi is not read-only"
[ "$NAVI2_MODE" = ro ] || fail "navi2 is not read-only"
[ "$UPDATE_MODE" = "$PRE_UPDATE" ] || fail "update mount mode changed"

printf 'boot_id=%s\n' "$BOOT_ID"
printf 'tx_sha=%s\n' "$TX_ACTUAL"
printf 'pointer=%s\n' "$POINTER_NOW"
printf 'navi_appnavi_sha256=%s\n' "$NAVI_SHA"
printf 'navi2_appnavi_sha256=%s\n' "$NAVI2_SHA"
printf 'navi_mode=%s\n' "$NAVI_MODE"
printf 'navi2_mode=%s\n' "$NAVI2_MODE"
printf 'update_mode=%s\n' "$UPDATE_MODE"
printf 'transaction_env_sha256=%s\n' "$ENV_SHA"
printf 'installed_sha256=%s\n' "$INSTALLED_SHA"
printf 'pointer_preimage_sha256=%s\n' "$PREIMAGE_SHA"
TARGET
    } >"$_bpc_file"
}

print_manual_recovery() {
    printf 'RECOVERY COMMAND: %s --state %s rollback\n' "$TX" "$STATE" >&2
}

build_recovery_preflight "$TMP_RUN/recovery-preflight.sh"
build_verify "$TMP_RUN/verify.sh"
build_preflight "$TMP_RUN/preflight.sh"
build_action "$TMP_RUN/activate.sh" activate
build_action "$TMP_RUN/rollback.sh" rollback

if [ "$MODE" = rollback ]; then
    if run_target_file "$TMP_RUN/recovery-preflight.sh" \
        "$TMP_RUN/recovery-preflight.stdout" \
        "$TMP_RUN/recovery-preflight.stderr"; then
        receipt "recovery_preflight=ok"
        append_prefixed recovery_preflight "$TMP_RUN/recovery-preflight.stdout"
    else
        cat "$TMP_RUN/recovery-preflight.stderr" >&2 || :
        refuse "rollback preflight failed"
    fi

    pre_env=$(get_field transaction_env_sha256 "$TMP_RUN/recovery-preflight.stdout")
    pre_installed=$(get_field installed_sha256 "$TMP_RUN/recovery-preflight.stdout")
    pre_preimage=$(get_field pointer_preimage_sha256 "$TMP_RUN/recovery-preflight.stdout")
    pre_update=$(get_field update_mode "$TMP_RUN/recovery-preflight.stdout")
    current_pointer=$(get_field current_pointer "$TMP_RUN/recovery-preflight.stdout")
    [ -n "$pre_env" ] || refuse "rollback preflight omitted transaction env hash"
    [ -n "$pre_installed" ] || refuse "rollback preflight omitted installed hash"
    [ -n "$pre_preimage" ] || refuse "rollback preflight omitted preimage hash"
    case "$pre_update" in
        ro|rw) ;;
        *) refuse "rollback preflight omitted update mount mode" ;;
    esac
    [ -n "$current_pointer" ] || refuse "rollback preflight omitted pointer"

    if run_target_file "$TMP_RUN/rollback.sh" "$TMP_RUN/rollback.stdout" \
        "$TMP_RUN/rollback.stderr"; then
        rollback_rc=0
    else
        rollback_rc=$?
    fi
    printf '%s\n' "$rollback_rc" >"$TMP_RUN/rollback.rc"
    receipt "rollback_rc=$rollback_rc"
    if [ "$rollback_rc" -ne 0 ]; then
        cat "$TMP_RUN/rollback.stderr" >&2 || :
        receipt "result=ROLLBACK_FAILED"
        print_manual_recovery
        finish 5
    fi

    build_postcheck "$TMP_RUN/rollback-postcheck.sh" rollback \
        "$STOCK_POINTER" "" "$pre_env" "$pre_installed" "$pre_preimage" "$pre_update"
    if run_target_file "$TMP_RUN/rollback-postcheck.sh" \
        "$TMP_RUN/rollback-postcheck.stdout" \
        "$TMP_RUN/rollback-postcheck.stderr"; then
        receipt "rollback_postcheck=ok"
        append_prefixed rollback_postcheck "$TMP_RUN/rollback-postcheck.stdout"
        receipt "result=ROLLED_BACK"
        finish 0
    else
        cat "$TMP_RUN/rollback-postcheck.stderr" >&2 || :
        receipt "result=ROLLBACK_POSTCHECK_FAILED"
        print_manual_recovery
        finish 5
    fi
fi

if run_target_file "$TMP_RUN/preflight.sh" "$TMP_RUN/preflight.stdout" \
    "$TMP_RUN/preflight.stderr"; then
    receipt "preflight=ok"
    append_prefixed preflight "$TMP_RUN/preflight.stdout"
else
    cat "$TMP_RUN/preflight.stderr" >&2 || :
    refuse "activation preflight failed"
fi

pre_env=$(get_field transaction_env_sha256 "$TMP_RUN/preflight.stdout")
pre_installed=$(get_field installed_sha256 "$TMP_RUN/preflight.stdout")
pre_preimage=$(get_field pointer_preimage_sha256 "$TMP_RUN/preflight.stdout")
pre_update=$(get_field update_mode "$TMP_RUN/preflight.stdout")
[ -n "$pre_env" ] || refuse "preflight omitted transaction env hash"
[ -n "$pre_installed" ] || refuse "preflight omitted installed hash"
[ -n "$pre_preimage" ] || refuse "preflight omitted preimage hash"
case "$pre_update" in
    ro|rw) ;;
    *) refuse "preflight omitted update mount mode" ;;
esac

if [ "$MODE" = dry-run ]; then
    if run_target_file "$TMP_RUN/verify.sh" "$TMP_RUN/verify.stdout" \
        "$TMP_RUN/verify.stderr"; then
        verify_rc=0
    else
        verify_rc=$?
    fi
    printf '%s\n' "$verify_rc" >"$TMP_RUN/verify.rc"
    receipt "verify_rc=$verify_rc"
    if [ "$verify_rc" -ne 0 ]; then
        cat "$TMP_RUN/verify.stderr" >&2 || :
        refuse "dry-run verifier failed"
    fi
    receipt "result=DRY_RUN_OK"
    finish 0
fi

if run_target_file "$TMP_RUN/activate.sh" "$TMP_RUN/activate.stdout" \
    "$TMP_RUN/activate.stderr"; then
    activate_rc=0
else
    activate_rc=$?
fi
printf '%s\n' "$activate_rc" >"$TMP_RUN/activate.rc"
receipt "activate_rc=$activate_rc"

post_ok=0
if [ "$activate_rc" -eq 0 ]; then
    build_postcheck "$TMP_RUN/activate-postcheck.sh" activate \
        "$AU_POINTER" activated "$pre_env" "$pre_installed" "$pre_preimage" "$pre_update"
    if run_target_file "$TMP_RUN/activate-postcheck.sh" \
        "$TMP_RUN/activate-postcheck.stdout" \
        "$TMP_RUN/activate-postcheck.stderr"; then
        post_ok=1
        receipt "activate_postcheck=ok"
        append_prefixed activate_postcheck "$TMP_RUN/activate-postcheck.stdout"
    else
        cat "$TMP_RUN/activate-postcheck.stderr" >&2 || :
    fi
fi

if [ "$activate_rc" -eq 0 ] && [ "$post_ok" = 1 ]; then
    receipt "result=APPLIED"
    finish 0
fi

if [ "$activate_rc" -ne 0 ]; then
    cat "$TMP_RUN/activate.stderr" >&2 || :
fi

if run_target_file "$TMP_RUN/recovery-preflight.sh" \
    "$TMP_RUN/recovery-preflight.stdout" \
    "$TMP_RUN/recovery-preflight.stderr"; then
    receipt "recovery_preflight=ok"
    append_prefixed recovery_preflight "$TMP_RUN/recovery-preflight.stdout"
else
    cat "$TMP_RUN/recovery-preflight.stderr" >&2 || :
    receipt "recovery_preflight=failed"
    receipt "result=RECOVERY_REQUIRED"
    print_manual_recovery
    finish 5
fi

recovery_pointer=$(get_field current_pointer "$TMP_RUN/recovery-preflight.stdout")
if [ "$recovery_pointer" != "$AU_POINTER" ]; then
    if [ "$recovery_pointer" = "$STOCK_POINTER" ]; then
        receipt "result=ACTIVATION_FAILED_POINTER_STOCK"
        finish 3
    fi
    receipt "result=RECOVERY_REQUIRED"
    print_manual_recovery
    finish 5
fi

if run_target_file "$TMP_RUN/rollback.sh" "$TMP_RUN/rollback.stdout" \
    "$TMP_RUN/rollback.stderr"; then
    rollback_rc=0
else
    rollback_rc=$?
fi
printf '%s\n' "$rollback_rc" >"$TMP_RUN/rollback.rc"
receipt "rollback_rc=$rollback_rc"
if [ "$rollback_rc" -ne 0 ]; then
    cat "$TMP_RUN/rollback.stderr" >&2 || :
    receipt "result=RECOVERY_FAILED"
    print_manual_recovery
    finish 5
fi

build_postcheck "$TMP_RUN/rollback-postcheck.sh" rollback \
    "$STOCK_POINTER" "" "$pre_env" "$pre_installed" "$pre_preimage" "$pre_update"
if run_target_file "$TMP_RUN/rollback-postcheck.sh" \
    "$TMP_RUN/rollback-postcheck.stdout" \
    "$TMP_RUN/rollback-postcheck.stderr"; then
    receipt "rollback_postcheck=ok"
    append_prefixed rollback_postcheck "$TMP_RUN/rollback-postcheck.stdout"
    receipt "result=ACTIVATION_FAILED_ROLLED_BACK"
    finish 4
fi

cat "$TMP_RUN/rollback-postcheck.stderr" >&2 || :
receipt "result=RECOVERY_PARTIAL"
print_manual_recovery
finish 5
