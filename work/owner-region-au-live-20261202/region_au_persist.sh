#!/bin/sh
# Per-boot AU AppSetup persistence transaction for the 0.7.1 deployment.
#
# This file is intentionally separate from the live initial-root loader. A
# future loader integration must verify and invoke region_au_loader_hook.sh;
# that hook verifies this file's exact digest before calling "boot".
#
# The transaction writes only below /rw_data/owner-region-au. It delegates the
# actual bind, read-only remount and stock verification to the pinned 0.7.1
# region_au_deploy.sh. It never replaces /app/bin/AppSetup or edits rootfs.
set -eu
umask 077
export LC_ALL=C

PERSIST_VERSION=0.7.1-p1
DEPLOY_SHA=6df3c170c728fd59d53a71c6e980570fd5a729db3d8f506eb3a4259ab92d0372
RELOAD_SHA=66e2225bb3d6353efb48c065401792437687e49c0421b99123777f2e59a12a2e

STOCK_SHA=5221ed11a7945eee448c39f8c0a6b52ee2e3130ff8df5fb8b0a9d1c2343200b3
CURRENT_SHA=557239b6b3627bcfdbcf058a13bfe38a1c4917d6896a2c9d3e2047fd79b0d286
CANDIDATE_SHA=e54af1104d34b9d530567e730525494cc5b021147e8ab5949a4a09c6e9bc646e
SIZE=15043040
APPID=60
SOURCE_GENERATION=gen-20261201T175519Z-24955

PROC=${AU_PERSIST_PROC:-${AU_REGION_PROC:-/proc}}
RW=${AU_PERSIST_RW:-${AU_REGION_RW:-/rw_data}}
APP=${AU_PERSIST_APP:-${AU_REGION_APP:-/app}}
SHA_CMD=${AU_PERSIST_SHA256:-sha256sum}
EXPECT_UID=${AU_PERSIST_TEST_UID:-0}
EXPECTED_RELOAD_SHA=$RELOAD_SHA
if [ "${AU_PERSIST_TEST_MODE:-0}" = 1 ] &&
    [ -n "${AU_PERSIST_TEST_RELOAD_SHA:-}" ]; then
    EXPECTED_RELOAD_SHA=$AU_PERSIST_TEST_RELOAD_SHA
fi

STAGE=$RW/owner-region-au
PERSIST=$STAGE/persist/v0.7.1
RECEIPT=$PERSIST/boot.receipt
TARGET=$APP/bin/AppSetup
DEPLOY=${AU_PERSIST_DEPLOY:-$RW/region_au_deploy.sh}
RELOAD=${AU_PERSIST_RELOAD:-$RW/region_au_reload.sh}
CANDIDATE=${AU_PERSIST_CANDIDATE:-$STAGE/$SOURCE_GENERATION/appsetup/candidate}

BOOT=
GEN=
ACTION=none
RELOAD_AFTER_APPLY=0
APPLIED=0

sha_file() { $SHA_CMD "$1" | cut -d' ' -f1; }

uid_now() {
    if [ "${AU_PERSIST_TEST_MODE:-0}" = 1 ]; then
        printf '%s\n' "${AU_PERSIST_TEST_UID:-0}"
    else
        id -u
    fi
}

boot_now() {
    [ -f "$PROC/sys/kernel/random/boot_id" ] &&
        [ ! -L "$PROC/sys/kernel/random/boot_id" ] || return 1
    cat "$PROC/sys/kernel/random/boot_id"
}

status_value() {
    printf '%s\n' "$1" | sed -n "s/^$2=//p" | head -n 1
}

private_state_dir() {
    if [ ! -d "$STAGE" ]; then
        [ -d "$RW" ] && [ ! -L "$RW" ] || return 1
        mkdir -m 700 "$STAGE" || return 1
    fi
    [ -d "$STAGE" ] && [ ! -L "$STAGE" ] || return 1
    if [ ! -d "$PERSIST" ]; then
        mkdir -p -m 700 "$PERSIST" || return 1
    fi
    [ -d "$PERSIST" ] && [ ! -L "$PERSIST" ] || return 1
}

write_receipt() {
    state=$1
    detail=$2
    generation=$3
    action=$4
    visible=$5
    private_state_dir || return 1
    tmp=$PERSIST/.boot.receipt.$$
    {
        printf 'version=%s\n' "$PERSIST_VERSION"
        printf 'state=%s\n' "$state"
        printf 'detail=%s\n' "$detail"
        printf 'boot=%s\n' "${BOOT:-}"
        printf 'generation=%s\n' "$generation"
        printf 'action=%s\n' "$action"
        printf 'stock=%s\n' "$STOCK_SHA"
        printf 'candidate=%s\n' "$CANDIDATE_SHA"
        printf 'visible_appsetup=%s\n' "$visible"
        printf 'deploy_sha256=%s\n' "$DEPLOY_SHA"
        printf 'reload_sha256=%s\n' "$RELOAD_SHA"
        printf 'updated=%s\n' "$(date -u +%Y%m%dT%H%M%SZ)"
    } >"$tmp" || return 1
    chmod 600 "$tmp" || return 1
    sync
    mv -f "$tmp" "$RECEIPT" || return 1
    sync
}

emit_receipt() {
    printf 'state=%s\n' "$1"
    printf 'detail=%s\n' "$2"
    printf 'boot=%s\n' "${BOOT:-}"
    printf 'generation=%s\n' "$3"
    printf 'action=%s\n' "$4"
    printf 'visible_appsetup=%s\n' "$5"
    printf 'candidate=%s\n' "$CANDIDATE_SHA"
}

refuse() {
    detail=$1
    write_receipt refused "$detail" "${GEN:-}" "${ACTION:-refused}" unknown ||
        true
    printf 'au-persist: refused detail=%s\n' "$detail" >&2
    exit 78
}

fail_after_change() {
    detail=$1
    visible=$(target_hash 2>/dev/null || printf 'unknown\n')
    if [ "$APPLIED" = 1 ] && [ -n "${GEN:-}" ]; then
        pids=$(settings_pids)
        if [ "$(count_pids "$pids")" = 1 ]; then
            sh "$DEPLOY" disable --detach-busy --generation "$GEN" \
                >/dev/null 2>&1 || true
        else
            sh "$DEPLOY" disable --generation "$GEN" \
                >/dev/null 2>&1 || true
        fi
        visible=$(target_hash 2>/dev/null || printf 'unknown\n')
    fi
    write_receipt failed "$detail" "${GEN:-}" "${ACTION:-unknown}" "$visible" ||
        true
    printf 'au-persist: failed detail=%s\n' "$detail" >&2
    exit 1
}

verify_deploy_helper() {
    [ -f "$DEPLOY" ] && [ ! -L "$DEPLOY" ] || refuse helper-missing-deploy
    [ "$(sha_file "$DEPLOY")" = "$DEPLOY_SHA" ] || refuse helper-hash-deploy
}

verify_reload_helper() {
    [ -f "$RELOAD" ] && [ ! -L "$RELOAD" ] || refuse helper-missing-reload
    [ "$(sha_file "$RELOAD")" = "$EXPECTED_RELOAD_SHA" ] ||
        refuse helper-hash-reload
}

candidate_preflight() {
    [ -f "$CANDIDATE" ] && [ ! -L "$CANDIDATE" ] || refuse candidate-missing
    [ "$(wc -c <"$CANDIDATE" | tr -d ' ')" = "$SIZE" ] ||
        refuse candidate-size
    [ "$(sha_file "$CANDIDATE")" = "$CANDIDATE_SHA" ] ||
        refuse candidate-hash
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

count_pids() {
    printf '%s\n' "$1" | sed '/^$/d' | wc -l | tr -d ' '
}

deploy_status() {
    DEPLOY_STATUS=$(
        sh "$DEPLOY" status 2>&1
    ) || return 1
    printf '%s\n' "$DEPLOY_STATUS"
}

target_hash() {
    if [ -f "$TARGET" ] && [ ! -L "$TARGET" ]; then
        sha_file "$TARGET"
    else
        printf 'missing\n'
    fi
}

verify_gates() {
    [ "$(uid_now)" = "$EXPECT_UID" ] || refuse not-root
    [ "$(status_value "$DEPLOY_STATUS" root_ro)" = yes ] ||
        refuse root-not-read-only
    [ "$(status_value "$DEPLOY_STATUS" pid1_namespace)" = yes ] ||
        refuse pid1-namespace
    [ "$(status_value "$DEPLOY_STATUS" wired_recovery)" = yes ] ||
        refuse wired-recovery
}

verify_not_running_for_default_boot() {
    pids=$1
    count=$(count_pids "$pids")
    [ "$count" -le 1 ] || refuse settings-count
    if [ "$RELOAD_AFTER_APPLY" = 1 ] && [ "$count" = 0 ]; then
        refuse reload-requires-appsetup
    fi
    if [ "$count" = 1 ] && [ "$RELOAD_AFTER_APPLY" = 0 ]; then
        refuse running-appsetup-requires-reload
    fi
}

detach_owned() {
    current_gen=$1
    pids=$2
    current_sha=$3
    [ -n "$current_gen" ] || refuse detach-generation
    case $current_gen in gen-*) ;; *) refuse detach-generation ;; esac
    case $current_gen in */*) refuse detach-generation ;; esac

    if [ "$(count_pids "$pids")" = 1 ]; then
        sh "$DEPLOY" disable --detach-busy --generation "$current_gen" \
            >"$PERSIST/.detach.out.$$" 2>&1 ||
            fail_after_change detach-prior-candidate
    else
        sh "$DEPLOY" disable --generation "$current_gen" \
            >"$PERSIST/.detach.out.$$" 2>&1 ||
            fail_after_change detach-prior-candidate
    fi
    rm -f "$PERSIST/.detach.out.$$"
    DEPLOY_STATUS=$(deploy_status) || fail_after_change status-after-detach
    [ "$(status_value "$DEPLOY_STATUS" mounts)" = 0 ] ||
        fail_after_change prior-detach-mount-remains
    [ "$(target_hash)" = "$STOCK_SHA" ] ||
        fail_after_change prior-detach-stock-not-visible
    case $current_sha in
        "$CURRENT_SHA"|"$CANDIDATE_SHA") ;;
        *) fail_after_change prior-detach-candidate ;;
    esac
}

stage_candidate() {
    set +e
    STAGE_OUTPUT=$(
        sh "$DEPLOY" stage --candidate "$CANDIDATE" 2>&1
    )
    stage_rc=$?
    set -e
    [ "$stage_rc" = 0 ] || fail_after_change stage-failed
    GEN=$(status_value "$STAGE_OUTPUT" generation)
    [ -n "$GEN" ] || fail_after_change stage-generation-missing
    case $GEN in gen-*) ;; *) fail_after_change stage-generation-invalid ;; esac
    case $GEN in */*) fail_after_change stage-generation-invalid ;; esac
}

apply_candidate() {
    sh "$DEPLOY" apply --generation "$GEN" \
        >"$PERSIST/.apply.out.$$" 2>&1 ||
        fail_after_change apply-failed
    rm -f "$PERSIST/.apply.out.$$"
    APPLIED=1
}

verify_applied() {
    DEPLOY_STATUS=$(deploy_status) || fail_after_change status-after-apply
    [ "$(status_value "$DEPLOY_STATUS" au_presentation_bound)" = yes ] ||
        fail_after_change applied-not-bound
    [ "$(status_value "$DEPLOY_STATUS" visible_appsetup)" = "$CANDIDATE_SHA" ] ||
        fail_after_change applied-candidate
    [ "$(status_value "$DEPLOY_STATUS" mounts)" = 1 ] ||
        fail_after_change applied-mount-count
    [ "$(status_value "$DEPLOY_STATUS" mount_ro)" = yes ] ||
        fail_after_change applied-mount-not-read-only
    [ "$(status_value "$DEPLOY_STATUS" root_ro)" = yes ] ||
        fail_after_change applied-root-not-read-only
    [ "$(status_value "$DEPLOY_STATUS" wired_recovery)" = yes ] ||
        fail_after_change applied-recovery-missing
    [ "$(sha_file "$STAGE/$GEN/appsetup/stock")" = "$STOCK_SHA" ] ||
        fail_after_change applied-stock-preimage
}

capture_running_appsetup() {
    sh "$RELOAD" --generation "$GEN" --capture \
        >"$PERSIST/.capture.out.$$" 2>&1 ||
        fail_after_change capture-failed
    rm -f "$PERSIST/.capture.out.$$"
}

reload_running_appsetup() {
    sh "$RELOAD" --generation "$GEN" \
        >"$PERSIST/.reload.out.$$" 2>&1 ||
        fail_after_change reload-failed
    rm -f "$PERSIST/.reload.out.$$"
}

cmd_boot() {
    RELOAD_AFTER_APPLY=0
    while [ $# -gt 0 ]; do
        case $1 in
            --candidate)
                [ $# -ge 2 ] || refuse candidate-option
                CANDIDATE=$2
                shift 2
                ;;
            --reload-appsetup)
                RELOAD_AFTER_APPLY=1
                shift
                ;;
            *)
                refuse unknown-boot-option
                ;;
        esac
    done

    verify_deploy_helper
    verify_reload_helper
    private_state_dir || refuse persistent-state
    BOOT=$(boot_now) || refuse boot-id
    DEPLOY_STATUS=$(deploy_status) || refuse deploy-status
    verify_gates

    pids=$(settings_pids)

    bound=$(status_value "$DEPLOY_STATUS" au_presentation_bound)
    visible=$(status_value "$DEPLOY_STATUS" visible_appsetup)
    mounts=$(status_value "$DEPLOY_STATUS" mounts)
    current_gen=$(status_value "$DEPLOY_STATUS" generation)

    if [ "$bound" = yes ]; then
        [ "$mounts" = 1 ] || refuse bound-mount-count
        [ "$(status_value "$DEPLOY_STATUS" mount_ro)" = yes ] ||
            refuse bound-not-read-only
        if [ "$visible" = "$CANDIDATE_SHA" ]; then
            GEN=$current_gen
            ACTION=already-au
            write_receipt already-au none "$GEN" "$ACTION" "$visible" ||
                refuse receipt-write
            emit_receipt already-au none "$GEN" "$ACTION" "$visible"
            exit 0
        fi
        verify_not_running_for_default_boot "$pids"
        candidate_preflight
        [ "$visible" = "$CURRENT_SHA" ] || refuse bound-unexpected-candidate
        ACTION=migrate-prior-candidate
        detach_owned "$current_gen" "$pids" "$visible"
    else
        [ "$mounts" = 0 ] || refuse foreign-mount
        verify_not_running_for_default_boot "$pids"
        candidate_preflight
        if [ "$visible" = "$STOCK_SHA" ]; then
            ACTION=fresh-boot
        elif [ "$visible" = "$CURRENT_SHA" ] || [ "$visible" = "$CANDIDATE_SHA" ]; then
            refuse candidate-visible-without-owned-mount
        else
            refuse unexpected-target
        fi
    fi

    stage_candidate
    if [ "$RELOAD_AFTER_APPLY" = 1 ]; then
        capture_running_appsetup
    fi
    apply_candidate
    verify_applied
    if [ "$RELOAD_AFTER_APPLY" = 1 ]; then
        reload_running_appsetup
        ACTION=$ACTION-with-appsetup-reload
    fi
    write_receipt applied none "$GEN" "$ACTION" "$CANDIDATE_SHA" ||
        fail_after_change receipt-write
    emit_receipt applied none "$GEN" "$ACTION" "$CANDIDATE_SHA"
}

cmd_rollback() {
    [ $# -eq 0 ] || refuse rollback-options
    verify_deploy_helper
    private_state_dir || refuse persistent-state
    BOOT=$(boot_now) || refuse boot-id
    [ "$(uid_now)" = "$EXPECT_UID" ] || refuse not-root
    DEPLOY_STATUS=$(deploy_status) || refuse deploy-status
    [ "$(status_value "$DEPLOY_STATUS" pid1_namespace)" = yes ] ||
        refuse pid1-namespace

    mounts=$(status_value "$DEPLOY_STATUS" mounts)
    visible=$(target_hash)
    if [ "$mounts" = 0 ]; then
        [ "$visible" = "$STOCK_SHA" ] || refuse rollback-stock-not-visible
        ACTION=rollback-idempotent
        write_receipt rolled-back none "" "$ACTION" "$visible" ||
            refuse receipt-write
        emit_receipt rolled-back none "" "$ACTION" "$visible"
        return 0
    fi

    [ "$(status_value "$DEPLOY_STATUS" au_presentation_bound)" = yes ] ||
        refuse rollback-foreign-mount
    current_gen=$(status_value "$DEPLOY_STATUS" generation)
    pids=$(settings_pids)
    [ "$(count_pids "$pids")" -le 1 ] || refuse settings-count
    ACTION=rollback
    detach_owned "$current_gen" "$pids" "$(status_value "$DEPLOY_STATUS" visible_appsetup)"
    visible=$(target_hash)
    [ "$visible" = "$STOCK_SHA" ] || fail_after_change rollback-stock-not-visible
    write_receipt rolled-back none "$current_gen" "$ACTION" "$visible" ||
        fail_after_change receipt-write
    emit_receipt rolled-back none "$current_gen" "$ACTION" "$visible"
}

cmd_status() {
    [ $# -eq 0 ] || refuse status-options
    BOOT=$(boot_now 2>/dev/null || true)
    if [ -d "$PERSIST" ] && [ ! -L "$PERSIST" ] &&
        [ -f "$RECEIPT" ] && [ ! -L "$RECEIPT" ]; then
        sed -n 's/^\(version\|state\|detail\|boot\|generation\|action\|visible_appsetup\)=.*/&/p' \
            "$RECEIPT"
    else
        printf 'state=absent\n'
    fi
    DEPLOY_STATUS=$(deploy_status 2>/dev/null || true)
    if [ -n "${DEPLOY_STATUS:-}" ]; then
        printf '%s\n' "$DEPLOY_STATUS"
    fi
}

cleanup() {
    rm -f "$PERSIST/.detach.out.$$" "$PERSIST/.apply.out.$$" \
        "$PERSIST/.capture.out.$$" "$PERSIST/.reload.out.$$" \
        "$PERSIST/.boot.receipt.$$" 2>/dev/null || true
}
trap cleanup EXIT HUP INT TERM

usage() {
    cat >&2 <<'EOF'
usage:
  region_au_persist.sh boot [--candidate FILE] [--reload-appsetup]
  region_au_persist.sh rollback
  region_au_persist.sh status
EOF
    exit 64
}

[ $# -ge 1 ] || usage
ACTION_NAME=$1
shift
case $ACTION_NAME in
    boot) cmd_boot "$@" ;;
    rollback) cmd_rollback "$@" ;;
    status) cmd_status "$@" ;;
    *) usage ;;
esac
