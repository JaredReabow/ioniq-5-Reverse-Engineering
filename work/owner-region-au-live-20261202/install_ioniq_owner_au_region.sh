#!/bin/sh
# Install, restore, or report the pinned AU region systemd unit.
# This script is intentionally POSIX sh so the head unit needs no Python.

set -u

VERSION=0.7.3
UNIT_SHA=0fb446df6a1b86729902e8455404a997ad52fb576ac0f3a536430910098ee554
UNIT_SIZE=954
PREVIOUS_UNIT_SHA=c298929c710a19647caff08cad79b62160e66be12c8e588f7e3ef9ee777648cc
UNIT_REL=etc/systemd/system/ioniq-owner-au-region.service
WANTS_REL=etc/systemd/system/multi-user.target.wants/ioniq-owner-au-region.service
WANTS_TARGET=../ioniq-owner-au-region.service
STATE_REL=rw_data/owner-region-au/persist/v0.7.3-systemd
RECEIPT_NAME=install.receipt
BACKUP_NAME=ioniq-owner-au-region.service.preimage

die() {
    printf 'au-unit-install: refused %s\n' "$*" >&2
    exit 78
}

usage() {
    printf 'usage: %s install|restore|status --root DIR [--source FILE]\n' "$0" >&2
    exit 64
}

sha_file() {
    sha_line=$(sha256sum "$1" 2>/dev/null) || return 1
    SHA=${sha_line%% *}
    [ "${#SHA}" -eq 64 ]
}

mode_file() {
    mode_line=$(stat -c '%a' "$1" 2>/dev/null) || return 1
    case "$mode_line" in *[!0-7]*|'') return 1 ;; esac
    MODE=$mode_line
}

# Check every fixed parent before use. This rejects symlink traversal while
# still allowing the fake-root tests to start from a mostly empty tree.
check_chain() {
    CHK_ROOT=$1
    CHK_REL=$2
    CHK_OLD_IFS=$IFS
    IFS=/
    set -- $CHK_REL
    IFS=$CHK_OLD_IFS
    CHK_CUR=$CHK_ROOT
    # Callers pass directory paths only, so validate every component.
    for CHK_PART do
        CHK_CUR=$CHK_CUR/$CHK_PART
        if [ -L "$CHK_CUR" ]; then
            die "parent-symlink:$CHK_CUR"
        fi
        if [ -e "$CHK_CUR" ] && [ ! -d "$CHK_CUR" ]; then
            die "parent-not-directory:$CHK_CUR"
        fi
    done
}

ensure_chain() {
    ENS_ROOT=$1
    ENS_REL=$2
    ENS_OLD_IFS=$IFS
    IFS=/
    set -- $ENS_REL
    IFS=$ENS_OLD_IFS
    ENS_CUR=$ENS_ROOT
    for ENS_PART do
        ENS_CUR=$ENS_CUR/$ENS_PART
        if [ -L "$ENS_CUR" ]; then
            die "parent-symlink:$ENS_CUR"
        fi
        if [ ! -e "$ENS_CUR" ]; then
            mkdir "$ENS_CUR" 2>/dev/null || die "mkdir:$ENS_CUR"
            chmod 0755 "$ENS_CUR" 2>/dev/null || die "chmod-directory:$ENS_CUR"
        elif [ ! -d "$ENS_CUR" ]; then
            die "parent-not-directory:$ENS_CUR"
        fi
    done
}

# All admitted source and backup files are plain ASCII text. The shell loop
# preserves their lines; the mandatory digest check catches any byte change.
copy_text_atomic() {
    COPY_SRC=$1
    COPY_DST=$2
    COPY_MODE=$3
    COPY_TMP=$COPY_DST.tmp.$$
    [ ! -e "$COPY_TMP" ] && [ ! -L "$COPY_TMP" ] || return 1
    (umask 077; set -C; : > "$COPY_TMP") 2>/dev/null || return 1
    if ! { while IFS= read -r COPY_LINE || [ -n "$COPY_LINE" ]; do
        printf '%s\n' "$COPY_LINE" || exit 1
    done < "$COPY_SRC"; } > "$COPY_TMP"; then
        rm -f "$COPY_TMP"
        return 1
    fi
    if ! sha_file "$COPY_TMP" || [ "$SHA" != "$(sha_file_value "$COPY_SRC")" ]; then
        rm -f "$COPY_TMP"
        return 1
    fi
    chmod "$COPY_MODE" "$COPY_TMP" || { rm -f "$COPY_TMP"; return 1; }
    sync || { rm -f "$COPY_TMP"; return 1; }
    mv -f "$COPY_TMP" "$COPY_DST" || { rm -f "$COPY_TMP"; return 1; }
    sync || return 1
    return 0
}

sha_file_value() {
    sha_line=$(sha256sum "$1" 2>/dev/null) || return 1
    printf '%s' "${sha_line%% *}"
}

write_receipt() {
    WR_OUT=$1
    WR_STATE=$2
    WR_PREIMAGE=$3
    WR_SHA=$4
    WR_MODE=$5
    WR_ENABLEMENT=$6
    WR_TMP=$WR_OUT.tmp.$$
    [ ! -e "$WR_TMP" ] && [ ! -L "$WR_TMP" ] || return 1
    (umask 077; set -C; : > "$WR_TMP") 2>/dev/null || return 1
    if ! {
        printf 'version=1\nstate=%s\nunit_sha256=%s\nunit_size=%s\n' \
            "$WR_STATE" "$UNIT_SHA" "$UNIT_SIZE"
        printf 'preimage=%s\npreimage_sha256=%s\npreimage_mode=%s\n' \
            "$WR_PREIMAGE" "$WR_SHA" "$WR_MODE"
        printf 'preimage_enablement=%s\n' "$WR_ENABLEMENT"
    } > "$WR_TMP"; then
        rm -f "$WR_TMP"
        return 1
    fi
    chmod 0600 "$WR_TMP" || { rm -f "$WR_TMP"; return 1; }
    sync || { rm -f "$WR_TMP"; return 1; }
    mv -f "$WR_TMP" "$WR_OUT" || { rm -f "$WR_TMP"; return 1; }
    sync || return 1
    return 0
}

receipt_value() {
    RV_WANTED=$1
    VALUE=
    while IFS= read -r RV_LINE; do
        case "$RV_LINE" in
            "$RV_WANTED"=*) VALUE=${RV_LINE#*=}; return 0 ;;
        esac
    done < "$RECEIPT"
    return 1
}

validate_receipt() {
    [ -f "$RECEIPT" ] && [ ! -L "$RECEIPT" ] || die receipt-missing-or-not-regular
    receipt_value version && [ "$VALUE" = 1 ] || die receipt-version
    receipt_value unit_sha256 && [ "$VALUE" = "$UNIT_SHA" ] || die receipt-unit-hash
    receipt_value unit_size && [ "$VALUE" = "$UNIT_SIZE" ] || die receipt-unit-size
    receipt_value state || die receipt-state-missing
    STATE=$VALUE
    case "$STATE" in installed|restored|installing|restoring) ;; *) die "receipt-state:$STATE" ;; esac
    receipt_value preimage || die receipt-preimage
    PREIMAGE=$VALUE
    case "$PREIMAGE" in present|absent) ;; *) die receipt-preimage-value ;; esac
    receipt_value preimage_sha256 || die receipt-preimage-hash
    PREIMAGE_SHA=$VALUE
    receipt_value preimage_mode || die receipt-preimage-mode
    PREIMAGE_MODE=$VALUE
    case "$PREIMAGE_MODE" in *[!0-7]*|'') die receipt-preimage-mode-value ;; esac
    receipt_value preimage_enablement || die receipt-preimage-enablement
    PREIMAGE_ENABLEMENT=$VALUE
    case "$PREIMAGE_ENABLEMENT" in present|absent) ;; *) die receipt-preimage-enablement-value ;; esac
    if [ "$PREIMAGE" = present ]; then
        [ -f "$BACKUP" ] && [ ! -L "$BACKUP" ] || die preimage-backup-missing
        sha_file "$BACKUP" || die preimage-backup-unreadable
        [ "$SHA" = "$PREIMAGE_SHA" ] || die preimage-backup-hash-drift
    else
        [ ! -e "$BACKUP" ] && [ ! -L "$BACKUP" ] || die preimage-backup-unexpected
    fi
}

target_state() {
    if [ -L "$UNIT" ]; then die target-symlink; fi
    if [ -e "$UNIT" ]; then
        [ -f "$UNIT" ] || die target-not-regular
        sha_file "$UNIT" || die target-unreadable
        TARGET_SHA=$SHA
        mode_file "$UNIT" || die target-mode-unreadable
        TARGET_MODE=$MODE
    else
        TARGET_SHA=absent
        TARGET_MODE=absent
    fi
    if [ -L "$WANTS" ]; then
        link=$(readlink "$WANTS") || die enablement-unreadable
        [ "$link" = "$WANTS_TARGET" ] || die foreign-enablement
        WANTS_STATE=present
    elif [ -e "$WANTS" ]; then
        die enablement-not-symlink
    else
        WANTS_STATE=absent
    fi
}

check_current_preimage() {
    target_state
    if [ "$PREIMAGE" = absent ]; then
        [ "$TARGET_SHA" = absent ] || die restored-target-not-absent
    else
        [ "$TARGET_SHA" = "$PREIMAGE_SHA" ] || die restored-target-drift
        [ "$TARGET_MODE" = "$PREIMAGE_MODE" ] || die restored-mode-drift
    fi
    [ "$WANTS_STATE" = "$PREIMAGE_ENABLEMENT" ] || die restored-enablement-drift
}

restore_preimage() {
    # First refuse any state that is not absent or this transaction's unit.
    target_state
    if [ "$TARGET_SHA" != absent ] && [ "$TARGET_SHA" != "$UNIT_SHA" ]; then
        die rollback-target-drift
    fi
    if [ "$PREIMAGE_ENABLEMENT" = absent ]; then
        if [ "$WANTS_STATE" = present ]; then rm "$WANTS" || die rollback-remove-link; fi
    fi
    if [ "$PREIMAGE" = present ]; then
        copy_text_atomic "$BACKUP" "$UNIT" "$PREIMAGE_MODE" || die rollback-restore-unit
    elif [ "$TARGET_SHA" = "$UNIT_SHA" ]; then
        rm "$UNIT" || die rollback-remove-unit
    fi
    if [ "$PREIMAGE_ENABLEMENT" = present ]; then
        if [ "$WANTS_STATE" = absent ]; then
            ln -s "$WANTS_TARGET" "$WANTS" || die rollback-restore-link
        fi
    fi
    check_current_preimage
    write_receipt "$RECEIPT" restored "$PREIMAGE" "$PREIMAGE_SHA" \
        "$PREIMAGE_MODE" "$PREIMAGE_ENABLEMENT" || die rollback-receipt
}

rollback_install() {
    printf 'au-unit-install: rolling back incomplete install\n' >&2
    restore_preimage
}

do_install() {
    [ -n "$SOURCE" ] || die source-required
    [ -f "$SOURCE" ] && [ ! -L "$SOURCE" ] || die source-not-regular
    sha_file "$SOURCE" || die source-unreadable
    [ "$SHA" = "$UNIT_SHA" ] || die source-hash
    set -- $(wc -c < "$SOURCE")
    source_size=$1
    [ "$source_size" = "$UNIT_SIZE" ] || die source-size

    ensure_chain "$ROOT" etc
    ensure_chain "$ROOT" etc/systemd/system
    ensure_chain "$ROOT" etc/systemd/system/multi-user.target.wants
    ensure_chain "$ROOT" "$STATE_REL"
    UNIT=$ROOT/$UNIT_REL
    WANTS=$ROOT/$WANTS_REL
    STATE_DIR=$ROOT/$STATE_REL
    chmod 0700 "$STATE_DIR" 2>/dev/null || die state-directory-mode
    RECEIPT=$STATE_DIR/$RECEIPT_NAME
    BACKUP=$STATE_DIR/$BACKUP_NAME

    if [ -e "$RECEIPT" ] || [ -L "$RECEIPT" ]; then
        validate_receipt
        case "$STATE" in
            installed)
                target_state
                [ "$TARGET_SHA" = "$UNIT_SHA" ] || die installed-target-drift
                [ "$WANTS_STATE" = present ] || die installed-enablement-drift
                printf 'state=already-installed unit_sha256=%s\n' "$UNIT_SHA"
                return 0
                ;;
            installing|restoring)
                restore_preimage
                validate_receipt
                ;;
            restored)
                check_current_preimage
                ;;
        esac
        PREIMAGE=$PREIMAGE
        PREIMAGE_SHA=$PREIMAGE_SHA
        PREIMAGE_MODE=$PREIMAGE_MODE
        PREIMAGE_ENABLEMENT=$PREIMAGE_ENABLEMENT
    else
        target_state
        if [ "$TARGET_SHA" = absent ]; then
            PREIMAGE=absent PREIMAGE_SHA= PREIMAGE_MODE=0644
        else
            [ "$TARGET_SHA" = "$UNIT_SHA" ] ||
                [ "$TARGET_SHA" = "$PREVIOUS_UNIT_SHA" ] ||
                die "foreign-unit:$TARGET_SHA"
            PREIMAGE=present PREIMAGE_SHA=$TARGET_SHA PREIMAGE_MODE=$TARGET_MODE
        fi
        PREIMAGE_ENABLEMENT=$WANTS_STATE
        if [ "$PREIMAGE" = present ]; then
            [ ! -e "$BACKUP" ] && [ ! -L "$BACKUP" ] || die state-orphan
        else
            [ ! -e "$BACKUP" ] && [ ! -L "$BACKUP" ] || die state-orphan
        fi
        if [ "$PREIMAGE" = present ]; then
            copy_text_atomic "$UNIT" "$BACKUP" 0600 || die preimage-backup-write
        fi
        write_receipt "$RECEIPT" installing "$PREIMAGE" "$PREIMAGE_SHA" \
            "$PREIMAGE_MODE" "$PREIMAGE_ENABLEMENT" || {
                [ "$PREIMAGE" = present ] && rm -f "$BACKUP"
                die receipt-initial-write
            }
    fi

    target_state
    if [ "$PREIMAGE" = absent ]; then
        [ "$TARGET_SHA" = absent ] || die install-target-race
    else
        [ "$TARGET_SHA" = "$PREIMAGE_SHA" ] || [ "$TARGET_SHA" = "$UNIT_SHA" ] || die install-target-drift
    fi
    copy_text_atomic "$SOURCE" "$UNIT" 0644 || { rollback_install; die unit-install-write; }
    if [ "$PREIMAGE_ENABLEMENT" = absent ] && [ "$WANTS_STATE" = absent ]; then
        ln -s "$WANTS_TARGET" "$WANTS" || { rollback_install; die enablement-create; }
    fi
    target_state
    [ "$TARGET_SHA" = "$UNIT_SHA" ] || { rollback_install; die installed-hash-check; }
    [ "$WANTS_STATE" = present ] || { rollback_install; die installed-link-check; }
    write_receipt "$RECEIPT" installed "$PREIMAGE" "$PREIMAGE_SHA" \
        "$PREIMAGE_MODE" "$PREIMAGE_ENABLEMENT" || { rollback_install; die receipt-final-write; }
    printf 'state=installed unit_sha256=%s\n' "$UNIT_SHA"
}

do_restore() {
    UNIT=$ROOT/$UNIT_REL
    WANTS=$ROOT/$WANTS_REL
    STATE_DIR=$ROOT/$STATE_REL
    RECEIPT=$STATE_DIR/$RECEIPT_NAME
    BACKUP=$STATE_DIR/$BACKUP_NAME
    if [ ! -e "$RECEIPT" ] && [ ! -L "$RECEIPT" ]; then
        if [ -e "$UNIT" ] || [ -L "$UNIT" ] || [ -e "$WANTS" ] || [ -L "$WANTS" ]; then
            die receipt-missing-with-target
        fi
        printf 'state=not-installed\n'
        return 0
    fi
    validate_receipt
    case "$STATE" in
        restored)
            check_current_preimage
            printf 'state=restored preimage=%s\n' "$PREIMAGE"
            return 0
            ;;
        installed|installing|restoring) ;;
    esac
    target_state
    if [ "$TARGET_SHA" != absent ] && [ "$TARGET_SHA" != "$UNIT_SHA" ]; then
        die "foreign-or-drifted-target:$TARGET_SHA"
    fi
    write_receipt "$RECEIPT" restoring "$PREIMAGE" "$PREIMAGE_SHA" \
        "$PREIMAGE_MODE" "$PREIMAGE_ENABLEMENT" || die restore-receipt-write
    restore_preimage
    printf 'state=restored preimage=%s\n' "$PREIMAGE"
}

do_status() {
    UNIT=$ROOT/$UNIT_REL
    WANTS=$ROOT/$WANTS_REL
    STATE_DIR=$ROOT/$STATE_REL
    RECEIPT=$STATE_DIR/$RECEIPT_NAME
    BACKUP=$STATE_DIR/$BACKUP_NAME
    if [ -e "$RECEIPT" ] || [ -L "$RECEIPT" ]; then
        validate_receipt
        printf 'version=%s\n' "$VERSION"
        printf 'state=%s\nunit_sha256=%s\n' "$STATE" "$UNIT_SHA"
    else
        printf 'version=%s\nstate=absent\n' "$VERSION"
    fi
    if [ -f "$UNIT" ] && [ ! -L "$UNIT" ]; then
        sha_file "$UNIT" || die status-target-unreadable
        printf 'target=%s\n' "$SHA"
    elif [ -L "$UNIT" ]; then
        die status-target-symlink
    else
        printf 'target=absent\n'
    fi
    if [ -L "$WANTS" ]; then
        printf 'enablement=%s\n' "$(readlink "$WANTS")"
    elif [ -e "$WANTS" ]; then
        die status-enablement-not-symlink
    else
        printf 'enablement=absent\n'
    fi
}

MODE=
ROOT=
SOURCE=
while [ "$#" -gt 0 ]; do
    case "$1" in
        install|restore|status)
            [ -z "$MODE" ] || usage
            MODE=$1
            shift
            ;;
        --root)
            [ "$#" -ge 2 ] || usage
            ROOT=$2
            shift 2
            ;;
        --source)
            [ "$#" -ge 2 ] || usage
            SOURCE=$2
            shift 2
            ;;
        --version)
            printf '%s\n' "$VERSION"
            exit 0
            ;;
        *) usage ;;
    esac
done
[ -n "$MODE" ] && [ -n "$ROOT" ] || usage
[ -d "$ROOT" ] && [ ! -L "$ROOT" ] || die root-not-directory
ROOT=$(cd "$ROOT" 2>/dev/null && pwd -P) || die root-unreadable

# Verify path traversal before reading or writing any target.
check_chain "$ROOT" "${UNIT_REL%/*}"
check_chain "$ROOT" "${WANTS_REL%/*}"
check_chain "$ROOT" "${STATE_REL%/*}"
STATE_CHECK=$ROOT/$STATE_REL
if [ -L "$STATE_CHECK" ]; then die state-directory-symlink; fi
if [ -e "$STATE_CHECK" ] && [ ! -d "$STATE_CHECK" ]; then die state-not-directory; fi

case "$MODE" in
    install) do_install ;;
    restore) do_restore ;;
    status) do_status ;;
esac
