#!/bin/sh
# Hash-bound AU AppSetup bind deployment for the live unit (/bin/sh only).
# Writes only below /rw_data/owner-region-au; never replaces /app or reboots.
set -eu
umask 077
export LC_ALL=C

VERSION=0.7.1
STOCK_SHA=5221ed11a7945eee448c39f8c0a6b52ee2e3130ff8df5fb8b0a9d1c2343200b3
CURRENT_SHA=557239b6b3627bcfdbcf058a13bfe38a1c4917d6896a2c9d3e2047fd79b0d286
PATCHED_SHA=e54af1104d34b9d530567e730525494cc5b021147e8ab5949a4a09c6e9bc646e
SIZE=15043040
APPID=60
DETACH_ACTIVE=0

PROC=${AU_REGION_PROC:-/proc}
RW=${AU_REGION_RW:-/rw_data}
APP=${AU_REGION_APP:-/app}
MOUNT_CMD=${AU_REGION_MOUNT:-mount}
UMOUNT_CMD=${AU_REGION_UMOUNT:-umount}
SHA_CMD=${AU_REGION_SHA256:-sha256sum}
STAT_CMD=${AU_REGION_STAT:-stat}
STAGE=$RW/owner-region-au
TARGET=$APP/bin/AppSetup
RECEIPT=$STAGE/receipt
DETACH_RECEIPT=$STAGE/detach.receipt
MOUNTINFO=$PROC/self/mountinfo
MOUNTS=$PROC/mounts

fail() {
    if [ "$DETACH_ACTIVE" = 1 ]; then
        DETAIL=$1
        DETACH_ACTIVE=0
        write_detach_receipt detach-refused "$DETAIL" ||
            printf 'au-region: detach receipt write failed\n' >&2
    fi
    printf 'au-region: %s\n' "$1" >&2
    exit 78
}
say() { printf '%s\n' "$1"; }

sha_file() { $SHA_CMD "$1" | cut -d' ' -f1; }
meta() { $STAT_CMD -c "$1" "$2"; }

uid_now() {
    if [ "${AU_REGION_TEST_MODE:-0}" = 1 ]; then
        printf '%s\n' "${AU_REGION_TEST_UID:-0}"
    else
        id -u
    fi
}
EXPECT_UID=${AU_REGION_TEST_UID:-0}

root_ro() {
    [ -f "$MOUNTS" ] || return 1
    while read -r src mnt fstype opts rest; do
        [ "$mnt" = / ] || continue
        case ",$opts," in
            *,ro,*) return 0 ;;
        esac
    done <"$MOUNTS"
    return 1
}

pid1_ns() {
    [ -L "$PROC/self/ns/mnt" ] && [ -L "$PROC/1/ns/mnt" ] || return 1
    [ "$(readlink "$PROC/self/ns/mnt")" = "$(readlink "$PROC/1/ns/mnt")" ]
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

gates() {
    [ "$(uid_now)" = "$EXPECT_UID" ] || fail "root required"
    root_ro || fail "root filesystem must be read-only"
    pid1_ns || fail "run in the PID1 mount namespace (nsenter -t 1 -m)"
    wired_recovery || fail "wired recovery listener 10.42.0.1:22 unavailable"
}

recovery_gates() {
    [ "$(uid_now)" = "$EXPECT_UID" ] || fail "root required"
    pid1_ns || fail "run in the PID1 mount namespace (nsenter -t 1 -m)"
}

private_dir() {
    [ -d "$1" ] && [ ! -L "$1" ] || fail "unsafe directory: $1"
    [ "$(meta '%u' "$1")" = "$EXPECT_UID" ] || fail "directory owner mismatch: $1"
    [ "$(meta '%a' "$1")" = 700 ] || fail "directory mode must be 700: $1"
}

regular_stock() {
    [ -f "$1" ] && [ ! -L "$1" ] || fail "stock is not a regular non-symlink: $1"
    [ "$(meta '%s' "$1")" = "$SIZE" ] || fail "stock size mismatch"
    [ "$(sha_file "$1")" = "$STOCK_SHA" ] || fail "stock hash mismatch"
}

stock_matches() {
    [ -f "$1" ] && [ ! -L "$1" ] || return 1
    [ "$(meta '%s' "$1")" = "$SIZE" ] || return 1
    [ "$(sha_file "$1")" = "$STOCK_SHA" ]
}

admitted_sha() {
    case $1 in
        "$STOCK_SHA"|"$CURRENT_SHA"|"$PATCHED_SHA") return 0 ;;
    esac
    return 1
}

valid_hex_sha() {
    [ ${#1} -eq 64 ] || return 1
    case $1 in *[!0-9a-f]*) return 1 ;; esac
}

regular_candidate() {
    [ -f "$1" ] && [ ! -L "$1" ] || fail "candidate is not a regular non-symlink: $1"
    [ "$(meta '%s' "$1")" = "$SIZE" ] || fail "candidate size mismatch"
    case $(sha_file "$1") in
        "$CURRENT_SHA"|"$PATCHED_SHA") ;;
        *) fail "candidate hash mismatch" ;;
    esac
}

candidate_hash() {
    regular_candidate "$1"
    sha_file "$1"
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
    [ "$(printf '%s\n' "$value" | sed '/^$/d' | wc -l | tr -d ' ')" = 1 ] ||
        return 1
    case $value in ''|*[!0-9]*) return 1 ;; esac
    printf '%s\n' "$value"
}

boot_now() { cat "$PROC/sys/kernel/random/boot_id"; }

mount_count() {
    n=0
    [ -f "$MOUNTINFO" ] || { printf '0\n'; return 0; }
    while read -r _id _parent _majmin _root mnt _opts _rest; do
        [ "$mnt" = "$1" ] && n=$((n + 1))
    done <"$MOUNTINFO"
    printf '%s\n' "$n"
}

mount_id() {
    n=0
    id=
    [ -f "$MOUNTINFO" ] || return 1
    while read -r current _parent _majmin _root mnt _opts _rest; do
        if [ "$mnt" = "$1" ]; then
            n=$((n + 1))
            id=$current
        fi
    done <"$MOUNTINFO"
    [ "$n" = 1 ] || return 1
    printf '%s\n' "$id"
}

mount_is_ro() {
    [ -f "$MOUNTINFO" ] || return 1
    while read -r current _parent _majmin _root mnt opts _rest; do
        if [ "$mnt" = "$1" ] && [ "$current" = "$2" ]; then
            case ",$opts," in
                *,ro,*) return 0 ;;
            esac
        fi
    done <"$MOUNTINFO"
    return 1
}

bound_to_candidate() {
    [ "$(meta '%d:%i' "$TARGET")" = "$(meta '%d:%i' "$3")" ]
}

write_receipt() {
    tmp=$STAGE/.receipt.$$
    {
        printf 'version=%s\n' "$VERSION"
        printf 'state=%s\n' "$1"
        printf 'generation=%s\n' "${2:-}"
        printf 'boot=%s\n' "${3:-}"
        printf 'candidate=%s\n' "${4:-}"
        printf 'stock=%s\n' "$STOCK_SHA"
        printf 'updated=%s\n' "$(date -u +%Y%m%dT%H%M%SZ)"
    } >"$tmp" || fail "receipt write failed"
    chmod 600 "$tmp"
    sync
    mv -f "$tmp" "$RECEIPT" || fail "receipt replace failed"
    sync
}

write_detach_receipt() {
    state=$1
    detail=$2
    private_dir "$STAGE"
    tmp=$STAGE/.detach.receipt.$$
    {
        printf 'version=%s\n' "$VERSION"
        printf 'state=%s\n' "$state"
        printf 'detail=%s\n' "$detail"
        printf 'generation=%s\n' "${DETACH_GEN:-}"
        printf 'candidate=%s\n' "${DETACH_CANDIDATE:-}"
        printf 'stock=%s\n' "$STOCK_SHA"
        printf 'mount_id=%s\n' "${DETACH_MOUNT_ID:-}"
        printf 'old_pid=%s\n' "${DETACH_PID:-}"
        printf 'old_sha256=%s\n' "${DETACH_OLD_SHA:-}"
        printf 'old_cmdline_sha256=%s\n' "${DETACH_CMDLINE_SHA:-}"
        printf 'old_exe=%s\n' "${DETACH_EXE:-}"
        printf 'updated=%s\n' "$(date -u +%Y%m%dT%H%M%SZ)"
    } >"$tmp" || return 1
    chmod 600 "$tmp" || return 1
    sync
    mv -f "$tmp" "$DETACH_RECEIPT" || return 1
    sync
}

detach_fail() {
    state=$1
    detail=$2
    write_detach_receipt "$state" "$detail" ||
        printf 'au-region: detach receipt write failed\n' >&2
    DETACH_ACTIVE=0
    fail "busy detach failed: $detail"
}

receipt_value() {
    [ -f "$RECEIPT" ] && [ ! -L "$RECEIPT" ] || return 1
    [ "$(meta '%u' "$RECEIPT")" = "$EXPECT_UID" ] || fail "unsafe receipt owner"
    [ "$(meta '%a' "$RECEIPT")" = 600 ] || fail "unsafe receipt mode"
    sed -n "s/^$1=//p" "$RECEIPT" | head -n 1
}

detach_receipt_value() {
    [ -f "$DETACH_RECEIPT" ] && [ ! -L "$DETACH_RECEIPT" ] || return 1
    [ "$(meta '%u' "$DETACH_RECEIPT")" = "$EXPECT_UID" ] ||
        fail "unsafe detach receipt owner"
    [ "$(meta '%a' "$DETACH_RECEIPT")" = 600 ] ||
        fail "unsafe detach receipt mode"
    sed -n "s/^$1=//p" "$DETACH_RECEIPT" | head -n 1
}

generation_dir() {
    case $1 in
        gen-*) ;;
        *) fail "invalid generation" ;;
    esac
    case $1 in
        */*) fail "invalid generation" ;;
    esac
    printf '%s/%s\n' "$STAGE" "$1"
}

load_generation() {
    GEN=$1
    GDIR=$(generation_dir "$GEN")
    private_dir "$STAGE"
    private_dir "$GDIR"
    [ -f "$GDIR/.complete" ] && [ ! -L "$GDIR/.complete" ] || fail "incomplete generation"
    set -- $(cat "$GDIR/.complete")
    [ "${1:-}" = "$GEN" ] && [ -n "${2:-}" ] || fail "generation marker mismatch"
    [ "$(sha_file "$GDIR/manifest")" = "$2" ] || fail "manifest digest mismatch"
    MB=$(sed -n 's/^boot=//p' "$GDIR/manifest")
    MC=$(sed -n 's/^candidate=//p' "$GDIR/manifest")
    [ "$MB" = "$(boot_now)" ] || fail "boot identity changed; stage again"
    case $MC in
        "$CURRENT_SHA"|"$PATCHED_SHA") ;;
        *) fail "manifest candidate pin mismatch" ;;
    esac
    :
}

journal_dir() {
    J=$GDIR/journal
    if [ ! -d "$J" ]; then mkdir -m 700 "$J"; fi
    private_dir "$J"
}

owned_mount() {
    [ -f "$J/appsetup.id" ] && [ ! -L "$J/appsetup.id" ] || return 1
    [ "$(mount_count "$TARGET")" = 1 ] || return 1
    [ "$(mount_id "$TARGET")" = "$(cat "$J/appsetup.id")" ] || return 1
    mount_is_ro "$TARGET" "$(cat "$J/appsetup.id")" || return 1
    bound_to_candidate "$TARGET" x "$GDIR/appsetup/candidate" || return 1
    [ "$(sha_file "$TARGET")" = "$(sed -n 's/^candidate=//p' "$GDIR/manifest")" ]
}

unmount_owned() {
    if [ "$(mount_count "$TARGET")" = 0 ]; then
        rm -f "$J/appsetup.intent" "$J/appsetup.id"
        return 0
    fi
    owned_mount || fail "foreign or drifted mount requires reconciliation"
    $UMOUNT_CMD "$TARGET" || fail "owned unmount failed"
    [ "$(mount_count "$TARGET")" = 0 ] || fail "mount remains after unmount"
    rm -f "$J/appsetup.intent" "$J/appsetup.id"
}

bind_candidate() {
    journal_dir
    printf '%s\n' "$MC" >"$J/appsetup.intent"
    chmod 600 "$J/appsetup.intent"
    $MOUNT_CMD --bind "$GDIR/appsetup/candidate" "$TARGET" || fail "bind failed"
    [ "$(mount_count "$TARGET")" = 1 ] || fail "bind identity unavailable"
    mount_id "$TARGET" >"$J/appsetup.id" || fail "bind identity unavailable"
    chmod 600 "$J/appsetup.id"
    $MOUNT_CMD -o remount,bind,ro "$TARGET" || fail "read-only remount failed"
    owned_mount || fail "post-bind verification failed"
}

rollback_owned() {
    [ -n "${GDIR:-}" ] || return 0
    [ -d "${J:-}" ] || return 0
    [ -f "$J/appsetup.intent" ] || return 0
    [ "$(mount_count "$TARGET")" = 1 ] || return 0
    if [ -f "$J/appsetup.id" ] &&
        [ "$(mount_id "$TARGET" 2>/dev/null || echo none)" != "$(cat "$J/appsetup.id")" ]; then
        return 0
    fi
    bound_to_candidate "$TARGET" x "$GDIR/appsetup/candidate" || return 0
    $UMOUNT_CMD "$TARGET" >/dev/null 2>&1 || return 1
    rm -f "$J/appsetup.intent" "$J/appsetup.id"
}

apply_mode() {
    TRAP_ACTIVE=1
    trap 'rc=$?; if [ "$TRAP_ACTIVE" = 1 ]; then rollback_owned || true; write_receipt failed "${GEN:-}" "${MB:-}" "${MC:-}" || true; fi; exit "$rc"' EXIT
    trap 'exit 78' HUP INT TERM
}

cmd_stage() {
    CANDIDATE=
    SOURCE=$TARGET
    while [ $# -gt 0 ]; do
        case $1 in
            --candidate) [ $# -ge 2 ] || fail "--candidate requires a path"; CANDIDATE=$2; shift 2 ;;
            --source) [ $# -ge 2 ] || fail "--source requires a path"; SOURCE=$2; shift 2 ;;
            *) fail "unknown stage option: $1" ;;
        esac
    done
    [ -n "$CANDIDATE" ] || fail "stage requires --candidate"
    gates
    regular_stock "$SOURCE"
    MC=$(candidate_hash "$CANDIDATE")
    if [ ! -d "$STAGE" ]; then
        [ -d "$RW" ] && [ ! -L "$RW" ] || fail "rw_data unavailable"
        mkdir -m 700 "$STAGE"
    fi
    private_dir "$STAGE"
    GEN=gen-$(date -u +%Y%m%dT%H%M%SZ)-$$
    GDIR=$(generation_dir "$GEN")
    mkdir -m 700 "$GDIR"
    mkdir -m 700 "$GDIR/appsetup"
    (set -C; cat "$SOURCE" >"$GDIR/appsetup/stock") || fail "stock backup exists"
    (set -C; cat "$CANDIDATE" >"$GDIR/appsetup/candidate") || fail "candidate backup exists"
    chmod 600 "$GDIR/appsetup/stock"
    chmod 700 "$GDIR/appsetup/candidate"
    regular_stock "$GDIR/appsetup/stock"
    regular_candidate "$GDIR/appsetup/candidate"
    {
        printf 'version=%s\n' "$VERSION"
        printf 'generation=%s\n' "$GEN"
        printf 'boot=%s\n' "$(boot_now)"
        printf 'stock=%s\n' "$STOCK_SHA"
        printf 'candidate=%s\n' "$MC"
        printf 'size=%s\n' "$SIZE"
        printf 'created=%s\n' "$(date -u +%Y%m%dT%H%M%SZ)"
    } >"$GDIR/manifest"
    chmod 600 "$GDIR/manifest"
    sync
    printf '%s %s\n' "$GEN" "$(sha_file "$GDIR/manifest")" >"$GDIR/.complete.tmp"
    chmod 600 "$GDIR/.complete.tmp"
    mv -f "$GDIR/.complete.tmp" "$GDIR/.complete"
    sync
    say "generation=$GEN"
    say "stock=$STOCK_SHA"
    say "candidate=$MC"
}

cmd_apply() {
    [ $# -eq 2 ] && [ "$1" = --generation ] || fail "apply requires --generation GEN"
    gates
    load_generation "$2"
    regular_stock "$GDIR/appsetup/stock"
    regular_candidate "$GDIR/appsetup/candidate"
    [ "$(candidate_hash "$GDIR/appsetup/candidate")" = "$MC" ] ||
        fail "manifest and staged candidate differ"
    apply_mode
    J=$GDIR/journal
    if [ "$(mount_count "$TARGET")" -gt 0 ]; then
        if ! owned_mount; then
            journal_dir
            if [ ! -f "$J/appsetup.id" ] &&
                [ "$(mount_count "$TARGET")" = 1 ] &&
                mount_is_ro "$TARGET" "$(mount_id "$TARGET")" &&
                bound_to_candidate "$TARGET" x "$GDIR/appsetup/candidate"; then
                printf '%s\n' "$MC" >"$J/appsetup.intent"
                chmod 600 "$J/appsetup.intent"
                mount_id "$TARGET" >"$J/appsetup.id"
                chmod 600 "$J/appsetup.id"
            fi
        fi
        owned_mount || fail "foreign mount requires reconciliation"
    else
        regular_stock "$TARGET"
    fi
    write_receipt applying "$GEN" "$MB" "$MC"
    if ! owned_mount; then
        bind_candidate
    fi
    write_receipt applied "$GEN" "$MB" "$MC"
    TRAP_ACTIVE=0
    trap - EXIT HUP INT TERM
    say "state=applied generation=$GEN"
    say "target=$TARGET candidate=$MC ro=yes"
}

cmd_status() {
    [ $# -eq 0 ] || fail "status takes no arguments"
    say "version=$VERSION"
    say "root_ro=$(root_ro && echo yes || echo no)"
    say "pid1_namespace=$(pid1_ns && echo yes || echo no)"
    say "wired_recovery=$(wired_recovery && echo yes || echo no)"
    if [ -f "$RECEIPT" ] && [ ! -L "$RECEIPT" ]; then
        say "state=$(sed -n 's/^state=//p' "$RECEIPT" | head -n 1)"
        say "generation=$(sed -n 's/^generation=//p' "$RECEIPT" | head -n 1)"
    else
        say "state=absent"
    fi
    if [ -e "$TARGET" ]; then
        say "visible_appsetup=$(sha_file "$TARGET" 2>/dev/null || echo unreadable)"
        say "target=$(meta '%d:%i' "$TARGET" 2>/dev/null || echo unreadable)"
    else
        say "visible_appsetup=missing"
    fi
    say "mounts=$(mount_count "$TARGET")"
    if [ "$(mount_count "$TARGET")" -gt 0 ]; then
        say "mount_id=$(mount_id "$TARGET" 2>/dev/null || echo ambiguous)"
        say "mount_ro=$(mount_is_ro "$TARGET" "$(mount_id "$TARGET" 2>/dev/null || echo 0)" && echo yes || echo no)"
    fi
    GEN=$(sed -n 's/^generation=//p' "$RECEIPT" 2>/dev/null | head -n 1)
    if [ -n "$GEN" ]; then
        case $GEN in */*) GEN= ;; esac
    fi
    if [ -n "${GEN:-}" ] && [ -d "$STAGE/$GEN" ]; then
        GDIR=$STAGE/$GEN
        J=$GDIR/journal
        if [ "$(mount_count "$TARGET")" -eq 1 ] && owned_mount; then
            say "au_presentation_bound=yes"
        else
            say "au_presentation_bound=no"
        fi
    else
        say "au_presentation_bound=no"
    fi
}

detach_busy_owned() {
    DETACH_GEN=$1
    DETACH_ACTIVE=1
    load_generation "$DETACH_GEN"
    DETACH_CANDIDATE=$MC
    DETACH_MOUNT_ID=
    DETACH_PID=
    DETACH_OLD_SHA=
    DETACH_CMDLINE_SHA=
    DETACH_EXE=

    [ "$(receipt_value candidate)" = "$DETACH_CANDIDATE" ] ||
        detach_fail detach-refused receipt-candidate
    [ "$(mount_count "$TARGET")" = 1 ] ||
        detach_fail detach-refused mount-count
    DETACH_MOUNT_ID=$(mount_id "$TARGET" 2>/dev/null || true)
    [ -n "$DETACH_MOUNT_ID" ] ||
        detach_fail detach-refused mount-identity
    J=$GDIR/journal
    owned_mount || detach_fail detach-refused owned-mount
    regular_stock "$GDIR/appsetup/stock"
    regular_candidate "$GDIR/appsetup/candidate"

    pids=$(settings_pids)
    [ "$(printf '%s\n' "$pids" | sed '/^$/d' | wc -l | tr -d ' ')" = 1 ] ||
        detach_fail detach-refused settings-count
    DETACH_PID=$pids
    [ -d "$PROC/$DETACH_PID" ] ||
        detach_fail detach-refused pid-missing
    [ "$(appid_from_pid "$DETACH_PID")" = "$APPID" ] ||
        detach_fail detach-refused appid
    DETACH_OLD_SHA=$(sha_file "$PROC/$DETACH_PID/exe")
    admitted_sha "$DETACH_OLD_SHA" ||
        detach_fail detach-refused running-hash
    DETACH_EXE=$(readlink "$PROC/$DETACH_PID/exe") ||
        detach_fail detach-refused exe-link
    case $DETACH_EXE in
        "$TARGET"|"$TARGET (deleted)") ;;
        *) detach_fail detach-refused exe-path ;;
    esac
    cmdline_file=$PROC/$DETACH_PID/cmdline
    [ -f "$cmdline_file" ] ||
        detach_fail detach-refused cmdline-missing
    cmdline_size=$(wc -c <"$cmdline_file" | tr -d ' ')
    [ "$cmdline_size" -gt 0 ] && [ "$cmdline_size" -le 65536 ] ||
        detach_fail detach-refused cmdline-size
    [ "$(tr '\000' '\n' <"$cmdline_file" | sed -n '1p')" = "$TARGET" ] ||
        detach_fail detach-refused cmdline-argv0
    DETACH_CMDLINE_SHA=$(sha_file "$cmdline_file")

    $UMOUNT_CMD -l "$TARGET" ||
        detach_fail detach-failed lazy-umount-unsupported
    [ "$(mount_count "$TARGET")" = 0 ] ||
        detach_fail detach-failed mount-remains
    stock_matches "$TARGET" ||
        detach_fail detach-failed stock-not-visible
    [ -d "$PROC/$DETACH_PID" ] ||
        detach_fail detach-failed process-death
    [ "$(sha_file "$PROC/$DETACH_PID/exe")" = "$DETACH_OLD_SHA" ] ||
        detach_fail detach-failed process-hash-changed
    [ "$(sha_file "$PROC/$DETACH_PID/cmdline")" = "$DETACH_CMDLINE_SHA" ] ||
        detach_fail detach-failed cmdline-changed
    [ "$(appid_from_pid "$DETACH_PID")" = "$APPID" ] ||
        detach_fail detach-failed appid-changed
    DETACH_EXE=$(readlink "$PROC/$DETACH_PID/exe" 2>/dev/null || true)
    case $DETACH_EXE in
        "$TARGET"|"$TARGET (deleted)"|"/") ;;
        *) detach_fail detach-failed exe-path ;;
    esac

    rm -f "$J/appsetup.intent" "$J/appsetup.id"
    write_receipt disabled "$DETACH_GEN" "$(boot_now)" "$DETACH_CANDIDATE"
    write_detach_receipt detached lazy-umount
    DETACH_ACTIVE=0
    say "state=disabled generation=$DETACH_GEN detach=lazy"
    say "visible_appsetup=$STOCK_SHA"
    say "old_pid=$DETACH_PID old_sha256=$DETACH_OLD_SHA"
}

cmd_reconcile_detach() {
    [ $# -eq 2 ] && [ "$1" = --generation ] ||
        fail "reconcile-detach requires --generation GEN"
    REQUESTED=$2
    DETACH_ACTIVE=1
    gates
    [ -f "$RECEIPT" ] && [ ! -L "$RECEIPT" ] ||
        detach_fail detach-refused missing-receipt
    [ -f "$DETACH_RECEIPT" ] && [ ! -L "$DETACH_RECEIPT" ] ||
        detach_fail detach-refused missing-detach-receipt
    DETACH_GEN=$(receipt_value generation)
    [ "$DETACH_GEN" = "$REQUESTED" ] ||
        detach_fail detach-refused generation
    [ "$(detach_receipt_value generation)" = "$DETACH_GEN" ] ||
        detach_fail detach-refused detach-generation
    [ "$(detach_receipt_value state)" = detach-failed ] ||
        detach_fail detach-refused detach-state
    [ "$(detach_receipt_value detail)" = exe-path ] ||
        detach_fail detach-refused detach-detail
    DETACH_CANDIDATE=$(detach_receipt_value candidate)
    [ -n "$DETACH_CANDIDATE" ] &&
        [ "$DETACH_CANDIDATE" = "$(receipt_value candidate)" ] ||
        detach_fail detach-refused candidate
    DETACH_MOUNT_ID=$(detach_receipt_value mount_id)
    case $DETACH_MOUNT_ID in ''|*[!0-9]*) detach_fail detach-refused mount-id ;; esac
    load_generation "$DETACH_GEN"
    [ "$MC" = "$DETACH_CANDIDATE" ] ||
        detach_fail detach-refused manifest-candidate
    [ "$(mount_count "$TARGET")" = 0 ] ||
        detach_fail detach-refused mount-not-zero
    stock_matches "$TARGET" ||
        detach_fail detach-refused stock-not-visible

    DETACH_PID=$(detach_receipt_value old_pid)
    case $DETACH_PID in ''|*[!0-9]*) detach_fail detach-refused pid ;; esac
    DETACH_OLD_SHA=$(detach_receipt_value old_sha256)
    admitted_sha "$DETACH_OLD_SHA" ||
        detach_fail detach-refused recorded-hash
    DETACH_CMDLINE_SHA=$(detach_receipt_value old_cmdline_sha256)
    valid_hex_sha "$DETACH_CMDLINE_SHA" ||
        detach_fail detach-refused recorded-cmdline
    pids=$(settings_pids)
    [ "$(printf '%s\n' "$pids" | sed '/^$/d' | wc -l | tr -d ' ')" = 1 ] ||
        detach_fail detach-refused settings-count
    [ "$pids" = "$DETACH_PID" ] ||
        detach_fail detach-refused stale-pid
    [ -d "$PROC/$DETACH_PID" ] ||
        detach_fail detach-refused process-death
    [ "$(appid_from_pid "$DETACH_PID")" = "$APPID" ] ||
        detach_fail detach-refused appid
    [ "$(sha_file "$PROC/$DETACH_PID/exe")" = "$DETACH_OLD_SHA" ] ||
        detach_fail detach-refused process-hash
    [ "$(sha_file "$PROC/$DETACH_PID/cmdline")" = "$DETACH_CMDLINE_SHA" ] ||
        detach_fail detach-refused cmdline-drift
    [ "$(tr '\000' '\n' <"$PROC/$DETACH_PID/cmdline" | sed -n '1p')" = "$TARGET" ] ||
        detach_fail detach-refused cmdline-argv0
    DETACH_EXE=$(readlink "$PROC/$DETACH_PID/exe" 2>/dev/null || true)
    case $DETACH_EXE in
        "$TARGET"|"$TARGET (deleted)"|"/") ;;
        *) detach_fail detach-refused exe-path ;;
    esac

    rm -f "$GDIR/journal/appsetup.intent" "$GDIR/journal/appsetup.id"
    write_detach_receipt detached reconciled-after-lazy ||
        detach_fail detach-refused receipt-write
    write_receipt disabled "$DETACH_GEN" "$(boot_now)" "$DETACH_CANDIDATE"
    DETACH_ACTIVE=0
    say "state=detached-reconciled generation=$DETACH_GEN"
    say "visible_appsetup=$STOCK_SHA"
    say "old_pid=$DETACH_PID old_sha256=$DETACH_OLD_SHA old_exe=$DETACH_EXE"
}

cmd_disable() {
    REQUESTED=
    DETACH=0
    while [ $# -gt 0 ]; do
        case $1 in
            --detach-busy) DETACH=1; shift ;;
            --generation)
                [ $# -ge 2 ] || fail "disable options"
                REQUESTED=$2
                shift 2
                ;;
            *) fail "disable options" ;;
        esac
    done
    recovery_gates
    [ -f "$RECEIPT" ] || {
        [ "$(mount_count "$TARGET")" = 0 ] || fail "mount without receipt requires reconciliation"
        say "state=absent"
        return 0
    }
    GEN=$(receipt_value generation)
    if [ -n "$REQUESTED" ] && [ "$REQUESTED" != "$GEN" ]; then fail "receipt generation mismatch"; fi
    if [ "$DETACH" = 1 ]; then
        detach_busy_owned "$GEN"
        return 0
    fi
    DISABLED_CANDIDATE=$(receipt_value candidate)
    GDIR=$(generation_dir "$GEN")
    J=$GDIR/journal
    unmount_owned
    regular_stock "$TARGET"
    write_receipt disabled "$GEN" "$(boot_now)" "$DISABLED_CANDIDATE"
    say "state=disabled generation=$GEN"
    say "visible_appsetup=$STOCK_SHA"
}

cmd_restore() {
    cmd_disable "$@"
    [ -f "$RECEIPT" ] || {
        say "state=absent"
        return 0
    }
    GEN=$(receipt_value generation)
    RESTORED_CANDIDATE=$(receipt_value candidate)
    GDIR=$(generation_dir "$GEN")
    regular_stock "$GDIR/appsetup/stock"
    regular_stock "$TARGET"
    write_receipt restored "$GEN" "$(boot_now)" "$RESTORED_CANDIDATE"
    say "state=restored generation=$GEN preimage=$GDIR/appsetup/stock"
}

usage() {
    cat >&2 <<'EOF'
usage:
  region_au_deploy.sh stage --candidate FILE [--source FILE]
  region_au_deploy.sh apply --generation GEN
  region_au_deploy.sh status
  region_au_deploy.sh disable [--detach-busy] [--generation GEN]
  region_au_deploy.sh reconcile-detach --generation GEN
  region_au_deploy.sh restore [--generation GEN]
EOF
    exit 64
}

[ $# -ge 1 ] || usage
ACTION=$1
shift
case $ACTION in
    stage) cmd_stage "$@" ;;
    apply) cmd_apply "$@" ;;
    status) cmd_status "$@" ;;
    disable) cmd_disable "$@" ;;
    reconcile-detach) cmd_reconcile_detach "$@" ;;
    restore) cmd_restore "$@" ;;
    *) usage ;;
esac
