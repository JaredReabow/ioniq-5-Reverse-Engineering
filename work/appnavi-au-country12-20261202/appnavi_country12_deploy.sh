#!/bin/sh
# Reversible, hash-bound AppNavi bind deployment. Writes only below /rw_data.
set -eu
umask 077
export LC_ALL=C

VERSION=0.4.0
PROFILE=
STOCK_SHA=
CANDIDATE_SHA=
SIZE=
PROC=/proc
RW=/rw_data
APP=/app
MOUNT_CMD=mount
UMOUNT_CMD=umount
SHA_CMD=sha256sum
STAT_CMD=stat
EXPECT_UID=0

if [ "${APPNAVI_TEST_MODE:-0}" = 1 ]; then
    PROC=${APPNAVI_PROC:?}
    RW=${APPNAVI_RW:?}
    APP=${APPNAVI_APP:?}
    MOUNT_CMD=${APPNAVI_MOUNT:?}
    UMOUNT_CMD=${APPNAVI_UMOUNT:?}
    SHA_CMD=${APPNAVI_SHA256:?}
    STAT_CMD=${APPNAVI_STAT:?}
    EXPECT_UID=${APPNAVI_TEST_UID:-0}
fi

STAGE=$RW/appnavi-au-country12
TARGET=$APP/bin/AppNavi
RECEIPT=$STAGE/receipt
MOUNTINFO=$PROC/self/mountinfo
MOUNTS=$PROC/mounts

if [ "${APPNAVI_TEST_MODE:-0}" = 1 ] &&
    { [ "$PROC" = /proc ] || [ "$RW" = /rw_data ] || [ "$APP" = /app ]; }; then
    printf 'appnavi-country12: test mode requires isolated fake paths\n' >&2
    exit 78
fi

fail() { printf 'appnavi-country12: %s\n' "$1" >&2; exit 78; }
say() { printf '%s\n' "$1"; }

profile_stock_sha() {
    case $1 in
        eu-260128) printf '%s\n' 62d6e0b3119b99b3fe322ec3bbe03366e9f71ed40dc18b0323d2a9da0e7fa1a3 ;;
        au-260319) printf '%s\n' c3f604730b398f6b338684094d88e9842dda11d66662b253d00fe4fe046ff3c4 ;;
        *) return 1 ;;
    esac
}

profile_candidate_sha() {
    case $1 in
        eu-260128) printf '%s\n' 504e7bdd20a6f7c89d3821f089762bf3f2e10e98c80611d646cb8bf522fa90cf ;;
        au-260319) printf '%s\n' 7585c9bb092c2626a0af1fc3d4103876155829f7fcb3a8d2883b4ba4bf015181 ;;
        *) return 1 ;;
    esac
}

profile_size() {
    case $1 in
        eu-260128) printf '%s\n' 143718392 ;;
        au-260319) printf '%s\n' 143903376 ;;
        *) return 1 ;;
    esac
}

load_profile() {
    PROFILE=$1
    STOCK_SHA=$(profile_stock_sha "$PROFILE") || fail "unknown profile: $PROFILE"
    CANDIDATE_SHA=$(profile_candidate_sha "$PROFILE") ||
        fail "profile lacks a candidate pin: $PROFILE"
    SIZE=$(profile_size "$PROFILE") || fail "profile lacks a size pin: $PROFILE"
}

uid_now() {
    if [ "${APPNAVI_TEST_MODE:-0}" = 1 ]; then
        printf '%s\n' "${APPNAVI_TEST_UID:-0}"
    else
        id -u
    fi
}
sha_file() { "$SHA_CMD" "$1" | cut -d' ' -f1; }
meta() { "$STAT_CMD" -c "$1" "$2"; }

root_ro() {
    [ -f "$MOUNTS" ] || return 1
    while read -r source mount fstype options rest; do
        [ "$mount" = / ] || continue
        case ",$options," in *,ro,*) return 0 ;; esac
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
    pid1_ns || fail "run in PID1 mount namespace"
    wired_recovery || fail "wired recovery listener 10.42.0.1:22 unavailable"
}

recovery_gates() {
    [ "$(uid_now)" = "$EXPECT_UID" ] || fail "root required"
    pid1_ns || fail "run in PID1 mount namespace"
}

private_dir() {
    [ -d "$1" ] && [ ! -L "$1" ] || fail "unsafe directory: $1"
    [ "$(meta '%u' "$1")" = "$EXPECT_UID" ] || fail "directory owner mismatch"
    [ "$(meta '%a' "$1")" = 700 ] || fail "directory mode must be 700"
}

identify_stock() {
    [ -f "$1" ] && [ ! -L "$1" ] || fail "stock is not a regular file"
    observed_size=$(meta '%s' "$1")
    observed_sha=$(sha_file "$1")
    for candidate_profile in eu-260128 au-260319; do
        if [ "$observed_size" = "$(profile_size "$candidate_profile")" ] &&
            [ "$observed_sha" = "$(profile_stock_sha "$candidate_profile")" ]; then
            printf '%s\n' "$candidate_profile"
            return 0
        fi
    done
    fail "stock identity matches no pinned profile"
}

identify_candidate() {
    [ -f "$1" ] && [ ! -L "$1" ] || fail "candidate is not a regular file"
    observed_size=$(meta '%s' "$1")
    observed_sha=$(sha_file "$1")
    for candidate_profile in eu-260128 au-260319; do
        if [ "$observed_size" = "$(profile_size "$candidate_profile")" ] &&
            [ "$observed_sha" = "$(profile_candidate_sha "$candidate_profile")" ]; then
            printf '%s\n' "$candidate_profile"
            return 0
        fi
    done
    fail "candidate identity matches no pinned profile"
}

regular_stock() {
    [ -f "$1" ] && [ ! -L "$1" ] || fail "stock is not a regular file"
    [ -n "$PROFILE" ] && [ -n "$STOCK_SHA" ] || fail "stock profile is not loaded"
    [ "$(meta '%s' "$1")" = "$SIZE" ] || fail "stock size mismatch for $PROFILE"
    [ "$(sha_file "$1")" = "$STOCK_SHA" ] || fail "stock hash mismatch for $PROFILE"
}

regular_candidate() {
    [ -f "$1" ] && [ ! -L "$1" ] || fail "candidate is not a regular file"
    [ -n "$PROFILE" ] && [ -n "$CANDIDATE_SHA" ] || fail "candidate profile is not loaded"
    [ "$(meta '%s' "$1")" = "$SIZE" ] || fail "candidate size mismatch for $PROFILE"
    [ "$(sha_file "$1")" = "$CANDIDATE_SHA" ] || fail "candidate hash mismatch for $PROFILE"
}

boot_now() { cat "$PROC/sys/kernel/random/boot_id"; }

mount_count() {
    n=0
    [ -f "$MOUNTINFO" ] || { printf '0\n'; return 0; }
    while read -r _id _parent _majmin _root mount _opts _rest; do
        [ "$mount" = "$1" ] && n=$((n + 1))
    done <"$MOUNTINFO"
    printf '%s\n' "$n"
}

mount_id() {
    n=0
    found=
    [ -f "$MOUNTINFO" ] || return 1
    while read -r current _parent _majmin _root mount _opts _rest; do
        if [ "$mount" = "$1" ]; then n=$((n + 1)); found=$current; fi
    done <"$MOUNTINFO"
    [ "$n" = 1 ] || return 1
    printf '%s\n' "$found"
}

mount_is_ro() {
    [ -f "$MOUNTINFO" ] || return 1
    while read -r current _parent _majmin _root mount opts _rest; do
        if [ "$mount" = "$1" ] && [ "$current" = "$2" ]; then
            case ",$opts," in *,ro,*) return 0 ;; esac
        fi
    done <"$MOUNTINFO"
    return 1
}

bound_to_candidate() {
    [ "$(meta '%d:%i' "$TARGET")" = "$(meta '%d:%i' "$GDIR/appnavi/candidate")" ]
}

write_receipt() {
    tmp=$STAGE/.receipt.$$
    {
        printf 'version=%s\n' "$VERSION"
        printf 'state=%s\n' "$1"
        printf 'generation=%s\n' "${2:-}"
        printf 'boot=%s\n' "${3:-}"
        printf 'candidate=%s\n' "${4:-}"
        printf 'profile=%s\n' "${PROFILE:-}"
        printf 'stock=%s\n' "$STOCK_SHA"
        printf 'size=%s\n' "$SIZE"
        printf 'updated=%s\n' "$(date -u +%Y%m%dT%H%M%SZ)"
    } >"$tmp" || fail "receipt write failed"
    chmod 600 "$tmp"
    sync
    mv -f "$tmp" "$RECEIPT" || fail "receipt replace failed"
    sync
}

receipt_value() {
    [ -f "$RECEIPT" ] && [ ! -L "$RECEIPT" ] || return 1
    [ "$(meta '%u' "$RECEIPT")" = "$EXPECT_UID" ] || fail "unsafe receipt owner"
    [ "$(meta '%a' "$RECEIPT")" = 600 ] || fail "unsafe receipt mode"
    sed -n "s/^$1=//p" "$RECEIPT" | head -n 1
}

generation_dir() {
    case $1 in
        gen-*[!A-Za-z0-9_-]*|gen-*/*|gen-) fail "invalid generation" ;;
        gen-*) ;;
        *) fail "invalid generation" ;;
    esac
    printf '%s/%s\n' "$STAGE" "$1"
}

manifest_value() {
    key=$1
    count=$(sed -n "/^$key=/p" "$GDIR/manifest" | wc -l | tr -d '[:space:]') ||
        return 1
    [ "$count" = 1 ] || return 1
    sed -n "s/^$key=//p" "$GDIR/manifest"
}

load_generation() {
    GEN=$1
    ALLOW_STALE_BOOT=${2:-no}
    GDIR=$(generation_dir "$GEN")
    private_dir "$STAGE"
    private_dir "$GDIR"
    [ -f "$GDIR/.complete" ] && [ ! -L "$GDIR/.complete" ] || fail "incomplete generation"
    set -- $(cat "$GDIR/.complete")
    [ "${1:-}" = "$GEN" ] && [ -n "${2:-}" ] || fail "generation marker mismatch"
    [ "$(sha_file "$GDIR/manifest")" = "$2" ] || fail "manifest digest mismatch"
    MP=$(manifest_value profile) || fail "manifest profile key must appear exactly once"
    MS=$(manifest_value stock) || fail "manifest stock key must appear exactly once"
    MC=$(manifest_value candidate) || fail "manifest candidate key must appear exactly once"
    MZ=$(manifest_value size) || fail "manifest size key must appear exactly once"
    [ "$MS" = "$(profile_stock_sha "$MP" 2>/dev/null || true)" ] ||
        fail "manifest stock profile mismatch"
    [ "$MC" = "$(profile_candidate_sha "$MP" 2>/dev/null || true)" ] ||
        fail "manifest candidate profile mismatch"
    [ "$MZ" = "$(profile_size "$MP" 2>/dev/null || true)" ] ||
        fail "manifest size profile mismatch"
    load_profile "$MP"
    MB=$(sed -n 's/^boot=//p' "$GDIR/manifest")
    if [ "$MB" != "$(boot_now)" ] && [ "$ALLOW_STALE_BOOT" != yes ]; then
        fail "boot identity changed; stage again"
    fi
    [ "$MC" = "$CANDIDATE_SHA" ] || fail "manifest candidate pin mismatch"
}

journal_dir() {
    J=$GDIR/journal
    if [ ! -d "$J" ]; then mkdir -m 700 "$J"; fi
    private_dir "$J"
}

owned_mount() {
    [ -f "$J/appnavi.id" ] && [ ! -L "$J/appnavi.id" ] || return 1
    [ "$(mount_count "$TARGET")" = 1 ] || return 1
    [ "$(mount_id "$TARGET")" = "$(cat "$J/appnavi.id")" ] || return 1
    mount_is_ro "$TARGET" "$(cat "$J/appnavi.id")" || return 1
    bound_to_candidate || return 1
    [ "$(sha_file "$TARGET")" = "$CANDIDATE_SHA" ]
}

unmount_owned() {
    if [ "$(mount_count "$TARGET")" = 0 ]; then
        if [ -d "$J" ]; then rm -f "$J/appnavi.intent" "$J/appnavi.id"; fi
        return 0
    fi
    owned_mount || fail "foreign or drifted mount requires reconciliation"
    "$UMOUNT_CMD" "$TARGET" || fail "owned unmount failed"
    [ "$(mount_count "$TARGET")" = 0 ] || fail "mount remains after unmount"
    rm -f "$J/appnavi.intent" "$J/appnavi.id"
}

bind_candidate() {
    journal_dir
    {
        printf 'profile=%s\n' "$PROFILE"
        printf 'candidate=%s\n' "$MC"
    } >"$J/appnavi.intent"
    chmod 600 "$J/appnavi.intent"
    "$MOUNT_CMD" --bind "$GDIR/appnavi/candidate" "$TARGET" || fail "bind failed"
    [ "$(mount_count "$TARGET")" = 1 ] || fail "bind identity unavailable"
    mount_id "$TARGET" >"$J/appnavi.id" || fail "bind identity unavailable"
    chmod 600 "$J/appnavi.id"
    "$MOUNT_CMD" -o remount,bind,ro "$TARGET" || fail "read-only remount failed"
    owned_mount || fail "post-bind verification failed"
}

rollback_owned() {
    [ -n "${GDIR:-}" ] && [ -d "${J:-}" ] || return 0
    [ -f "$J/appnavi.intent" ] || return 0
    [ "$(mount_count "$TARGET")" = 1 ] || return 0
    if [ -f "$J/appnavi.id" ] &&
        [ "$(mount_id "$TARGET" 2>/dev/null || echo none)" != "$(cat "$J/appnavi.id")" ]; then
        return 0
    fi
    bound_to_candidate || return 0
    "$UMOUNT_CMD" "$TARGET" >/dev/null 2>&1 || return 1
    rm -f "$J/appnavi.intent" "$J/appnavi.id"
}

apply_mode() {
    TRAP_ACTIVE=1
    trap 'rc=$?; trap - 0 HUP INT TERM; if [ "${TRAP_ACTIVE:-0}" = 1 ]; then rollback_owned || true; write_receipt failed "${GEN:-}" "${MB:-}" "${MC:-}" || true; fi; exit "$rc"' 0
    trap 'exit 78' HUP INT TERM
}

copy_new() {
    source=$1
    destination=$2
    mode=$3
    expected=$4
    tmp=$destination.tmp.$$
    (set -C; cat "$source" >"$tmp") || fail "backup temporary exists or copy failed"
    chmod "$mode" "$tmp" || fail "backup mode failed"
    [ "$(meta '%s' "$tmp")" = "$SIZE" ] || fail "backup size mismatch"
    [ "$(sha_file "$tmp")" = "$expected" ] || fail "backup hash mismatch"
    sync
    ln "$tmp" "$destination" || fail "versioned backup already exists"
    rm -f "$tmp"
    sync
}

publish_text() {
    destination=$1
    mode=$2
    tmp=$destination.tmp.$$
    (set -C; cat >"$tmp") || fail "metadata temporary exists or write failed"
    chmod "$mode" "$tmp"
    sync
    ln "$tmp" "$destination" || fail "metadata already exists"
    rm -f "$tmp"
    sync
}

cmd_stage() {
    CANDIDATE=
    while [ $# -gt 0 ]; do
        case $1 in
            --candidate) [ $# -ge 2 ] || fail "--candidate requires a file"; CANDIDATE=$2; shift 2 ;;
            *) fail "unknown stage option: $1" ;;
        esac
    done
    [ -n "$CANDIDATE" ] || fail "stage requires --candidate"
    gates
    STOCK_PROFILE=$(identify_stock "$TARGET")
    CANDIDATE_PROFILE=$(identify_candidate "$CANDIDATE")
    [ "$STOCK_PROFILE" = "$CANDIDATE_PROFILE" ] ||
        fail "stock profile $STOCK_PROFILE does not match candidate profile $CANDIDATE_PROFILE"
    load_profile "$STOCK_PROFILE"
    regular_stock "$TARGET"
    [ "$(mount_count "$TARGET")" = 0 ] || fail "target mount must be disabled before stage"
    regular_candidate "$CANDIDATE"
    if [ ! -d "$STAGE" ]; then
        [ -d "$RW" ] && [ ! -L "$RW" ] || fail "rw_data unavailable"
        mkdir -m 700 "$STAGE"
    fi
    private_dir "$STAGE"
    GEN=gen-$(date -u +%Y%m%dT%H%M%SZ)-$$
    GDIR=$(generation_dir "$GEN")
    mkdir -m 700 "$GDIR"
    mkdir -m 700 "$GDIR/appnavi"
    copy_new "$TARGET" "$GDIR/appnavi/stock" 600 "$STOCK_SHA"
    copy_new "$CANDIDATE" "$GDIR/appnavi/candidate" 755 "$CANDIDATE_SHA"
    {
        printf 'version=%s\n' "$VERSION"
        printf 'generation=%s\n' "$GEN"
        printf 'profile=%s\n' "$PROFILE"
        printf 'boot=%s\n' "$(boot_now)"
        printf 'stock=%s\n' "$STOCK_SHA"
        printf 'candidate=%s\n' "$CANDIDATE_SHA"
        printf 'size=%s\n' "$SIZE"
        printf 'created=%s\n' "$(date -u +%Y%m%dT%H%M%SZ)"
    } | publish_text "$GDIR/manifest" 600
    printf '%s %s\n' "$GEN" "$(sha_file "$GDIR/manifest")" | publish_text "$GDIR/.complete" 600
    write_receipt staged "$GEN" "$(boot_now)" "$CANDIDATE_SHA"
    say "generation=$GEN"
    say "profile=$PROFILE"
    say "stock=$STOCK_SHA"
    say "candidate=$CANDIDATE_SHA"
}

cmd_apply() {
    [ $# -eq 2 ] && [ "$1" = --generation ] || fail "apply requires --generation GEN"
    gates
    load_generation "$2"
    regular_stock "$GDIR/appnavi/stock"
    regular_candidate "$GDIR/appnavi/candidate"
    if [ "$(mount_count "$TARGET")" -gt 0 ]; then
        J=$GDIR/journal
        owned_mount || fail "foreign mount requires reconciliation"
    else
        regular_stock "$TARGET"
    fi
    apply_mode
    J=$GDIR/journal
    write_receipt applying "$GEN" "$MB" "$MC"
    if ! owned_mount; then bind_candidate; fi
    write_receipt applied "$GEN" "$MB" "$MC"
    TRAP_ACTIVE=0
    trap - 0 HUP INT TERM
    say "state=applied generation=$GEN profile=$PROFILE"
    say "target=$TARGET candidate=$MC mount_ro=yes"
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
        say "profile=$(sed -n 's/^profile=//p' "$RECEIPT" | head -n 1)"
    else
        say "state=absent"
    fi
    if [ -e "$TARGET" ]; then
        say "visible_appnavi=$(sha_file "$TARGET" 2>/dev/null || echo unreadable)"
    else
        say "visible_appnavi=missing"
    fi
    say "mounts=$(mount_count "$TARGET")"
    GEN=$(sed -n 's/^generation=//p' "$RECEIPT" 2>/dev/null | head -n 1)
    case ${GEN:-} in *[!A-Za-z0-9_-]*|"") GEN= ;; esac
    if [ -n "$GEN" ] && [ -d "$STAGE/$GEN" ]; then
        GDIR=$STAGE/$GEN
        load_generation "$GEN" yes
        say "manifest_profile=$PROFILE"
        J=$GDIR/journal
        if [ "$(mount_count "$TARGET")" = 1 ] && owned_mount; then
            say "candidate_bound=yes"
        else
            say "candidate_bound=no"
        fi
    else
        say "candidate_bound=no"
    fi
}

cmd_disable() {
    REQUESTED=
    if [ $# -gt 0 ]; then
        [ "$1" = --generation ] && [ $# -eq 2 ] || fail "disable options"
        REQUESTED=$2
    fi
    recovery_gates
    [ -f "$RECEIPT" ] || {
        [ "$(mount_count "$TARGET")" = 0 ] || fail "mount without receipt requires reconciliation"
        say "state=absent"
        return 0
    }
    GEN=$(receipt_value generation)
    [ -n "$GEN" ] || fail "receipt generation missing"
    [ -z "$REQUESTED" ] || [ "$REQUESTED" = "$GEN" ] || fail "receipt generation mismatch"
    load_generation "$GEN" yes
    [ "$(receipt_value profile)" = "$PROFILE" ] ||
        fail "receipt profile does not match checked manifest"
    DISABLED_CANDIDATE=$MC
    J=$GDIR/journal
    if [ "$MB" != "$(boot_now)" ]; then
        [ "$(mount_count "$TARGET")" = 0 ] || fail "stale generation still has a mount"
        regular_stock "$TARGET"
        write_receipt disabled "$GEN" "$(boot_now)" "$DISABLED_CANDIDATE"
        say "state=disabled generation=$GEN profile=$PROFILE stale_mount_reconciled=yes"
        say "visible_appnavi=$STOCK_SHA"
        return 0
    fi
    unmount_owned
    regular_stock "$TARGET"
    write_receipt disabled "$GEN" "$(boot_now)" "$DISABLED_CANDIDATE"
    say "state=disabled generation=$GEN profile=$PROFILE"
    say "visible_appnavi=$STOCK_SHA"
}

cmd_restore() {
    cmd_disable "$@"
    [ -f "$RECEIPT" ] || { say "state=absent"; return 0; }
    GEN=$(receipt_value generation)
    GDIR=$(generation_dir "$GEN")
    regular_stock "$GDIR/appnavi/stock"
    regular_stock "$TARGET"
    write_receipt restored "$GEN" "$(boot_now)" "$(receipt_value candidate)"
    say "state=restored generation=$GEN profile=$PROFILE preimage=$GDIR/appnavi/stock"
}

usage() {
    cat >&2 <<'EOF'
usage:
  appnavi_country12_deploy.sh stage --candidate FILE
  appnavi_country12_deploy.sh apply --generation GEN
  appnavi_country12_deploy.sh status
  appnavi_country12_deploy.sh disable [--generation GEN]
  appnavi_country12_deploy.sh restore [--generation GEN]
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
    restore) cmd_restore "$@" ;;
    *) usage ;;
esac
