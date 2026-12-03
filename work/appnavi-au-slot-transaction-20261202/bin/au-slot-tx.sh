#!/bin/sh
#
# Gen5W Australian AppNavi A/B slot transaction.
# POSIX shell and BusyBox compatible. No active-slot writes are performed here.
#

LC_ALL=C
export LC_ALL
umask 022

SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd) || exit 1
BASE_DIR=$(CDPATH= cd "$SCRIPT_DIR/.." && pwd) || exit 1
VERSION_FILE="$BASE_DIR/VERSION"
if [ -r "$VERSION_FILE" ]; then
    VERSION=$(sed -n '1p' "$VERSION_FILE")
else
    VERSION=unknown
fi

STOCK_APPSHA=62d6e0b3119b99b3fe322ec3bbe03366e9f71ed40dc18b0323d2a9da0e7fa1a3
AU_APPSHA=c3f604730b398f6b338684094d88e9842dda11d66662b253d00fe4fe046ff3c4
MAP_ZIPSHA=f5414e71d4e81a4b6cd85d1d41eda5edcc0833e0743e7b1a29178bc93d576c1c
SPACE_MARGIN_BYTES=67108864
STOCK_POINTER=/navi2/Bin/AppNavi
AU_POINTER=/navi/Bin/AppNavi

ROOT=/
STATE=
ALLOW_NONROOT=0
NO_REMOUNT=0
ALLOW_TEST_INPUTS=0
CONFIRMED=0
MAP_ZIP=
APPNAVI_TAR=
MAP_INVENTORY="$BASE_DIR/inventory/au-map.tsv"
APPNAVI_INVENTORY="$BASE_DIR/inventory/au-appnavi.tsv"
PROC_MOUNTS=${AU_TX_PROC_MOUNTS:-/proc/mounts}

COMMAND=
MOUNTED_INACTIVE_RW=0
MOUNTED_UPDATE_RW=0
TXN_TMP=
CLEANUP_ENABLED=0
STATE_STATUS=unknown
SNAPSHOT_TMP=
SNAPSHOT_PATHS_TMP=
SNAPSHOT_FOUND_TMP=
HASH_TOOL=
HASH_USE_ALG=0

if command -v getfattr >/dev/null 2>&1; then
    SMACK_READ_AVAILABLE=1
else
    SMACK_READ_AVAILABLE=0
fi

printf 'au-slot-tx %s\n' "$VERSION"

usage() {
    cat <<'EOF'
Usage:
  au-slot-tx.sh [global options] status
  au-slot-tx.sh [global options] prepare --map-zip FILE --appnavi-tar FILE
  au-slot-tx.sh [global options] verify
  au-slot-tx.sh [global options] activate
  au-slot-tx.sh [global options] rollback
  au-slot-tx.sh [global options] recover-reclone --confirm

Global options:
  --root DIR             Fake or real root (default /)
  --state DIR            Persistent transaction state directory
  --allow-nonroot        Test-only ownership bypass
  --no-remount           Do not issue mount commands (fake-root tests)
  --allow-test-inputs    Test-only bypass of fixed vendor source hashes
  --map-inventory FILE   Normalized map inventory TSV
  --appnavi-inventory F  Normalized AppNavi inventory TSV
  --help                 Show this help

The default invocation only prints this help. prepare never changes the active
slot, pointer, services, vehicle state, or reboot state. activate changes only
/update/activeNaviPath after complete verification. rollback restores its exact
captured pointer bytes. recover-reclone is a separate, confirmed recovery action.
EOF
}

die() {
    printf 'ERROR: %s\n' "$*" >&2
    exit 1
}

note() {
    printf '%s\n' "$*"
}

# Info-ZIP exposes a CRC test mode, but the stock Gen5W BusyBox 1.23.2 unzip
# only supports -l/-n/-o/-p/-q.  Capability detection must use help text rather
# than probing the real archive: the target applet reports unsupported options
# only after invocation, and its -p mode returns success for corrupt/truncated
# inputs.  Production source integrity remains fail-closed through the exact
# MAP_ZIPSHA check above, followed by the exact member list and installed-file
# verification.
unzip_has_test_mode() {
    unzip_help=$(unzip -h 2>&1 || :)
    printf '%s\n' "$unzip_help" |
        grep -E '(^|[[:space:]])-t([[:space:],]|$)' >/dev/null 2>&1
}

is_uint() {
    case "$1" in
        ''|*[!0-9]*) return 1 ;;
        *) return 0 ;;
    esac
}

safe_rel() {
    case "$1" in
        ''|/*|..|../*|*/..|*/../*|*/./*|./*) return 1 ;;
    esac
    case "$1" in
        *'
'*) return 1 ;;
    esac
    return 0
}

state_default() {
    printf '%s/rw_data/appnavi-au-slot-transaction' "${ROOT%/}"
}

set_paths() {
    ROOT_PREFIX=${ROOT%/}
    UPDATE_DIR="$ROOT_PREFIX/update"
    POINTER_FILE="$UPDATE_DIR/activeNaviPath"
    ACTIVE_SLOT="$ROOT_PREFIX/navi2"
    INACTIVE_SLOT="$ROOT_PREFIX/navi"
    if [ -z "$STATE" ]; then
        STATE=$(state_default)
    fi
}

validate_state_location() {
    case "$STATE" in
        ''|/|"$ACTIVE_SLOT"|"$ACTIVE_SLOT"/*|"$INACTIVE_SLOT"|"$INACTIVE_SLOT"/*|"$UPDATE_DIR"|"$UPDATE_DIR"/*)
            die "state directory cannot be /, the active slot, inactive slot or /update"
            ;;
    esac
}

select_sha256_tool() {
    [ -z "$HASH_TOOL" ] || return 0
    if command -v sha256sum >/dev/null 2>&1; then
        HASH_TOOL=sha256sum
        HASH_USE_ALG=0
    elif command -v shasum >/dev/null 2>&1; then
        HASH_TOOL=shasum
        HASH_USE_ALG=1
    else
        return 1
    fi
}

sha256_file() {
    select_sha256_tool || return 1
    if [ "$HASH_USE_ALG" = 1 ]; then
        _hash_raw=$("$HASH_TOOL" -a 256 "$1") || return 1
    else
        _hash_raw=$("$HASH_TOOL" "$1") || return 1
    fi
    printf '%s\n' "${_hash_raw%% *}"
}

sha256_text() {
    select_sha256_tool || return 1
    if [ "$HASH_USE_ALG" = 1 ]; then
        _hash_raw=$(printf '%s' "$1" | "$HASH_TOOL" -a 256) || return 1
    else
        _hash_raw=$(printf '%s' "$1" | "$HASH_TOOL") || return 1
    fi
    printf '%s\n' "${_hash_raw%% *}"
}

file_size() {
    wc -c <"$1" | tr -d ' '
}

stat_fields() {
    # Prints: mode<TAB>uid<TAB>gid
    if _stat_fields=$(stat -c '%a	%u	%g' "$1" 2>/dev/null); then
        printf '%s\n' "$_stat_fields"
        return 0
    fi
    mode=$(stat -f '%Lp' "$1" 2>/dev/null) || return 1
    uid=$(stat -f '%u' "$1" 2>/dev/null) || return 1
    gid=$(stat -f '%g' "$1" 2>/dev/null) || return 1
    printf '%s\t%s\t%s\n' "$mode" "$uid" "$gid"
}

snapshot_fields() {
    # Prints: mode<TAB>uid<TAB>gid<TAB>size. One stat process on stock Linux.
    if _snapshot_fields=$(stat -c '%a	%u	%g	%s' "$1" 2>/dev/null); then
        printf '%s\n' "$_snapshot_fields"
        return 0
    fi
    mode=$(stat -f '%Lp' "$1" 2>/dev/null) || return 1
    uid=$(stat -f '%u' "$1" 2>/dev/null) || return 1
    gid=$(stat -f '%g' "$1" 2>/dev/null) || return 1
    size=$(stat -f '%z' "$1" 2>/dev/null) || return 1
    printf '%s\t%s\t%s\t%s\n' "$mode" "$uid" "$gid" "$size"
}

get_smack() {
    if [ "$SMACK_READ_AVAILABLE" = 1 ]; then
        label=$(getfattr --only-values -n security.SMACK64 "$1" 2>/dev/null) || label=
        if [ -n "$label" ]; then
            printf '%s\n' "$label"
        else
            printf '%s\n' -
        fi
    else
        printf '%s\n' -
    fi
}

set_smack() {
    label=$1
    path=$2
    [ "$label" = - ] && return 0
    [ "$SMACK_READ_AVAILABLE" = 1 ] || return 1
    # A destination that already carries the exact stock label needs no write.
    # This also avoids an otherwise spurious EPERM from a no-op setfattr.
    current_smack=$(get_smack "$path")
    [ "$current_smack" = "$label" ] && return 0
    command -v setfattr >/dev/null 2>&1 || return 1
    setfattr -n security.SMACK64 -v "$label" "$path" || return 1
    [ "$(get_smack "$path")" = "$label" ] || return 1
}

require_root_for_write() {
    uid=$(id -u 2>/dev/null) || uid=1
    if [ "$uid" != 0 ] && [ "$ALLOW_NONROOT" != 1 ]; then
        die "prepare/activate/rollback/recovery require uid 0"
    fi
}

set_paths
validate_state_location

while [ $# -gt 0 ]; do
    case "$1" in
        --root)
            [ $# -ge 2 ] || die "--root needs a value"
            ROOT=$2
            shift 2
            ;;
        --state)
            [ $# -ge 2 ] || die "--state needs a value"
            STATE=$2
            shift 2
            ;;
        --map-inventory)
            [ $# -ge 2 ] || die "--map-inventory needs a value"
            MAP_INVENTORY=$2
            shift 2
            ;;
        --appnavi-inventory)
            [ $# -ge 2 ] || die "--appnavi-inventory needs a value"
            APPNAVI_INVENTORY=$2
            shift 2
            ;;
        --allow-nonroot)
            ALLOW_NONROOT=1
            shift
            ;;
        --no-remount)
            NO_REMOUNT=1
            shift
            ;;
        --allow-test-inputs)
            ALLOW_TEST_INPUTS=1
            shift
            ;;
        --help|-h)
            COMMAND=help
            shift
            ;;
        prepare)
            COMMAND=prepare
            shift
            while [ $# -gt 0 ]; do
                case "$1" in
                    --map-zip)
                        [ $# -ge 2 ] || die "--map-zip needs a value"
                        MAP_ZIP=$2
                        shift 2
                        ;;
                    --appnavi-tar)
                        [ $# -ge 2 ] || die "--appnavi-tar needs a value"
                        APPNAVI_TAR=$2
                        shift 2
                        ;;
                    *)
                        die "unknown prepare option: $1"
                        ;;
                esac
            done
            ;;
        activate|rollback)
            [ "$COMMAND" = "" ] || die "multiple commands supplied"
            COMMAND=$1
            shift
            [ $# -eq 0 ] || die "$COMMAND takes no positional options"
            ;;
        recover-reclone)
            [ "$COMMAND" = "" ] || die "multiple commands supplied"
            COMMAND=$1
            shift
            while [ $# -gt 0 ]; do
                case "$1" in
                    --confirm)
                        CONFIRMED=1
                        shift
                        ;;
                    *)
                        die "unknown recover-reclone option: $1"
                        ;;
                esac
            done
            ;;
        status|verify)
            [ "$COMMAND" = "" ] || die "multiple commands supplied"
            COMMAND=$1
            shift
            [ $# -eq 0 ] || die "$COMMAND takes no positional options"
            ;;
        *)
            die "unknown command or option: $1"
            ;;
    esac
done

set_paths
validate_state_location

pointer_value() {
    [ -f "$POINTER_FILE" ] || return 1
    cat "$POINTER_FILE"
}

require_pointer() {
    want=$1
    got=$(pointer_value 2>/dev/null) || die "active pointer file is missing"
    [ "$got" = "$want" ] || die "active pointer is '$got', expected '$want'"
}

mount_is_ro() {
    path=$1
    [ -r "$PROC_MOUNTS" ] || return 1
    options=
    while IFS=' ' read -r _device mount_path _type mount_options _rest; do
        [ "$mount_path" = "$path" ] || continue
        options=$mount_options
        break
    done <"$PROC_MOUNTS"
    [ -n "$options" ] || return 1
    case ",$options," in
        *,ro,*) return 0 ;;
        *) return 1 ;;
    esac
}

mount_is_rw() {
    path=$1
    [ -r "$PROC_MOUNTS" ] || return 1
    options=
    while IFS=' ' read -r _device mount_path _type mount_options _rest; do
        [ "$mount_path" = "$path" ] || continue
        options=$mount_options
        break
    done <"$PROC_MOUNTS"
    [ -n "$options" ] || return 1
    case ",$options," in
        *,rw,*) return 0 ;;
        *) return 1 ;;
    esac
}

remount_inactive_rw() {
    [ "$MOUNTED_INACTIVE_RW" = 0 ] || return 0
    if [ "$NO_REMOUNT" = 1 ]; then
        MOUNTED_INACTIVE_RW=1
        return 0
    fi
    mount -o remount,rw "$INACTIVE_SLOT" || return 1
    MOUNTED_INACTIVE_RW=1
}

remount_inactive_ro() {
    [ "$MOUNTED_INACTIVE_RW" = 1 ] || return 0
    sync
    if [ "$NO_REMOUNT" != 1 ]; then
        mount -o remount,ro "$INACTIVE_SLOT" || return 1
    fi
    MOUNTED_INACTIVE_RW=0
}

remount_update_rw() {
    [ "$MOUNTED_UPDATE_RW" = 0 ] || return 0
    if [ "$NO_REMOUNT" = 1 ]; then
        MOUNTED_UPDATE_RW=1
        return 0
    fi
    # /update is read-write in the stock captured mount table. Preserve that
    # baseline rather than remounting it read-only after a pointer operation.
    if mount_is_rw "$UPDATE_DIR"; then
        return 0
    fi
    mount_is_ro "$UPDATE_DIR" || return 1
    mount -o remount,rw "$UPDATE_DIR" || return 1
    MOUNTED_UPDATE_RW=1
}

remount_update_ro() {
    [ "$MOUNTED_UPDATE_RW" = 1 ] || return 0
    sync
    if [ "$NO_REMOUNT" != 1 ]; then
        mount -o remount,ro "$UPDATE_DIR" || return 1
    fi
    MOUNTED_UPDATE_RW=0
}

snapshot_cleanup() {
    [ -z "$SNAPSHOT_TMP" ] || rm -f "$SNAPSHOT_TMP"
    [ -z "$SNAPSHOT_PATHS_TMP" ] || rm -f "$SNAPSHOT_PATHS_TMP"
    [ -z "$SNAPSHOT_FOUND_TMP" ] || rm -f "$SNAPSHOT_FOUND_TMP"
    SNAPSHOT_TMP=
    SNAPSHOT_PATHS_TMP=
    SNAPSHOT_FOUND_TMP=
}

snapshot_append_row() {
    snapshot_row_count=$((snapshot_row_count + 1))
    # Test-only fault injection for the append failure boundary.
    if [ -n "${AU_TX_SNAPSHOT_FAIL_ROW:-}" ] &&
        [ "$snapshot_row_count" = "$AU_TX_SNAPSHOT_FAIL_ROW" ]; then
        printf 'ERROR: injected snapshot row write failure at row %s\n' \
            "$snapshot_row_count" >&2
        return 1
    fi
    printf "$@" >>"$SNAPSHOT_TMP"
}

on_exit() {
    rc=$?
    snapshot_cleanup
    if ! remount_update_ro; then
        printf 'ERROR: failed to restore /update mount mode\n' >&2
    fi
    if [ "$CLEANUP_ENABLED" = 1 ]; then
        if [ -n "$TXN_TMP" ] && [ -d "$TXN_TMP" ]; then
            rm -rf "$TXN_TMP"
        fi
        if ! remount_inactive_ro; then
            printf 'ERROR: failed to remount inactive slot read-only\n' >&2
        fi
        if [ -d "$STATE" ]; then
            printf 'FAILED\n' >"$STATE/status"
            printf '%s\n' "$rc" >"$STATE/exit-status"
        fi
    fi
    exit "$rc"
}

trap on_exit EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

snapshot_tree() {
    root=$1
    output=$2
    snapshot_row_count=0
    SNAPSHOT_TMP="$output.tmp.$$"
    SNAPSHOT_PATHS_TMP="$output.tmp.$$.paths"
    SNAPSHOT_FOUND_TMP="$output.tmp.$$.found"
    : >"$SNAPSHOT_TMP" || {
        snapshot_cleanup
        return 1
    }
    if [ ! -d "$root" ]; then
        if ! mv "$SNAPSHOT_TMP" "$output"; then
            snapshot_cleanup
            return 1
        fi
        SNAPSHOT_TMP=
        SNAPSHOT_PATHS_TMP=
        SNAPSHOT_FOUND_TMP=
        return 0
    fi
    if ! find "$root" -type d -o -type f -o -type l >"$SNAPSHOT_FOUND_TMP"; then
        snapshot_cleanup
        return 1
    fi
    if ! sort "$SNAPSHOT_FOUND_TMP" >"$SNAPSHOT_PATHS_TMP"; then
        snapshot_cleanup
        return 1
    fi
    rm -f "$SNAPSHOT_FOUND_TMP"
    SNAPSHOT_FOUND_TMP=
    while IFS= read -r path; do
        rel=${path#"$root"/}
        [ "$path" = "$root" ] && rel=.
        fields=$(snapshot_fields "$path") || {
            snapshot_cleanup
            return 1
        }
        mode=${fields%%	*}
        rest=${fields#*	}
        uid=${rest%%	*}
        rest=${rest#*	}
        gid=${rest%%	*}
        size=${rest#*	}
        smack=$(get_smack "$path")
        if [ -L "$path" ]; then
            target=$(readlink "$path") || {
                snapshot_cleanup
                return 1
            }
            target_hash=$(sha256_text "$target") || {
                snapshot_cleanup
                return 1
            }
            snapshot_append_row 'l\t%s\t%s\t%s\t0\t%s\t%s\t%s\n' \
                "$mode" "$uid" "$gid" "$target_hash" "$smack" "$rel" || {
                snapshot_cleanup
                return 1
            }
        elif [ -d "$path" ]; then
            snapshot_append_row 'd\t%s\t%s\t%s\t0\t-\t%s\t%s\n' \
                "$mode" "$uid" "$gid" "$smack" "$rel" || {
                snapshot_cleanup
                return 1
            }
        else
            hash=$(sha256_file "$path") || {
                snapshot_cleanup
                return 1
            }
            snapshot_append_row 'f\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
                "$mode" "$uid" "$gid" "$size" "$hash" "$smack" "$rel" || {
                snapshot_cleanup
                return 1
            }
        fi
    done <"$SNAPSHOT_PATHS_TMP"
    rm -f "$SNAPSHOT_PATHS_TMP"
    SNAPSHOT_PATHS_TMP=
    if ! mv "$SNAPSHOT_TMP" "$output"; then
        snapshot_cleanup
        return 1
    fi
    SNAPSHOT_TMP=
    return 0
}

normalize_inventory() {
    input=$1
    output=$2
    kind=$3
    [ -r "$input" ] || die "inventory is not readable: $input"
    awk -F '\t' '
        BEGIN { kind=ARGV[1]; ARGV[1]=""; bad=0; count=0 }
        /^[[:space:]]*$/ { next }
        {
            count++
            p=$1
            if (p == "" || p ~ /^\// || p ~ /(^|\/)\.\.(\/|$)/ || p ~ /^\.\//) {
                printf "ERROR: unsafe inventory path: %s\n", p > "/dev/stderr"; bad=1; next
            }
            if (kind == "map") {
                if (NF != 4 || $2 !~ /^[0-9]+$/ || length($3) != 8 || $3 !~ /^[0-9a-fA-F]+$/ || $4 !~ /^[0-9]+$/) {
                    printf "ERROR: malformed map inventory row: %s\n", p > "/dev/stderr"; bad=1; next
                }
                print p "\t" $2 "\t" tolower($3) "\t" $4
            } else {
                if (NF != 3 || $2 !~ /^[0-9]+$/ || length($3) != 64 || $3 !~ /^[0-9a-fA-F]+$/) {
                    printf "ERROR: malformed AppNavi inventory row: %s\n", p > "/dev/stderr"; bad=1; next
                }
                print p "\t" $2 "\t" tolower($3)
            }
        }
        END {
            if (count == 0) {
                print "ERROR: inventory is empty" > "/dev/stderr"; bad=1
            }
            exit bad
        }
    ' "$kind" "$input" >"$output" || return 1
    dups=$(cut -f1 "$output" | sort | uniq -d)
    [ -z "$dups" ] || {
        printf 'ERROR: duplicate inventory paths:\n%s\n' "$dups" >&2
        return 1
    }
}

list_zip_members() {
    archive=$1
    if unzip -Z1 "$archive" 2>/dev/null; then
        return 0
    fi
    # BusyBox 1.23 unzip has no -Z1. Its -l output retains the complete member
    # name after the length/date/time columns, including embedded spaces.
    unzip -l "$archive" | awk '
        BEGIN { in_list=0; closed=0; count=0; bad=0 }
        /^[[:space:]-]+$/ {
            if (!in_list) { in_list=1; next }
            closed=1
            exit
        }
        in_list {
            line=$0
            prefix="^[[:space:]]*[0-9]+[[:space:]]+[^[:space:]]+[[:space:]]+[^[:space:]]+[[:space:]]+"
            if (line !~ prefix) { bad=1; next }
            sub(prefix, "", line)
            if (line == "") { bad=1; next }
            print line
            count++
        }
        END { if (!closed || count == 0 || bad) exit 1 }
    '
}

compare_archive_list() {
    archive_type=$1
    archive=$2
    inventory=$3
    output=$4
    if [ "$archive_type" = map ]; then
        raw="$output.raw.$$"
        if ! list_zip_members "$archive" >"$raw"; then
            rm -f "$raw"
            return 1
        fi
        sed 's#^\./##' "$raw" | sort >"$output" || {
            rm -f "$raw"
            return 1
        }
        rm -f "$raw"
    else
        tar -tf "$archive" | sed 's#^\./##' | awk 'substr($0,length($0),1)!="/"' | sort >"$output"
    fi
    cut -f1 "$inventory" | sort >"$output.expected"
    if ! cmp -s "$output.expected" "$output"; then
        printf 'ERROR: %s archive inventory differs from expected list\n' "$archive_type" >&2
        diff -u "$output.expected" "$output" 2>/dev/null || diff "$output.expected" "$output" >&2
        return 1
    fi
}

verify_source_archives() {
    require_root_for_write
    [ -r "$MAP_ZIP" ] || die "map ZIP is not readable: $MAP_ZIP"
    [ -r "$APPNAVI_TAR" ] || die "AppNavi tar is not readable: $APPNAVI_TAR"
    normalize_inventory "$MAP_INVENTORY" "$STATE/map.inventory" map || die "map inventory rejected"
    normalize_inventory "$APPNAVI_INVENTORY" "$STATE/appnavi.inventory" appnavi || die "AppNavi inventory rejected"

    mapsha=$(sha256_file "$MAP_ZIP") || die "cannot hash map ZIP"
    if [ "$ALLOW_TEST_INPUTS" != 1 ] && [ "$mapsha" != "$MAP_ZIPSHA" ]; then
        die "map ZIP SHA256 mismatch: $mapsha"
    fi

    compare_archive_list map "$MAP_ZIP" "$STATE/map.inventory" "$STATE/map.actual.list" ||
        die "map archive is not the confirmed AU inventory"
    compare_archive_list appnavi "$APPNAVI_TAR" "$STATE/appnavi.inventory" "$STATE/appnavi.actual.list" ||
        die "AppNavi archive is not the confirmed AU inventory"
    tar -tf "$APPNAVI_TAR" | sed 's#^\./##' |
        awk '
            substr($0,length($0),1)=="/" {
                p=substr($0,1,length($0)-1)
                if (p=="" || p ~ /^\// || p ~ /(^|\/)\.\.(\/|$)/) {
                    print "ERROR: unsafe AppNavi directory: " $0 > "/dev/stderr"
                    bad=1
                    next
                }
                print p
            }
            END { exit bad }
        ' | sort -u >"$STATE/appnavi.directories" ||
        die "AppNavi directory inventory is unsafe"
    if unzip_has_test_mode; then
        unzip -t "$MAP_ZIP" >/dev/null || die "map ZIP CRC test failed"
    else
        note "NOTICE: unzip has no -t mode; fixed map ZIP SHA256 and exact member verification remain mandatory"
    fi

    inspect="$STATE/inspect.$$"
    while IFS='	' read -r rel size hash; do
        tar -xOf "$APPNAVI_TAR" "$rel" >"$inspect" || return 1
        [ "$(file_size "$inspect")" = "$size" ] || {
            printf 'ERROR: AppNavi member size mismatch: %s\n' "$rel" >&2
            return 1
        }
        [ "$(sha256_file "$inspect")" = "$hash" ] || {
            printf 'ERROR: AppNavi member hash mismatch: %s\n' "$rel" >&2
            return 1
        }
    done <"$STATE/appnavi.inventory"
    rm -f "$inspect"

    tar -xOf "$APPNAVI_TAR" Bin/AppNavi >"$STATE/inspect-appnavi" || die "cannot extract AU AppNavi"
    appsha=$(sha256_file "$STATE/inspect-appnavi") || die "cannot hash AU AppNavi"
    if [ "$ALLOW_TEST_INPUTS" != 1 ] && [ "$appsha" != "$AU_APPSHA" ]; then
        die "AU AppNavi SHA256 mismatch: $appsha"
    fi
    rm -f "$STATE/inspect-appnavi"
    printf '%s\n' "$mapsha" >"$STATE/map-zip.sha256"
    printf '%s\n' "$appsha" >"$STATE/appnavi-executable.sha256"
}

check_foreign_state() {
    if [ -e "$STATE/status" ] || [ -e "$STATE/transaction.env" ] || [ -e "$STATE/prepare.lock" ]; then
        die "transaction state already exists in $STATE; refusing to overwrite it"
    fi
}

require_active_stock_state() {
    require_pointer "$STOCK_POINTER"
    [ -f "$ACTIVE_SLOT/Bin/AppNavi" ] || die "active stock AppNavi is missing"
    active_sha=$(sha256_file "$ACTIVE_SLOT/Bin/AppNavi") || die "cannot hash active AppNavi"
    if [ "$ALLOW_TEST_INPUTS" != 1 ]; then
        [ "$active_sha" = "$STOCK_APPSHA" ] || die "active slot AppNavi hash is foreign: $active_sha"
    fi
    if [ "$NO_REMOUNT" != 1 ]; then
        mount_is_ro "$ACTIVE_SLOT" || die "active slot is not mounted read-only"
    fi
}

require_both_stock_state() {
    require_active_stock_state
    if [ "$NO_REMOUNT" != 1 ]; then
        mount_is_ro "$INACTIVE_SLOT" || die "inactive slot is not mounted read-only"
    fi
    [ -f "$INACTIVE_SLOT/Bin/AppNavi" ] || die "inactive stock AppNavi is missing"
    inactive_sha=$(sha256_file "$INACTIVE_SLOT/Bin/AppNavi") || die "cannot hash inactive AppNavi"
    if [ "$ALLOW_TEST_INPUTS" = 1 ]; then
        [ "$inactive_sha" = "$active_sha" ] || die "fixture slots do not contain the same stock AppNavi"
    else
        [ "$inactive_sha" = "$STOCK_APPSHA" ] || die "inactive slot AppNavi hash is foreign: $inactive_sha"
    fi
}

metadata_analog() {
    rel=$1
    cur=$rel
    while :; do
        candidate="$ACTIVE_SLOT/$cur"
        if [ -e "$candidate" ]; then
            stat_fields "$candidate" || return 1
            get_smack "$candidate"
            return 0
        fi
        case "$cur" in
            */*) cur=${cur%/*} ;;
            *) cur= ;;
        esac
        [ -n "$cur" ] || break
    done
    stat_fields "$ACTIVE_SLOT" || return 1
    get_smack "$ACTIVE_SLOT"
}

apply_metadata() {
    path=$1
    mode=$2
    uid=$3
    gid=$4
    smack=$5
    chmod "$mode" "$path" || return 1
    cur=$(stat_fields "$path") || return 1
    cur_uid=${cur#*	}
    cur_uid=${cur_uid%%	*}
    cur_gid=${cur##*	}
    if [ "$cur_uid" != "$uid" ] || [ "$cur_gid" != "$gid" ]; then
        chown "$uid:$gid" "$path" || return 1
    fi
    set_smack "$smack" "$path" || return 1
    fields=$(stat_fields "$path") || return 1
    [ "${fields%%	*}" = "$mode" ] || return 1
}

ensure_dir_for_rel() {
    rel=$1
    apply=${2:-0}
    dest="$INACTIVE_SLOT/$rel"
    if [ -e "$dest" ]; then
        [ -d "$dest" ] || die "payload parent is not a directory: $rel"
    else
        parent=${rel%/*}
        if [ "$parent" != "$rel" ]; then
            saved_rel=$rel
            saved_apply=$apply
            saved_dest=$dest
            ensure_dir_for_rel "$parent" 0
            rel=$saved_rel
            apply=$saved_apply
            dest=$saved_dest
        fi
        mkdir "$dest" || die "cannot create directory: $rel"
    fi
    if [ "$apply" = 0 ]; then
        return 0
    fi
    meta=$(metadata_analog "$rel") || die "cannot read stock directory metadata: $rel"
    mode=$(printf '%s\n' "$meta" | sed -n '1p' | cut -f1)
    uid=$(printf '%s\n' "$meta" | sed -n '1p' | cut -f2)
    gid=$(printf '%s\n' "$meta" | sed -n '1p' | cut -f3)
    smack=$(printf '%s\n' "$meta" | sed -n '2p')
    apply_metadata "$dest" "$mode" "$uid" "$gid" "$smack" ||
        die "cannot apply stock directory metadata: $rel"
    printf '%s/\td\t%s\t%s\t%s\t0\t-\t%s\n' "$rel" "$mode" "$uid" "$gid" "$smack" >>"$STATE/installed.tsv"
}

install_payload_file() {
    rel=$1
    expected_size=$2
    expected_hash=$3
    archive_type=$4
    archive=$5
    seq=$6
    case "$rel" in
        */) die "file inventory contains directory path: $rel" ;;
    esac
    parent=${rel%/*}
    if [ "$parent" != "$rel" ]; then
        file_rel=$rel
        ensure_dir_for_rel "$parent" 0
        rel=$file_rel
    fi
    dest="$INACTIVE_SLOT/$rel"
    [ -d "$dest" ] && die "payload file path is a directory: $rel"
    tmp="$TXN_TMP/payload.$seq"
    if [ "$archive_type" = map ]; then
        unzip -p "$archive" "$rel" >"$tmp" || die "map extraction failed: $rel"
    else
        tar -xOf "$archive" "$rel" >"$tmp" || die "AppNavi extraction failed: $rel"
    fi
    [ "$(file_size "$tmp")" = "$expected_size" ] || die "extracted size mismatch: $rel"
    if [ -n "$expected_hash" ]; then
        [ "$(sha256_file "$tmp")" = "$expected_hash" ] || die "extracted hash mismatch: $rel"
    fi
    installed_hash=$(sha256_file "$tmp") || die "cannot hash extracted file: $rel"
    meta=$(metadata_analog "$rel") || die "cannot read stock file metadata: $rel"
    if [ -f "$ACTIVE_SLOT/$rel" ]; then
        mode=$(printf '%s\n' "$meta" | sed -n '1p' | cut -f1)
    else
        # New AU-only files inherit ownership/SMACK from the nearest stock
        # directory but use the normal non-executable file mode.
        mode=644
    fi
    uid=$(printf '%s\n' "$meta" | sed -n '1p' | cut -f2)
    gid=$(printf '%s\n' "$meta" | sed -n '1p' | cut -f3)
    smack=$(printf '%s\n' "$meta" | sed -n '2p')
    apply_metadata "$tmp" "$mode" "$uid" "$gid" "$smack" ||
        die "cannot apply stock metadata to: $rel"
    mv -f "$tmp" "$dest" || die "cannot atomically install: $rel"
    printf '%s\tf\t%s\t%s\t%s\t%s\t%s\t%s\n' \
        "$rel" "$mode" "$uid" "$gid" "$expected_size" "$installed_hash" "$smack" >>"$STATE/installed.tsv"
}

required_extra_bytes() {
    deltas="$STATE/space-deltas.txt"
    : >"$deltas"
    while IFS='	' read -r rel size _hash _method; do
        case "$rel" in
            */) continue ;;
        esac
        dest="$INACTIVE_SLOT/$rel"
        cur=0
        if [ -f "$dest" ]; then
            cur=$(file_size "$dest") || return 1
        fi
        if [ "$size" -gt "$cur" ]; then
            printf '%s\n' "$((size - cur))" >>"$deltas"
        fi
    done <"$STATE/map.inventory"
    while IFS='	' read -r rel size _hash; do
        dest="$INACTIVE_SLOT/$rel"
        cur=0
        if [ -f "$dest" ]; then
            cur=$(file_size "$dest") || return 1
        fi
        if [ "$size" -gt "$cur" ]; then
            printf '%s\n' "$((size - cur))" >>"$deltas"
        fi
    done <"$STATE/appnavi.inventory"
    awk '{total += $1} END {printf "%.0f\n", total}' "$deltas"
}

free_bytes() {
    df -Pk "$INACTIVE_SLOT" | awk 'NR==2 {printf "%.0f\n", $4 * 1024}'
}

list_prune_candidates() {
    output=$1
    : >"$output"
    for base in "$INACTIVE_SLOT/DATA/NATION" "$INACTIVE_SLOT/Bin/Config/PRM6"; do
        [ -d "$base" ] || continue
        find "$base" -mindepth 1 -maxdepth 1 -type d | while IFS= read -r dir; do
            name=$(basename "$dir")
            case "$name" in
                [A-Z][A-Z][A-Z]) ;;
                *) continue ;;
            esac
            [ "$name" = AUS ] && continue
            [ "$base" = "$INACTIVE_SLOT/Bin/Config/PRM6" ] && [ "$name" = ISR ] && continue
            kb=$(du -sk "$dir" 2>/dev/null | awk '{print $1}')
            is_uint "$kb" || kb=0
            bytes=$((kb * 1024))
            printf '%s\t%s\n' "$bytes" "$dir"
        done
    done | sort -nr >"$output"
}

prepare_space() {
    required=$(required_extra_bytes) || die "cannot calculate required space"
    available=$(free_bytes) || die "cannot read free space"
    is_uint "$required" || die "required-space calculation is not numeric"
    is_uint "$available" || die "available-space calculation is not numeric"
    shortfall=$((required + SPACE_MARGIN_BYTES - available))
    [ "$shortfall" -gt 0 ] || shortfall=0
    printf 'required_extra=%s available=%s shortfall=%s\n' "$required" "$available" "$shortfall"
    list_prune_candidates "$STATE/prune-candidates.tsv"
    if [ "$shortfall" -gt 0 ]; then
        reclaim=$(awk '{s += $1} END {printf "%.0f\n", s}' "$STATE/prune-candidates.tsv")
        is_uint "$reclaim" || die "reclaim calculation is not numeric"
        [ "$reclaim" -ge "$shortfall" ] ||
            die "insufficient regional data can be reclaimed: need $shortfall, have $reclaim"
    fi
    : >"$STATE/prune-plan.tsv"
    reclaimed=0
    while IFS='	' read -r bytes dir; do
        [ "$reclaimed" -lt "$shortfall" ] || break
        is_uint "$bytes" || die "prune candidate size is not numeric"
        [ -n "$dir" ] || die "prune candidate path is empty"
        printf '%s\t%s\n' "$bytes" "$dir" >>"$STATE/prune-plan.tsv"
        reclaimed=$((reclaimed + bytes))
    done <"$STATE/prune-candidates.tsv"
}

apply_prune_plan() {
    while IFS='	' read -r _bytes dir; do
        [ -n "$dir" ] || continue
        case "$dir" in
            "$INACTIVE_SLOT"/DATA/NATION/*|"$INACTIVE_SLOT"/Bin/Config/PRM6/*) ;;
            *) die "internal error: unsafe prune path: $dir" ;;
        esac
        rm -rf "$dir" || die "cannot remove regional data: $dir"
        printf '%s\n' "$dir" >>"$STATE/pruned.tsv"
    done <"$STATE/prune-plan.tsv"
}

extract_payloads() {
    : >"$STATE/installed.tsv"
    TXN_TMP="$INACTIVE_SLOT/.au-slot-tx-tmp"
    [ ! -e "$TXN_TMP" ] || die "stale transaction temp directory exists: $TXN_TMP"
    mkdir "$TXN_TMP" || die "cannot create transaction temp directory"
    seq=0
    while IFS='	' read -r rel size _crc _method; do
        seq=$((seq + 1))
        case "$rel" in
            */) ensure_dir_for_rel "${rel%/}" 1 ;;
            *) install_payload_file "$rel" "$size" "" map "$MAP_ZIP" "$seq" ;;
        esac
    done <"$STATE/map.inventory"
    while IFS= read -r rel; do
        seq=$((seq + 1))
        ensure_dir_for_rel "$rel" 1
    done <"$STATE/appnavi.directories"
    while IFS='	' read -r rel size hash; do
        seq=$((seq + 1))
        install_payload_file "$rel" "$size" "$hash" appnavi "$APPNAVI_TAR" "$seq"
    done <"$STATE/appnavi.inventory"
    rm -rf "$TXN_TMP"
    TXN_TMP=
}

verify_installed_inventory() {
    [ -r "$STATE/installed.tsv" ] || die "installed manifest is missing"
    : >"$STATE/expected.paths"
    cut -f1 "$STATE/map.inventory" | sort >>"$STATE/expected.paths"
    cut -f1 "$STATE/appnavi.inventory" | sort >>"$STATE/expected.paths"
    awk '{print $0 "/"}' "$STATE/appnavi.directories" >>"$STATE/expected.paths"
    sort -o "$STATE/expected.paths" "$STATE/expected.paths"
    cut -f1 "$STATE/installed.tsv" | sort >"$STATE/installed.paths"
    if ! cmp -s "$STATE/expected.paths" "$STATE/installed.paths"; then
        awk 'NR==FNR {got[$0]=1; next} !($0 in got) {print "MISSING " $0}' \
            "$STATE/installed.paths" "$STATE/expected.paths" >"$STATE/path-mismatch.txt"
        awk 'NR==FNR {want[$0]=1; next} !($0 in want) {print "EXTRA " $0}' \
            "$STATE/expected.paths" "$STATE/installed.paths" >>"$STATE/path-mismatch.txt"
        cat "$STATE/path-mismatch.txt" >&2
        die "installed inventory path set is incomplete or has extras"
    fi
    while IFS='	' read -r rel kind mode uid gid size hash smack; do
        path="$INACTIVE_SLOT/$rel"
        [ -e "$path" ] || die "installed path missing: $rel"
        fields=$(stat_fields "$path") || die "cannot stat installed path: $rel"
        [ "${fields%%	*}" = "$mode" ] || die "installed mode mismatch: $rel"
        rest=${fields#*	}
        [ "${rest%%	*}" = "$uid" ] || die "installed uid mismatch: $rel"
        [ "${fields##*	}" = "$gid" ] || die "installed gid mismatch: $rel"
        if [ "$kind" = f ]; then
            [ -f "$path" ] || die "installed path is not a file: $rel"
            [ "$(file_size "$path")" = "$size" ] || die "installed size mismatch: $rel"
            [ "$(sha256_file "$path")" = "$hash" ] || die "installed hash mismatch: $rel"
        elif [ "$kind" = d ]; then
            [ -d "$path" ] || die "installed path is not a directory: $rel"
        else
            die "unknown installed kind: $kind"
        fi
        if [ "$smack" != - ]; then
            command -v getfattr >/dev/null 2>&1 ||
                die "cannot verify recorded SMACK label because getfattr is unavailable"
            [ "$(get_smack "$path")" = "$smack" ] || die "installed SMACK mismatch: $rel"
        fi
    done <"$STATE/installed.tsv"
    [ ! -e "$INACTIVE_SLOT/.au-slot-tx-tmp" ] || die "transaction temp directory remains"
    [ -f "$INACTIVE_SLOT/Bin/AppNavi" ] || die "installed AppNavi is missing"
    installed_app_sha=$(sha256_file "$INACTIVE_SLOT/Bin/AppNavi") ||
        die "cannot hash installed AppNavi"
    if [ "$ALLOW_TEST_INPUTS" = 1 ]; then
        want_app=$(sed -n '1p' "$STATE/appnavi-executable.sha256")
    else
        want_app=$AU_APPSHA
    fi
    [ "$installed_app_sha" = "$want_app" ] || die "installed AppNavi hash mismatch"
}

state_field() {
    key=$1
    [ -r "$STATE/transaction.env" ] || return 1
    sed -n "s/^$key=//p" "$STATE/transaction.env" | sed -n '1p'
}

write_transaction() {
    status=$1
    tmp="$STATE/transaction.env.tmp.$$"
    {
        printf 'version=%s\n' "$VERSION"
        printf 'status=%s\n' "$status"
        printf 'installed_manifest_sha256=%s\n' "$(sha256_file "$STATE/installed.tsv")"
        printf 'pointer_preimage_sha256=%s\n' "$(sha256_file "$STATE/pointer.preimage")"
    } >"$tmp"
    mv "$tmp" "$STATE/transaction.env"
    sync
}

capture_pointer() {
    [ -f "$POINTER_FILE" ] || die "active pointer is missing"
    cp "$POINTER_FILE" "$STATE/pointer.preimage" || die "cannot preserve pointer preimage"
    sha256_file "$STATE/pointer.preimage" >"$STATE/pointer.preimage.sha256" ||
        die "cannot hash pointer preimage"
    fields=$(stat_fields "$POINTER_FILE") || die "cannot stat pointer preimage"
    printf '%s\t%s\n' "$fields" "$(get_smack "$POINTER_FILE")" >"$STATE/pointer.preimage.meta"
    sync
}

apply_pointer_metadata() {
    path=$1
    [ -r "$STATE/pointer.preimage.meta" ] || return 1
    mode=$(cut -f1 "$STATE/pointer.preimage.meta")
    uid=$(cut -f2 "$STATE/pointer.preimage.meta")
    gid=$(cut -f3 "$STATE/pointer.preimage.meta")
    smack=$(cut -f4 "$STATE/pointer.preimage.meta")
    apply_metadata "$path" "$mode" "$uid" "$gid" "$smack"
}

pointer_inode() {
    if _pointer_inode=$(stat -c '%i' "$POINTER_FILE" 2>/dev/null); then
        printf '%s\n' "$_pointer_inode"
        return 0
    fi
    stat -f '%i' "$POINTER_FILE" 2>/dev/null
}

pointer_metadata_matches_preimage() {
    [ -r "$STATE/pointer.preimage.meta" ] || return 1
    current_fields=$(stat_fields "$POINTER_FILE") || return 1
    current_smack=$(get_smack "$POINTER_FILE") || return 1
    [ "${current_fields}	${current_smack}" = "$(cat "$STATE/pointer.preimage.meta")" ]
}

write_au_pointer_in_place() {
    # Keep the stock inode and its immutable SMACK label. A test-only hook
    # models interruption after a partial write so recovery is exercised.
    if [ "$ALLOW_TEST_INPUTS" = 1 ] && [ "${AU_TX_TEST_PARTIAL_POINTER_WRITE:-0}" = 1 ]; then
        printf '%s' /navi >"$POINTER_FILE" || return 1
        return 1
    fi
    if [ "$(tail -c 1 "$STATE/pointer.preimage" | wc -l | tr -d ' ')" = 1 ]; then
        printf '%s\n' "$AU_POINTER" >"$POINTER_FILE"
    else
        printf '%s' "$AU_POINTER" >"$POINTER_FILE"
    fi
}

prepare_command() {
    require_root_for_write
    [ -n "$MAP_ZIP" ] || die "prepare requires --map-zip"
    [ -n "$APPNAVI_TAR" ] || die "prepare requires --appnavi-tar"
    [ -d "$(dirname "$STATE")" ] || mkdir -p "$(dirname "$STATE")" ||
        die "cannot create state parent"
    check_foreign_state
    require_both_stock_state
    mkdir -p "$STATE" || die "cannot create state directory"
    CLEANUP_ENABLED=1
    STATE_STATUS=preparing
    printf 'preparing\n' >"$STATE/status"
    printf '%s\n' "$active_sha" >"$STATE/stock-appnavi.sha256"
    capture_pointer
    pointer_before=$(sha256_file "$POINTER_FILE")
    active_before=$(sha256_file "$ACTIVE_SLOT/Bin/AppNavi")
    verify_source_archives
    snapshot_tree "$INACTIVE_SLOT" "$STATE/inactive-preimage.manifest" ||
        die "cannot complete inactive-slot snapshot; no slot mutation was attempted"
    printf '%s\n' "$pointer_before" >"$STATE/pointer.before.sha256"
    note "source archives verified"
    note "inactive snapshot: $STATE/inactive-preimage.manifest"
    prepare_space
    note "prune plan: $STATE/prune-plan.tsv"
    remount_inactive_rw || die "cannot remount inactive slot read-write"
    apply_prune_plan
    free_now=$(free_bytes) || die "cannot recheck free space after pruning"
    is_uint "$free_now" || die "available-space recheck is not numeric"
    [ "$free_now" -ge "$((required + SPACE_MARGIN_BYTES))" ] ||
        die "insufficient free space after pruning: available $free_now, need $required plus margin"
    extract_payloads
    verify_installed_inventory
    sync
    remount_inactive_ro || die "cannot remount inactive slot read-only"
    [ "$(sha256_file "$POINTER_FILE")" = "$pointer_before" ] ||
        die "active pointer changed during prepare"
    [ "$(sha256_file "$ACTIVE_SLOT/Bin/AppNavi")" = "$active_before" ] ||
        die "active slot changed during prepare"
    write_transaction prepared
    printf 'prepared\n' >"$STATE/status"
    CLEANUP_ENABLED=0
    note "PREPARED: inactive /navi is verified; active slot and pointer untouched"
}

verify_command() {
    [ -r "$STATE/transaction.env" ] || die "no completed prepare transaction found"
    status=$(state_field status)
    [ "$status" = prepared ] || die "transaction status is '$status', expected prepared"
    manifest_sha=$(sha256_file "$STATE/installed.tsv") || die "cannot hash installed manifest"
    [ "$manifest_sha" = "$(state_field installed_manifest_sha256)" ] ||
        die "installed manifest changed after prepare"
    pointer=$(pointer_value 2>/dev/null) || die "active pointer is missing"
    case "$pointer" in
        "$STOCK_POINTER"|"$AU_POINTER") ;;
        *) die "foreign active pointer: $pointer" ;;
    esac
    stock_sha="$STOCK_APPSHA"
    [ ! -r "$STATE/stock-appnavi.sha256" ] ||
        stock_sha=$(sed -n '1p' "$STATE/stock-appnavi.sha256")
    [ "$(sha256_file "$ACTIVE_SLOT/Bin/AppNavi")" = "$stock_sha" ] ||
        die "untouched navi2 stock slot hash mismatch"
    verify_installed_inventory
    note "VERIFIED: full payload inventory and hashes match"
}

activate_command() {
    require_root_for_write
    [ -r "$STATE/transaction.env" ] || die "no completed prepare transaction found"
    [ "$(state_field status)" = prepared ] || die "transaction is not prepared"
    require_active_stock_state
    preimage=$(cat "$STATE/pointer.preimage")
    [ "$preimage" = "$STOCK_POINTER" ] || die "captured pointer preimage is foreign"
    [ "$(sha256_file "$POINTER_FILE")" = "$(sha256_file "$STATE/pointer.preimage")" ] ||
        die "pointer changed after prepare; refusing activation"
    pointer_metadata_matches_preimage ||
        die "pointer metadata changed after prepare; refusing activation"
    pointer_inode_before=$(pointer_inode) || die "cannot read pointer inode"
    verify_command >/dev/null
    remount_update_rw || die "cannot remount /update read-write"
    if ! write_au_pointer_in_place; then
        restore_pointer_preimage || {
            remount_update_ro || true
            die "pointer write failed and exact preimage restoration failed"
        }
        die "pointer write failed; exact preimage restored"
    fi
    sync
    if [ "$(pointer_value)" != "$AU_POINTER" ] ||
        [ "$(pointer_inode)" != "$pointer_inode_before" ] ||
        ! pointer_metadata_matches_preimage; then
        restore_pointer_preimage || {
            remount_update_ro || true
            die "pointer verification failed and exact preimage restoration failed"
        }
        die "pointer verification failed; exact preimage restored"
    fi
    remount_update_ro || die "pointer changed but /update remount failed"
    printf 'activated\n' >"$STATE/status"
    note "ACTIVATED: pointer now $AU_POINTER; no restart or reboot performed"
}

restore_pointer_preimage() {
    [ -r "$STATE/pointer.preimage" ] || die "pointer preimage is unavailable"
    remount_update_rw || return 1
    restore_ok=1
    restore_inode=$(pointer_inode) || {
        remount_update_ro || true
        return 1
    }
    cat "$STATE/pointer.preimage" >"$POINTER_FILE" || {
        remount_update_ro || true
        return 1
    }
    sync
    if [ "$(pointer_inode)" = "$restore_inode" ] &&
        pointer_metadata_matches_preimage &&
        [ "$(sha256_file "$POINTER_FILE")" = "$(sha256_file "$STATE/pointer.preimage")" ]; then
        restore_ok=0
    fi
    remount_update_ro || return 1
    return "$restore_ok"
}

rollback_command() {
    require_root_for_write
    [ -r "$STATE/pointer.preimage" ] || die "no captured pointer preimage for rollback"
    expected_sha=$(sha256_file "$STATE/pointer.preimage") ||
        die "cannot hash pointer preimage"
    current=$(pointer_value 2>/dev/null) || die "active pointer is missing"
    current_sha=$(sha256_file "$POINTER_FILE") || die "cannot hash current pointer"
    if [ "$current_sha" = "$expected_sha" ]; then
        note "ROLLBACK: pointer already matches captured preimage"
        return 0
    fi
    case "$current" in
        "$STOCK_POINTER"|"$AU_POINTER") ;;
        *) die "foreign current pointer; refusing rollback: $current" ;;
    esac
    if ! restore_pointer_preimage; then
        die "pointer rollback failed; inspect $STATE and /update/activeNaviPath"
    fi
    [ "$(sha256_file "$POINTER_FILE")" = "$expected_sha" ] ||
        die "rollback byte verification failed"
    printf 'rolled-back\n' >"$STATE/status"
    note "ROLLED BACK: exact pointer preimage restored; no restart performed"
}

recover_reclone_command() {
    require_root_for_write
    [ "$CONFIRMED" = 1 ] || die "recover-reclone requires --confirm"
    require_pointer "$STOCK_POINTER"
    source_sha=$(sha256_file "$ACTIVE_SLOT/Bin/AppNavi") ||
        die "cannot hash recovery source"
    source_expected=$STOCK_APPSHA
    [ ! -r "$STATE/stock-appnavi.sha256" ] ||
        source_expected=$(sed -n '1p' "$STATE/stock-appnavi.sha256")
    [ "$source_sha" = "$source_expected" ] || die "recovery source is not untouched stock"
    snapshot_tree "$ACTIVE_SLOT" "$STATE/reclone-source.manifest" ||
        die "cannot snapshot untouched stock before recovery reclone"
    remount_inactive_rw || die "cannot remount inactive slot read-write"
    find "$INACTIVE_SLOT" -mindepth 1 -maxdepth 1 -exec rm -rf {} + ||
        die "cannot clear inactive slot"
    cp -a "$ACTIVE_SLOT/." "$INACTIVE_SLOT/" || die "stock reclone copy failed"
    root_fields=$(stat_fields "$ACTIVE_SLOT") || die "cannot stat recovery source root"
    root_mode=$(printf '%s\n' "$root_fields" | cut -f1)
    root_uid=$(printf '%s\n' "$root_fields" | cut -f2)
    root_gid=$(printf '%s\n' "$root_fields" | cut -f3)
    root_smack=$(get_smack "$ACTIVE_SLOT")
    apply_metadata "$INACTIVE_SLOT" "$root_mode" "$root_uid" "$root_gid" "$root_smack" ||
        die "cannot apply recovery source root metadata"
    sync
    remount_inactive_ro || die "cannot remount inactive slot read-only"
    [ "$(sha256_file "$INACTIVE_SLOT/Bin/AppNavi")" = "$source_sha" ] ||
        die "recloned AppNavi hash mismatch"
    snapshot_tree "$INACTIVE_SLOT" "$STATE/reclone-target.manifest" ||
        die "cannot snapshot cached inactive tree after recovery reclone"
    cmp -s "$STATE/reclone-source.manifest" "$STATE/reclone-target.manifest" ||
        die "recloned inactive tree differs from untouched stock source"
    require_pointer "$STOCK_POINTER"
    printf 'recloned\n' >"$STATE/status"
    note "RECLONED: inactive slot restored from verified active stock"
}

status_command() {
    note "root=$ROOT"
    note "state=$STATE"
    if [ -f "$POINTER_FILE" ]; then
        note "pointer=$(pointer_value)"
    else
        note "pointer=MISSING"
    fi
    if [ -f "$ACTIVE_SLOT/Bin/AppNavi" ]; then
        note "navi2_appnavi_sha256=$(sha256_file "$ACTIVE_SLOT/Bin/AppNavi")"
    else
        note "navi2_appnavi_sha256=MISSING"
    fi
    if [ -f "$INACTIVE_SLOT/Bin/AppNavi" ]; then
        note "navi_appnavi_sha256=$(sha256_file "$INACTIVE_SLOT/Bin/AppNavi")"
    else
        note "navi_appnavi_sha256=MISSING"
    fi
    if [ -r "$STATE/transaction.env" ]; then
        note "transaction_status=$(state_field status)"
    else
        note "transaction_status=none"
    fi
}

case "$COMMAND" in
    '')
        usage
        ;;
    help)
        usage
        ;;
    status)
        status_command
        ;;
    prepare)
        prepare_command
        ;;
    verify)
        verify_command
        ;;
    activate)
        activate_command
        ;;
    rollback)
        rollback_command
        ;;
    recover-reclone)
        recover_reclone_command
        ;;
    *)
        die "unknown command: $COMMAND"
        ;;
esac
