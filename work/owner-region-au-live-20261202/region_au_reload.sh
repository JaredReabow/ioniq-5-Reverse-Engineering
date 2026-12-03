#!/bin/sh
# Bounded OEM Settings reload after the AU AppSetup bind is active.
# Mutates only AppSetup through AppLauncher; never AppLauncher/ApplicationManager
# processes, never vehicle controls.
set -eu
umask 077
export LC_ALL=C

VERSION=0.7.1
STOCK_SHA=5221ed11a7945eee448c39f8c0a6b52ee2e3130ff8df5fb8b0a9d1c2343200b3
CURRENT_SHA=557239b6b3627bcfdbcf058a13bfe38a1c4917d6896a2c9d3e2047fd79b0d286
PATCHED_SHA=e54af1104d34b9d530567e730525494cc5b021147e8ab5949a4a09c6e9bc646e
TARGET_SHA=
BEFORE_SHA=
MODE=reload
APPID=60
PROC=${AU_RELOAD_PROC:-/proc}
TARGET=${AU_RELOAD_TARGET:-/app/bin/AppSetup}
SESSION=${AU_RELOAD_SESSION:-/tmp/session_appmgr}
DBUS=${AU_RELOAD_DBUS:-}
BASE64=${AU_RELOAD_BASE64:-base64}
TIMEOUT=${AU_RELOAD_TIMEOUT:-30}
SLEEP=${AU_RELOAD_SLEEP:-sleep}
TEST_MODE=${AU_RELOAD_TEST_MODE:-0}
FINALIZED=0
CURRENT_STEP=startup

fail() {
    PHASE=$1
    DETAIL=${2:-$PHASE}
    if [ "$MODE" = capture ]; then
        ACTION=capture-failed-no-mutation
    else
        ACTION=disable-bind-and-relaunch-stock
    fi
    write_receipt failed "$PHASE" || true
    printf 'au-reload: failed phase=%s detail=%s action=%s\n' \
        "$PHASE" "$DETAIL" "$ACTION" >&2
    FINALIZED=1
    exit 1
}

on_exit() {
    code=$?
    trap - EXIT
    if [ "$code" -ne 0 ] && [ "$FINALIZED" = 0 ]; then
        DETAIL=${DETAIL:-$CURRENT_STEP}
        [ -n "${PHASE:-}" ] || PHASE=startup
        if [ "$MODE" = capture ]; then
            ACTION=capture-failed-no-mutation
        else
            ACTION=disable-bind-and-relaunch-stock
        fi
        write_receipt failed "$PHASE" || true
        printf 'au-reload: failed phase=%s detail=%s action=%s\n' \
            "$PHASE" "$DETAIL" "$ACTION" >&2
    fi
    exit "$code"
}

uid_now() {
    if [ "$TEST_MODE" = 1 ]; then
        printf '%s\n' "${AU_RELOAD_TEST_UID:-0}"
    else
        id -u
    fi
}
EXPECT_UID=${AU_RELOAD_TEST_UID:-0}

sha_file() { sha256sum "$1" | cut -d' ' -f1; }

count_lines() {
    printf '%s\n' "$1" | sed '/^$/d' | wc -l | tr -d ' '
}

valid_sha() {
    [ ${#1} -eq 64 ] || return 1
    case $1 in *[!0-9a-f]*) return 1 ;; esac
}

admitted_sha() {
    case $1 in
        "$STOCK_SHA"|"$CURRENT_SHA"|"$PATCHED_SHA") return 0 ;;
    esac
    return 1
}

admitted_candidate() {
    [ "$1" = "$CURRENT_SHA" ] || [ "$1" = "$PATCHED_SHA" ]
}

pid_live() {
    case $1 in ''|*[!0-9]*) return 1 ;; esac
    [ -d "$PROC/$1" ] && [ ! -L "$PROC/$1" ]
}

settings_pids() {
    for entry in "$PROC"/[0-9]*/cmdline; do
        [ -f "$entry" ] || continue
        pid=${entry%/cmdline}
        pid=${pid##*/}
        case $pid in ''|*[!0-9]*) continue ;; esac
        argv0=$(tr '\000' '\n' <"$entry" | sed -n '1p')
        [ "$argv0" = "$TARGET" ] && printf '%s\n' "$pid"
    done
    return 0
}

appid_from_pid() {
    pid=$1
    [ -r "$PROC/$pid/environ" ] || return 1
    value=$(tr '\000' '\n' <"$PROC/$pid/environ" | sed -n 's/^APPID=//p')
    [ "$(count_lines "$value")" = 1 ] || return 1
    case $value in ''|*[!0-9]*) return 1 ;; esac
    printf '%s\n' "$value"
}

critical_args() {
    pid=$1
    [ -r "$PROC/$pid/cmdline" ] || return 1
    argv0=$(tr '\000' '\n' <"$PROC/$pid/cmdline" | sed -n '1p')
    [ "$argv0" = "$TARGET" ] || return 1
    tr '\000' '\n' <"$PROC/$pid/cmdline" |
        sed '1d;/^-cnt:/d' | LC_ALL=C sort | sha256sum | cut -d' ' -f1
}

manager_is_appsetup() {
    appid=$1
    [ -r "$SESSION" ] || return 1
    reply=$("$DBUS" --bus="$(cat "$SESSION")" --print-reply --reply-timeout=10000 \
        --dest=com.lge.hyundai.avn.appmanager /Information \
        com.lge.avn.appmanager.info.ask_binary_name "int32:$appid") || return 1
    [ ${#reply} -le 4096 ] || return 1
    [ "$(printf '%s\n' "$reply" |
        sed -n 's/^[[:space:]]*string "\([^"]*\)"[[:space:]]*$/\1/p')" = AppSetup ]
}

root_ro() {
    [ -f "$PROC/mounts" ] || return 1
    while read -r source mount fstype options rest; do
        [ "$mount" = / ] || continue
        case ",$options," in
            *,ro,*) return 0 ;;
        esac
    done <"$PROC/mounts"
    return 1
}

target_mount_ro() {
    [ -f "$PROC/self/mountinfo" ] || return 1
    count=0
    read_only=0
    while read -r id parent device root mount options rest; do
        [ "$mount" = "$TARGET" ] || continue
        count=$((count + 1))
        case ",$options," in
            *,ro,*) read_only=1 ;;
        esac
    done <"$PROC/self/mountinfo"
    [ "$count" = 1 ] && [ "$read_only" = 1 ]
}

target_mount_count() {
    [ -f "$PROC/self/mountinfo" ] || { printf '0\n'; return 0; }
    count=0
    while read -r id parent device root mount options rest; do
        [ "$mount" = "$TARGET" ] && count=$((count + 1))
    done <"$PROC/self/mountinfo"
    printf '%s\n' "$count"
}

wired_recovery() {
    if [ -f "$PROC/net/tcp" ]; then
        while read -r _ local _ state _rest; do
            case "$local" in
                01002A0A:0016|00000000:0016)
                    [ "$state" = 0A ] && return 0
                    ;;
            esac
        done <"$PROC/net/tcp"
    fi
    [ -f "$PROC/net/tcp6" ] || return 1
    while read -r _ local _ state _rest; do
        case "$local" in
            0000000000000000FFFF000001002A0A:0016)
                [ "$state" = 0A ] && return 0
                ;;
        esac
    done <"$PROC/net/tcp6"
    return 1
}

write_receipt() {
    state=$1
    phase=$2
    [ -n "${GEN_DIR:-}" ] && [ -d "$GEN_DIR" ] && [ ! -L "$GEN_DIR" ] || return 0
    tmp=$GEN_DIR/.reload.receipt.$$
    {
        printf 'version=%s\n' "$VERSION"
        printf 'state=%s\n' "$state"
        printf 'phase=%s\n' "$phase"
        printf 'detail=%s\n' "${DETAIL:-}"
        printf 'mode=%s\n' "$MODE"
        printf 'appid=%s\n' "$APPID"
        printf 'stock_sha256=%s\n' "$STOCK_SHA"
        printf 'candidate_sha256=%s\n' "${TARGET_SHA:-}"
        printf 'before_sha256=%s\n' "${BEFORE_SHA:-}"
        printf 'old_pid=%s\n' "${OLD_PID:-}"
        printf 'new_pid=%s\n' "${NEW_PID:-}"
        printf 'old_sha256=%s\n' "${OLD_SHA:-}"
        printf 'critical_args_sha256=%s\n' "${ARGS_SHA:-}"
        printf 'action=%s\n' "${ACTION:-none}"
        printf 'updated=%s\n' "$(date -u +%Y%m%dT%H%M%SZ)"
    } >"$tmp" || return 1
    chmod 600 "$tmp"
    sync
    mv -f "$tmp" "$GEN_DIR/reload.receipt"
    sync
}

recorded_predecessor_hash() {
    primary=$ROOT/receipt
    detach=$ROOT/detach.receipt
    [ -f "$primary" ] && [ ! -L "$primary" ] || return 1
    [ -f "$detach" ] && [ ! -L "$detach" ] || return 1
    [ "$(sed -n 's/^state=//p' "$primary")" = disabled ] || return 1
    candidate=$(sed -n 's/^candidate=//p' "$primary")
    admitted_sha "$candidate" || return 1
    [ "$(sed -n 's/^state=//p' "$detach")" = detached ] || return 1
    [ "$(sed -n 's/^old_pid=//p' "$detach")" = "$OLD_PID" ] || return 1
    [ "$(sed -n 's/^old_sha256=//p' "$detach")" = "$candidate" ] || return 1
    [ "$(sed -n 's/^old_exe=//p' "$detach")" = / ] || return 1
    printf '%s\n' "$candidate"
}

read_before() {
    BEFORE=$GEN_DIR/appsetup-launch.before
    [ -f "$BEFORE" ] && [ ! -L "$BEFORE" ] || fail preflight before-file
    [ "$(sed -n 's/^version=//p' "$BEFORE")" = 1 ] || fail preflight before-version
    [ "$(sed -n 's/^appid=//p' "$BEFORE")" = "$APPID" ] || fail preflight before-appid
    BEFORE_PID=$(sed -n 's/^pid=//p' "$BEFORE")
    case $BEFORE_PID in ''|*[!0-9]*) fail preflight before-pid ;; esac
    BEFORE_SHA=$(sed -n 's/^sha256=//p' "$BEFORE")
    admitted_sha "$BEFORE_SHA" || fail preflight before-hash
    BEFORE_BOOT=$(sed -n 's/^boot_id=//p' "$BEFORE")
    [ "$BEFORE_BOOT" = "$(cat "$PROC/sys/kernel/random/boot_id")" ] ||
        fail preflight before-boot
    [ "$(sed -n 's/^root_ro=//p' "$BEFORE")" = yes ] ||
        fail preflight before-root
    [ "$(sed -n 's/^wired_recovery=//p' "$BEFORE")" = yes ] ||
        fail preflight before-wired
    cmdline_b64=$(sed -n 's/^cmdline_b64=//p' "$BEFORE")
    [ -n "$cmdline_b64" ] || fail preflight before-cmdline
    decoded=$GEN_DIR/.reload-cmdline.$$
    rm -f "$decoded"
    if ! printf '%s' "$cmdline_b64" | "$BASE64" -d >"$decoded" 2>/dev/null; then
        rm -f "$decoded"
        fail preflight before-base64
    fi
    size=$(wc -c <"$decoded" | tr -d ' ')
    if [ "$size" -lt 1 ] || [ "$size" -gt 65536 ]; then
        rm -f "$decoded"
        fail preflight before-cmdline-size
    fi
    argv0=$(tr '\000' '\n' <"$decoded" | sed -n '1p')
    [ "$argv0" = "$TARGET" ] || {
        rm -f "$decoded"
        fail preflight before-argv0
    }
    ARGS_SHA=$(tr '\000' '\n' <"$decoded" |
        sed '1d;/^-cnt:/d' | LC_ALL=C sort |
        sha256sum | cut -d' ' -f1) || {
        rm -f "$decoded"
        fail preflight before-args
    }
    rm -f "$decoded"
    valid_sha "$ARGS_SHA" || fail preflight before-args
}

preflight() {
    [ "$(uid_now)" = "$EXPECT_UID" ] || fail preflight not-root
    [ "$(readlink "$PROC/self/ns/mnt")" = "$(readlink "$PROC/1/ns/mnt")" ] ||
        fail preflight pid1-namespace
    [ -r "$SESSION" ] || fail preflight session-bus
    [ -n "$DBUS" ] && [ -x "$DBUS" ] || fail preflight dbus-send
    root_ro || fail preflight root-not-read-only
    target_mount_ro || fail preflight target-mount
    wired_recovery || fail preflight wired-recovery
    [ -f "$TARGET" ] && [ ! -L "$TARGET" ] || fail preflight target
    [ "$(sha_file "$TARGET")" = "$TARGET_SHA" ] || fail preflight candidate-not-visible
    pids=$(settings_pids)
    [ "$(count_lines "$pids")" = 1 ] || fail preflight settings-count
    OLD_PID=$pids
    [ -d "$PROC/$OLD_PID" ] || fail preflight old-pid
    OLD_EXE=$(readlink "$PROC/$OLD_PID/exe" 2>/dev/null || true)
    case $OLD_EXE in
        "$TARGET"|"$TARGET (deleted)")
            CURRENT_STEP=preflight-running-hash
            OLD_SHA=$(sha_file "$PROC/$OLD_PID/exe" 2>/dev/null) ||
                fail preflight running-hash
            ;;
        /)
            OLD_SHA=$BEFORE_SHA
            ;;
        *)
            fail preflight running-exe
            ;;
    esac
    admitted_sha "$OLD_SHA" || fail preflight running-hash
    [ "$OLD_SHA" = "$BEFORE_SHA" ] || fail preflight running-hash-mismatch
    [ "$(appid_from_pid "$OLD_PID")" = "$APPID" ] || fail preflight appid
    [ "$BEFORE_PID" = "$OLD_PID" ] || fail preflight pid-changed
    [ "$(critical_args "$OLD_PID")" = "$ARGS_SHA" ] || fail preflight args
    manager_is_appsetup "$APPID" || fail preflight manager-identity
}

wait_after() {
    deadline=$(( $(date +%s) + TIMEOUT ))
    launched=0
    while [ "$(date +%s)" -le "$deadline" ]; do
        pids=$(settings_pids)
        count=$(count_lines "$pids")
        case $count in
            0)
                if [ "$launched" = 0 ]; then
                    write_receipt running launching
                    "$DBUS" --bus="$(cat "$SESSION")" --print-reply --reply-timeout=10000 \
                        --dest=com.lge.avn.applauncher /Request \
                        com.lge.avn.applauncher.request.launch "int32:$APPID" \
                        string:AppSetup string:/app/bin/AppSetup ||
                        fail verify launch-request
                    launched=1
                fi
                ;;
            1)
                NEW_PID=$pids
                if [ "$NEW_PID" != "$OLD_PID" ] &&
                    [ "$(sha_file "$PROC/$NEW_PID/exe")" = "$TARGET_SHA" ] &&
                    [ "$(appid_from_pid "$NEW_PID")" = "$APPID" ] &&
                    [ "$(critical_args "$NEW_PID")" = "$ARGS_SHA" ] &&
                    manager_is_appsetup "$APPID"; then
                    return 0
                fi
                ;;
            *)
                fail verify duplicate-settings
                ;;
        esac
        $SLEEP 1
    done
    fail verify timeout
}

load_generation() {
    [ $# -eq 2 ] && [ "$1" = --generation ] || {
        printf 'usage: region_au_reload.sh --generation GEN [--capture]\n' >&2
        exit 64
    }
    GEN=$2
    case $GEN in gen-*) ;; *) fail preflight generation ;; esac
    case $GEN in */*) fail preflight generation ;; esac
    ROOT=${AU_RELOAD_STAGE:-/rw_data/owner-region-au}
    GEN_DIR=$ROOT/$GEN
    [ -d "$GEN_DIR" ] && [ ! -L "$GEN_DIR" ] || fail preflight generation
    [ -f "$GEN_DIR/.complete" ] && [ ! -L "$GEN_DIR/.complete" ] ||
        fail preflight generation-incomplete
    set -- $(cat "$GEN_DIR/.complete")
    [ "${1:-}" = "$GEN" ] && [ -n "${2:-}" ] || fail preflight generation-incomplete
    [ -f "$GEN_DIR/manifest" ] && [ ! -L "$GEN_DIR/manifest" ] ||
        fail preflight generation-manifest
    [ "$(sha_file "$GEN_DIR/manifest")" = "$2" ] ||
        fail preflight generation-manifest-digest
    MANIFEST_BOOT=$(sed -n 's/^boot=//p' "$GEN_DIR/manifest")
    [ -n "$MANIFEST_BOOT" ] &&
        [ "$MANIFEST_BOOT" = "$(cat "$PROC/sys/kernel/random/boot_id")" ] ||
        fail preflight boot-drift
    TARGET_SHA=$(sed -n 's/^candidate=//p' "$GEN_DIR/manifest")
    admitted_candidate "$TARGET_SHA" || fail preflight candidate-manifest
}

capture_preflight() {
    BEFORE=$GEN_DIR/appsetup-launch.before
    [ ! -e "$BEFORE" ] && [ ! -L "$BEFORE" ] || fail capture record-exists
    [ "$(uid_now)" = "$EXPECT_UID" ] || fail capture not-root
    [ "$(readlink "$PROC/self/ns/mnt")" = "$(readlink "$PROC/1/ns/mnt")" ] ||
        fail capture pid1-namespace
    root_ro || fail capture root-not-read-only
    wired_recovery || fail capture wired-recovery
    [ -f "$TARGET" ] && [ ! -L "$TARGET" ] || fail capture target
    [ "$(sha_file "$TARGET")" = "$STOCK_SHA" ] || fail capture target-not-stock
    [ "$(target_mount_count)" = 0 ] || fail capture target-still-mounted
    pids=$(settings_pids)
    [ "$(count_lines "$pids")" = 1 ] || fail capture settings-count
    OLD_PID=$pids
    [ -d "$PROC/$OLD_PID" ] || fail capture old-pid
    OLD_EXE=$(readlink "$PROC/$OLD_PID/exe" 2>/dev/null || true)
    case $OLD_EXE in
        "$TARGET"|"$TARGET (deleted)")
            CURRENT_STEP=capture-running-hash
            OLD_SHA=$(sha_file "$PROC/$OLD_PID/exe" 2>/dev/null) ||
                fail capture running-hash
            HASH_SOURCE=live-exe
            ;;
        /)
            CURRENT_STEP=capture-recorded-hash
            OLD_SHA=$(recorded_predecessor_hash 2>/dev/null) ||
                fail capture running-hash-record
            HASH_SOURCE=detach-receipt
            ;;
        *) fail capture running-exe ;;
    esac
    admitted_sha "$OLD_SHA" || fail capture running-hash
    [ "$(appid_from_pid "$OLD_PID")" = "$APPID" ] || fail capture appid
    cmdline_file=$PROC/$OLD_PID/cmdline
    [ -f "$cmdline_file" ] || fail capture cmdline-missing
    cmdline_size=$(wc -c <"$cmdline_file" | tr -d ' ')
    [ "$cmdline_size" -gt 0 ] && [ "$cmdline_size" -le 65536 ] ||
        fail capture cmdline-size
    argv0=$(tr '\000' '\n' <"$cmdline_file" | sed -n '1p')
    [ "$argv0" = "$TARGET" ] || fail capture cmdline-argv0
    argv_count=$(tr '\000' '\n' <"$cmdline_file" | wc -l | tr -d ' ')
    [ "$argv_count" -ge 2 ] || fail capture cmdline-unterminated
    CMDLINE_B64=$("$BASE64" <"$cmdline_file" | tr -d '\n')
    [ -n "$CMDLINE_B64" ] || fail capture cmdline-encode
}

capture_record() {
    BEFORE=$GEN_DIR/appsetup-launch.before
    tmp=$GEN_DIR/.appsetup-launch.before.$$
    (
        set -C
        {
            printf 'version=1\n'
            printf 'appid=%s\n' "$APPID"
            printf 'pid=%s\n' "$OLD_PID"
            printf 'sha256=%s\n' "$OLD_SHA"
            printf 'boot_id=%s\n' "$(cat "$PROC/sys/kernel/random/boot_id")"
            printf 'root_ro=yes\n'
            printf 'wired_recovery=yes\n'
            printf 'predecessor_exe=%s\n' "$OLD_EXE"
            printf 'predecessor_hash_source=%s\n' "$HASH_SOURCE"
            printf 'cmdline_b64=%s\n' "$CMDLINE_B64"
        } >"$tmp"
    ) || fail capture record-write
    chmod 600 "$tmp" || fail capture record-mode
    sync
    ln "$tmp" "$BEFORE" || {
        rm -f "$tmp"
        fail capture record-exists
    }
    rm -f "$tmp"
    sync
    [ -f "$BEFORE" ] && [ ! -L "$BEFORE" ] || fail capture record-missing
    [ "$(sed -n 's/^version=//p' "$BEFORE")" = 1 ] || fail capture record-version
    [ "$(sed -n 's/^appid=//p' "$BEFORE")" = "$APPID" ] || fail capture record-appid
    [ "$(sed -n 's/^pid=//p' "$BEFORE")" = "$OLD_PID" ] || fail capture record-pid
    [ "$(sed -n 's/^sha256=//p' "$BEFORE")" = "$OLD_SHA" ] || fail capture record-hash
    [ "$(sed -n 's/^cmdline_b64=//p' "$BEFORE")" = "$CMDLINE_B64" ] ||
        fail capture record-cmdline
}

capture_main() {
    PHASE=capture
    write_receipt running capture
    capture_preflight
    capture_record
    ACTION=none
    PHASE=verify
    write_receipt complete capture-record
    FINALIZED=1
    printf 'au-capture: complete pid=%s sha256=%s record=%s\n' \
        "$OLD_PID" "$OLD_SHA" "$BEFORE"
}

main() {
    CAPTURE=0
    if [ $# -eq 3 ] && [ "$3" = --capture ]; then
        CAPTURE=1
        MODE=capture
        set -- "$1" "$2"
    fi
    load_generation "$@"
    if [ "$CAPTURE" = 1 ]; then
        capture_main
        return 0
    fi
    DBUS=${DBUS:-$(command -v dbus-send || true)}
    OLD_PID=
    NEW_PID=
    ARGS_SHA=
    ACTION=disable-bind-and-relaunch-stock
    PHASE=preflight
    write_receipt running preflight
    read_before
    preflight
    write_receipt running terminating
    "$DBUS" --bus="$(cat "$SESSION")" --print-reply --reply-timeout=10000 \
        --dest=com.lge.avn.applauncher /Request \
        com.lge.avn.applauncher.request.terminate "int32:$APPID" ||
        fail terminating terminate-request
    wait_after
    ACTION=none
    write_receipt complete verify
    FINALIZED=1
    printf 'au-reload: complete old_pid=%s new_pid=%s appid=%s args=%s\n' \
        "$OLD_PID" "$NEW_PID" "$APPID" "$ARGS_SHA"
}

trap on_exit EXIT
trap 'fail interrupted signal' HUP INT TERM
main "$@"
