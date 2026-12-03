#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-only
# AU_APPNAVI_LIVE_HANDOVER_VERSION=1.1.2
# Performs a bounded, in-memory AppLauncher country-12 AU-to-AU handover.
set -u

VERSION=1.1.2
EXPECTED_BOOT_ID=
AU_SHA=${AU_SHA:-c3f604730b398f6b338684094d88e9842dda11d66662b253d00fe4fe046ff3c4}
STOCK_SHA=${STOCK_SHA:-62d6e0b3119b99b3fe322ec3bbe03366e9f71ed40dc18b0323d2a9da0e7fa1a3}
APPLAUNCHER_SHA=${APPLAUNCHER_SHA:-d00efd1363dcaef2c3c5b3c5aefc01d0eea99dce84d60647ab036ce65113e2e0}
PATCH_OFFSET=0x34567
ORIGINAL_BYTES=410fb65d42
PATCH_BYTES=bb0c000000

PROC_ROOT=${PROC_ROOT:-/proc}
BOOT_ID_FILE=${BOOT_ID_FILE:-$PROC_ROOT/sys/kernel/random/boot_id}
POINTER=${POINTER:-/update/activeNaviPath}
AU_BIN=${AU_BIN:-/navi/Bin/AppNavi}
STOCK_BIN=${STOCK_BIN:-/navi2/Bin/AppNavi}
AU_MOUNT=${AU_MOUNT:-/navi}
STOCK_MOUNT=${STOCK_MOUNT:-/navi2}
MOUNTS_FILE=${MOUNTS_FILE:-$PROC_ROOT/mounts}
SESSION_ENV=${SESSION_ENV:-/tmp/session_appmgr.env}
PIDOF=${PIDOF:-pidof}
READLINK=${READLINK:-readlink}
DBUS_SEND=${DBUS_SEND:-dbus-send}
SLEEP=${SLEEP:-sleep}
DD=${DD:-dd}
OD=${OD:-od}
TR=${TR:-tr}
AWK=${AWK:-awk}
GREP=${GREP:-grep}
SHA256SUM=${SHA256SUM:-sha256sum}
KILL=${KILL:-kill}

LAUNCHER_PID=
LAUNCHER_EXE=
LOAD_BASE=
MEM_OFFSET=
STOPPED=0
PATCH_DIRTY=0
HANDOVER_ACTIVE=0
CLEANING=0

say() { printf 'au-appnavi-live-handover %s: %s\n' "$VERSION" "$*"; }
die() { say "REFUSED: $*" >&2; exit 64; }

while [ "$#" -gt 0 ]; do
    case "$1" in
        --expect-boot-id) [ "$#" -ge 2 ] || die 'missing boot ID'; EXPECTED_BOOT_ID=$2; shift 2 ;;
        --version) printf '%s\n' "$VERSION"; exit 0 ;;
        *) die "unknown argument: $1" ;;
    esac
done
[ -n "$EXPECTED_BOOT_ID" ] || die '--expect-boot-id is required'

sha() { "$SHA256SUM" "$1" 2>/dev/null | cut -d' ' -f1; }
proc_path() { printf '%s/%s/%s\n' "$PROC_ROOT" "$1" "$2"; }
nav_pids() { "$PIDOF" AppNavi 2>/dev/null || true; }
named_pid() {
    name=$1
    pids=$("$PIDOF" "$name" 2>/dev/null || true)
    set -- $pids
    [ "$#" -eq 1 ] || return 1
    case "$1" in *[!0-9]*|'') return 1 ;; esac
    printf '%s\n' "$1"
}
single_path_pid() {
    wanted=$1
    name=$2
    pid=$(named_pid "$name") || return 1
    [ "$("$READLINK" "$(proc_path "$pid" exe)" 2>/dev/null || true)" = "$wanted" ] || return 1
    printf '%s\n' "$pid"
}
mount_is_ro() {
    wanted=$1
    found=0
    while IFS=' ' read -r _dev mnt _type opts _rest; do
        [ "$mnt" = "$wanted" ] || continue
        found=$((found + 1))
        case ",$opts," in *,ro,*) : ;; *) return 1 ;; esac
    done <"$MOUNTS_FILE"
    [ "$found" -eq 1 ]
}
dbus() {
    "$DBUS_SEND" --session --print-reply --dest=com.lge.avn.applauncher \
        /Request "com.lge.avn.applauncher.request.$1" ${2+"$2"} ${3+"$3"} ${4+"$4"}
}
launcher_owned() {
    "$DBUS_SEND" --session --print-reply --dest=org.freedesktop.DBus / \
        org.freedesktop.DBus.NameHasOwner string:com.lge.avn.applauncher 2>/dev/null |
        "$GREP" -q 'boolean true'
}
navi_ping() {
    "$DBUS_SEND" --session --print-reply --dest=org.freedesktop.DBus / \
        org.freedesktop.DBus.NameHasOwner string:com.lge.hkmc.avn.appnavi 2>/dev/null |
        "$GREP" -q 'boolean true' || return 1
    "$DBUS_SEND" --session --print-reply --dest=com.lge.hkmc.avn.appnavi \
        /com/lge/hkmc/avn/appnavi org.freedesktop.DBus.Peer.Ping >/dev/null 2>&1
}
stable_navi_ping() {
    tries=0
    consecutive=0
    while [ "$tries" -lt 30 ]; do
        if navi_ping; then
            consecutive=$((consecutive + 1))
            [ "$consecutive" -eq 3 ] && return 0
        else
            consecutive=0
        fi
        tries=$((tries + 1))
        "$SLEEP" 1
    done
    return 1
}
wait_absent() {
    tries=0
    while [ "$tries" -lt 20 ]; do
        [ -z "$(nav_pids)" ] && return 0
        "$SLEEP" 1
        tries=$((tries + 1))
    done
    return 1
}
wait_path() {
    wanted=$1
    tries=0
    while [ "$tries" -lt 30 ]; do
        pid=$(single_path_pid "$wanted" AppNavi 2>/dev/null || true)
        [ -n "$pid" ] && { printf '%s\n' "$pid"; return 0; }
        "$SLEEP" 1
        tries=$((tries + 1))
    done
    return 1
}
parent_pid() {
    "$AWK" '$1 == "PPid:" { print $2; found=1; exit } END { if (!found) exit 1 }' "$(proc_path "$1" status)"
}
arg_count() {
    arg_pid=$1
    wanted_arg=$2
    "$TR" '\000' '\n' <"$(proc_path "$arg_pid" cmdline)" |
        "$GREP" -F -x -c -e "$wanted_arg"
}
read_runtime_bytes() {
    "$DD" if="$(proc_path "$LAUNCHER_PID" mem)" bs=1 skip="$MEM_OFFSET" count=5 2>/dev/null |
        "$OD" -An -tx1 2>/dev/null | "$TR" -d ' \n'
}
write_runtime_bytes() {
    value=$1
    case "$value" in
        "$ORIGINAL_BYTES") printf '\101\017\266\135\102' ;;
        "$PATCH_BYTES") printf '\273\014\000\000\000' ;;
        *) return 1 ;;
    esac | "$DD" of="$(proc_path "$LAUNCHER_PID" mem)" bs=1 seek="$MEM_OFFSET" count=5 conv=notrunc 2>/dev/null
}
stop_launcher() {
    [ "$STOPPED" -eq 0 ] || return 0
    # Mark first so cleanup always attempts to continue after an uncertain stop result.
    STOPPED=1
    "$KILL" -STOP "$LAUNCHER_PID"
}
continue_launcher() {
    [ "$STOPPED" -eq 1 ] || return 0
    "$KILL" -CONT "$LAUNCHER_PID" || return 1
    STOPPED=0
    return 0
}
apply_runtime_patch() {
    stop_launcher || { continue_launcher >/dev/null 2>&1 || :; return 1; }
    current=$(read_runtime_bytes || true)
    [ "$current" = "$ORIGINAL_BYTES" ] || {
        continue_launcher >/dev/null 2>&1 || :
        return 1
    }
    PATCH_DIRTY=1
    write_runtime_bytes "$PATCH_BYTES" || {
        continue_launcher >/dev/null 2>&1 || :
        return 1
    }
    current=$(read_runtime_bytes || true)
    [ "$current" = "$PATCH_BYTES" ] || {
        continue_launcher >/dev/null 2>&1 || :
        return 1
    }
    continue_launcher || return 1
    return 0
}
restore_runtime_patch() {
    [ "$PATCH_DIRTY" -eq 1 ] || return 0
    stop_launcher || {
        continue_launcher >/dev/null 2>&1 || :
        return 1
    }
    write_runtime_bytes "$ORIGINAL_BYTES" || {
        continue_launcher >/dev/null 2>&1 || :
        return 1
    }
    current=$(read_runtime_bytes || true)
    [ "$current" = "$ORIGINAL_BYTES" ] || {
        continue_launcher >/dev/null 2>&1 || :
        return 1
    }
    PATCH_DIRTY=0
    continue_launcher || return 1
    return 0
}
cleanup() {
    saved_status=$?
    [ "$CLEANING" -eq 0 ] || exit "$saved_status"
    CLEANING=1
    trap - 0 HUP INT TERM
    if [ "$PATCH_DIRTY" -eq 1 ]; then
        say 'exit cleanup restoring AppLauncher runtime bytes' >&2
        restore_runtime_patch || {
            say 'RECOVERY_REQUIRED: runtime bytes could not be verified during cleanup' >&2
            [ "$saved_status" -ne 0 ] || saved_status=70
        }
    fi
    if [ "$HANDOVER_ACTIVE" -eq 1 ] && [ "$PATCH_DIRTY" -eq 0 ]; then
        rollback_unpatched || {
            say 'RECOVERY_REQUIRED: unpatched AU rollback failed during cleanup' >&2
            [ "$saved_status" -ne 0 ] || saved_status=70
        }
        HANDOVER_ACTIVE=0
    fi
    if [ "$STOPPED" -eq 1 ]; then
        continue_launcher || {
            say 'RECOVERY_REQUIRED: AppLauncher could not be continued during cleanup' >&2
            [ "$saved_status" -ne 0 ] || saved_status=70
        }
    fi
    exit "$saved_status"
}
trap cleanup 0
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

launch() { dbus launch int32:30 string:AppNavi "string:$AU_BIN" >/dev/null; }
terminate() { dbus terminate int32:30 >/dev/null; }
verify_country() {
    verify_pid=$1
    expected=$2
    forbidden=$3
    [ "$(arg_count "$verify_pid" "$expected")" -eq 1 ] || return 1
    [ "$(arg_count "$verify_pid" "$forbidden")" -eq 0 ] || return 1
}
verify_launcher_child() {
    verify_pid=$1
    [ "$(parent_pid "$verify_pid" 2>/dev/null || true)" = "$LAUNCHER_PID" ]
}
wait_handover_evidence() {
    evidence_pid=$1
    tries=0
    while [ "$tries" -lt 30 ]; do
        maps=$(proc_path "$evidence_pid" maps)
        fds=$(proc_path "$evidence_pid" fd)
        "$GREP" -F '/navi/DATA/NATION/AUS/' "$maps" >/dev/null 2>&1 && return 0
        for fd in "$fds"/*; do
            [ -e "$fd" ] || continue
            fd_target=$("$READLINK" "$fd" 2>/dev/null || true)
            case "$fd_target" in /navi/DATA/NATION/AUS/*) return 0 ;; esac
        done
        "$SLEEP" 1
        tries=$((tries + 1))
    done
    return 1
}
rollback_unpatched() {
    say 'recovering by relaunching the same AU AppNavi unpatched' >&2
    [ "$PATCH_DIRTY" -eq 0 ] || return 1
    terminate >/dev/null 2>&1 || :
    wait_absent || return 1
    launch || return 1
    rollback_pid=$(wait_path "$AU_BIN") || return 1
    verify_launcher_child "$rollback_pid" || return 1
    verify_country "$rollback_pid" -cv:5 -cv:12 || return 1
    stable_navi_ping || return 1
    say "rollback verified country=5 pid=$rollback_pid" >&2
}
fail_handover() {
    reason=$1
    say "AU country-12 handover failed: $reason" >&2
    restore_runtime_patch || {
        say 'RECOVERY_REQUIRED: AppLauncher runtime patch restoration failed' >&2
        exit 70
    }
    rollback_unpatched || {
        say 'RECOVERY_REQUIRED: unpatched AU country-5 rollback failed' >&2
        exit 70
    }
    HANDOVER_ACTIVE=0
    exit 65
}

say 'preflight'
[ "$(cat "$BOOT_ID_FILE" 2>/dev/null || true)" = "$EXPECTED_BOOT_ID" ] || die 'boot identity changed'
[ "$(cat "$POINTER" 2>/dev/null || true)" = "$AU_BIN" ] || die 'AU pointer is not active'
[ -f "$AU_BIN" ] && [ "$(sha "$AU_BIN")" = "$AU_SHA" ] || die 'AU AppNavi hash mismatch'
[ -f "$STOCK_BIN" ] && [ "$(sha "$STOCK_BIN")" = "$STOCK_SHA" ] || die 'stock AppNavi hash mismatch'
mount_is_ro "$AU_MOUNT" || die "$AU_MOUNT is not uniquely read-only"
mount_is_ro "$STOCK_MOUNT" || die "$STOCK_MOUNT is not uniquely read-only"
[ -f "$SESSION_ENV" ] || die 'session bus environment is unavailable'
DBUS_SESSION_BUS_ADDRESS=$(sed -n 's/^DBUS_SESSION_BUS_ADDRESS=//p' "$SESSION_ENV")
[ -n "$DBUS_SESSION_BUS_ADDRESS" ] || die 'session bus address is empty'
export DBUS_SESSION_BUS_ADDRESS
launcher_owned || die 'AppLauncher does not own its session-bus name'
LAUNCHER_PID=$(named_pid AppLauncher) || die 'expected exactly one AppLauncher process'
LAUNCHER_EXE=$("$READLINK" "$(proc_path "$LAUNCHER_PID" exe)" 2>/dev/null || true)
[ -n "$LAUNCHER_EXE" ] || die 'AppLauncher executable path is unavailable'
[ "$(sha "$(proc_path "$LAUNCHER_PID" exe)")" = "$APPLAUNCHER_SHA" ] || die 'AppLauncher hash mismatch'
map_expected=$(printf '%s' "$LAUNCHER_EXE" | sed 's/ /\\040/g')
LOAD_BASE=
load_count=0
while IFS=' ' read -r map_range map_perms map_offset _map_dev _map_inode map_path; do
    [ "$map_perms" = r-xp ] || continue
    [ "$map_offset" = 00000000 ] || continue
    [ "$map_path" = "$map_expected" ] || continue
    LOAD_BASE=${map_range%%-*}
    load_count=$((load_count + 1))
done <"$(proc_path "$LAUNCHER_PID" maps)"
[ "$load_count" -eq 1 ] || die 'AppLauncher has no unique zero-offset executable mapping'
case "$LOAD_BASE" in *[!0-9a-fA-F]*|'') die 'invalid AppLauncher map base' ;; esac
MEM_OFFSET=$((0x$LOAD_BASE + PATCH_OFFSET))

old_pid=$(single_path_pid "$AU_BIN" AppNavi 2>/dev/null || true)
[ -n "$old_pid" ] || die 'expected exactly one AU AppNavi process'
verify_launcher_child "$old_pid" || die 'AU AppNavi is not a child of AppLauncher'
verify_country "$old_pid" -cv:5 -cv:12 || die 'current AU AppNavi is not uniquely country 5'
stable_navi_ping || die 'current AU navigation bus is not stable'
# A usable in-script rollback helper is preflighted by proving its launch inputs
# and unpatched starting process are available before touching AppLauncher.
[ -x "$AU_BIN" ] || die 'AU AppNavi is not executable for rollback'
[ -r "$(proc_path "$LAUNCHER_PID" mem)" ] && [ -w "$(proc_path "$LAUNCHER_PID" mem)" ] || die 'AppLauncher runtime memory is not readable and writable'

say "patching AppLauncher pid=$LAUNCHER_PID offset=$MEM_OFFSET"
apply_runtime_patch || {
    restore_runtime_patch || say 'RECOVERY_REQUIRED: failed patch write may not have been restored' >&2
    die 'runtime patch preimage/write/verification failed'
}
HANDOVER_ACTIVE=1
say "terminating current AU AppNavi pid=$old_pid through AppLauncher"
terminate || fail_handover 'terminate request failed'
wait_absent || fail_handover 'current AU AppNavi did not exit'
say 'requesting AU country-12 launch through AppLauncher'
launch
launch_status=$?
# Restore immediately after the launch request, before waiting for AppNavi.
restore_runtime_patch || fail_handover 'runtime patch restoration failed'
[ "$launch_status" -eq 0 ] || fail_handover 'AU country-12 launch request failed'

new_pid=$(wait_path "$AU_BIN" 2>/dev/null || true)
[ -n "$new_pid" ] || fail_handover 'country-12 AU AppNavi did not appear'
verify_launcher_child "$new_pid" || fail_handover 'country-12 AU AppNavi is not a child of AppLauncher'
verify_country "$new_pid" -cv:12 -cv:5 || fail_handover 'AU AppNavi argv is not exactly country 12'
stable_navi_ping || fail_handover 'country-12 navigation bus liveness was unstable'
wait_handover_evidence "$new_pid" || fail_handover 'AUS map or userdata open evidence did not appear'
[ "$(single_path_pid "$AU_BIN" AppNavi 2>/dev/null || true)" = "$new_pid" ] ||
    fail_handover 'country-12 AU AppNavi was not stable'
say "LIVE_OK old_pid=$old_pid new_pid=$new_pid country=12 launcher_pid=$LAUNCHER_PID"
HANDOVER_ACTIVE=0
