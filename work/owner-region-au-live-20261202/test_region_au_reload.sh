#!/bin/sh
# Mocked OEM reload tests. No DBus bus, real process or device is used.
set -u
umask 077
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
TOOL=$HERE/region_au_reload.sh
STOCK=$HERE/../live-preinstall-20261114/rollback/app/bin/AppSetup
STOCK_SHA=5221ed11a7945eee448c39f8c0a6b52ee2e3130ff8df5fb8b0a9d1c2343200b3
CURRENT_SHA=557239b6b3627bcfdbcf058a13bfe38a1c4917d6896a2c9d3e2047fd79b0d286
PATCHED_SHA=e54af1104d34b9d530567e730525494cc5b021147e8ab5949a4a09c6e9bc646e

if [ ! -f "$STOCK" ]; then
    printf 'SKIP: retained AppSetup stock unavailable\n'
    exit 77
fi

TMP=$(mktemp -d "${TMPDIR:-/tmp}/au-reload.XXXXXX") || exit 1
trap 'rm -rf "$TMP"' EXIT HUP INT TERM
BIN=$TMP/bin
mkdir -p "$BIN"
cat >"$BIN/sha256sum" <<'EOF'
#!/bin/sh
case "${1:-}" in
    "$FAKE_PROC"/*/exe)
        if [ "$(readlink "$1" 2>/dev/null || true)" = / ] &&
            [ -n "${FAKE_EXE_SHA_FILE:-}" ]; then
            exec shasum -a 256 "$FAKE_EXE_SHA_FILE"
        fi
        ;;
esac
exec shasum -a 256 "$@"
EOF
cat >"$BIN/dbus-send" <<'EOF'
#!/bin/sh
set -eu
printf '%s\n' "$*" >>"$FAKE_LOG"
case " $* " in
    *"ask_binary_name"*)
        if [ "${FAKE_ASK_WRONG:-0}" = 1 ]; then
            printf '   string "Other"\n'
        else
            printf '   string "AppSetup"\n'
        fi
        exit 0
        ;;
    *"request.terminate"*)
        if [ "${FAKE_KEEP_OLD:-0}" = 1 ]; then exit 0; fi
        rm -rf "$FAKE_PROC/100"
        if [ "${FAKE_RESPAWN:-0}" = 1 ]; then make_new 0; fi
        exit 0
        ;;
    *"request.launch"*)
        make_new "${FAKE_LAUNCH_WRONG:-0}"
        if [ "${FAKE_DUPLICATE:-0}" = 1 ]; then make_new 0; fi
        exit 0
        ;;
esac
exit 1
EOF
cat >"$BIN/base64" <<'EOF'
#!/bin/sh
if [ "${1:-}" = -d ]; then
    shift
    exec /usr/bin/base64 -D "$@"
fi
exec /usr/bin/base64 "$@"
EOF
chmod 755 "$BIN/sha256sum" "$BIN/dbus-send" "$BIN/base64"

make_new() {
    wrong=$1
    pid=200
    [ -d "$FAKE_PROC/$pid" ] && pid=201
    mkdir -p "$FAKE_PROC/$pid"
    if [ "$wrong" = 0 ]; then
        ln -s "$FAKE_APP/bin/AppSetup" "$FAKE_PROC/$pid/exe"
    else
        ln -s "$FAKE_APP/bin/AppSetup.stock" "$FAKE_PROC/$pid/exe"
    fi
    printf 'APPID=60\000' >"$FAKE_PROC/$pid/environ"
    printf '%s\000--mode=test\000-cnt:999\000' "$FAKE_TARGET" >"$FAKE_PROC/$pid/cmdline"
}
export -f make_new 2>/dev/null || true

reset_fixture() {
    rm -rf "$TMP/root" "$TMP/proc"
    ROOT=$TMP/root
    APP=$ROOT/app
    PROC=$TMP/proc
    GEN=gen-20261202T000000Z-100
    GDIR=$ROOT/rw/$GEN
    mkdir -p "$APP/bin" "$PROC/100" "$PROC/self/ns" "$PROC/1/ns" \
        "$PROC/net" "$PROC/sys/kernel/random" "$GDIR" "$ROOT/rw"
    printf 'fixture-boot-1\n' >"$PROC/sys/kernel/random/boot_id"
    cp -p "$STOCK" "$APP/bin/AppSetup.stock"
    CURRENT=$TMP/candidate-current
    CAND=$TMP/candidate
    cp -p "$STOCK" "$CURRENT"
    cp -p "$STOCK" "$CAND"
    printf '\276\014\000\000\000' | dd of="$CURRENT" bs=1 seek=$((0x29D7F7)) conv=notrunc 2>/dev/null
    printf '\061\300\220\220\220' | dd of="$CURRENT" bs=1 seek=$((0x29D819)) conv=notrunc 2>/dev/null
    cp -p "$CURRENT" "$CAND"
    printf '\123\137\152\014\130' | dd of="$CAND" bs=1 seek=$((0x2D6EFC)) conv=notrunc 2>/dev/null
    chmod 700 "$CURRENT"
    chmod 700 "$CAND"
    [ "$(shasum -a 256 "$CURRENT" | cut -d' ' -f1)" = "$CURRENT_SHA" ] || exit 1
    [ "$(shasum -a 256 "$CAND" | cut -d' ' -f1)" = "$PATCHED_SHA" ] || exit 1
    cp -p "$CAND" "$APP/bin/AppSetup"
    cp -p "$CURRENT" "$APP/bin/AppSetup (deleted)"
    ln -s "$APP/bin/AppSetup (deleted)" "$PROC/100/exe"
    printf 'APPID=60\000' >"$PROC/100/environ"
    printf '%s\000--mode=test\000-cnt:1\000' "$APP/bin/AppSetup" >"$PROC/100/cmdline"
    ln -sfn ns1 "$PROC/self/ns/mnt"
    ln -sfn ns1 "$PROC/1/ns/mnt"
    printf '/dev/root / ext4 ro,relatime 0 0\n' >"$PROC/mounts"
    printf '1 1 0:1 / %s ro,relatime - ext4 /dev/root rw\n' \
        "$APP/bin/AppSetup" >"$PROC/self/mountinfo"
    printf ' 0: 01002A0A:0016 00000000:0000 0A 00000000:00000000 00:00000000 00000000 0 0 0\n' \
        >"$PROC/net/tcp"
    : >"$PROC/net/tcp6"
    : >"$TMP/session"
    : >"$TMP/log"
    cmdline_b64=$(base64 <"$PROC/100/cmdline" | tr -d '\n')
    {
        printf 'version=1\n'
        printf 'appid=60\n'
        printf 'pid=100\n'
        printf 'sha256=%s\n' "$CURRENT_SHA"
        printf 'boot_id=fixture-boot-1\n'
        printf 'root_ro=yes\n'
        printf 'wired_recovery=yes\n'
        printf 'cmdline_b64=%s\n' "$cmdline_b64"
    } >"$GDIR/appsetup-launch.before"
    {
        printf 'version=0.6.0\n'
        printf 'generation=%s\n' "$GEN"
        printf 'boot=fixture-boot-1\n'
        printf 'stock=%s\n' "$STOCK_SHA"
        printf 'candidate=%s\n' "$PATCHED_SHA"
        printf 'size=15043040\n'
    } >"$GDIR/manifest"
    printf '%s %s\n' "$GEN" "$(shasum -a 256 "$GDIR/manifest" | cut -d' ' -f1)" \
        >"$GDIR/.complete"
    export FAKE_LOG=$TMP/log FAKE_PROC=$PROC FAKE_APP=$APP FAKE_TARGET=$APP/bin/AppSetup
    export FAKE_ASK_WRONG= FAKE_KEEP_OLD= FAKE_RESPAWN= FAKE_LAUNCH_WRONG= FAKE_DUPLICATE=
}

reset_capture_fixture() {
    reset_fixture
    cp -p "$APP/bin/AppSetup.stock" "$APP/bin/AppSetup"
    : >"$PROC/self/mountinfo"
    rm -f "$GDIR/appsetup-launch.before" "$GDIR/reload.receipt"
}

write_detach_receipts() {
    {
        printf 'version=0.7.0\n'
        printf 'state=disabled\n'
        printf 'generation=%s\n' "$GEN"
        printf 'boot=fixture-boot-1\n'
        printf 'candidate=%s\n' "$CURRENT_SHA"
        printf 'stock=%s\n' "$STOCK_SHA"
    } >"$ROOT/rw/receipt"
    chmod 600 "$ROOT/rw/receipt"
    {
        printf 'version=0.7.0\n'
        printf 'state=detached\n'
        printf 'detail=reconciled-after-lazy\n'
        printf 'generation=%s\n' "$GEN"
        printf 'candidate=%s\n' "$CURRENT_SHA"
        printf 'stock=%s\n' "$STOCK_SHA"
        printf 'mount_id=1\n'
        printf 'old_pid=100\n'
        printf 'old_sha256=%s\n' "$CURRENT_SHA"
        printf 'old_cmdline_sha256=placeholder\n'
        printf 'old_exe=/\n'
    } >"$ROOT/rw/detach.receipt"
    chmod 600 "$ROOT/rw/detach.receipt"
}

duplicate_settings_process() {
    pid=101
    mkdir -p "$PROC/$pid"
    ln -s "$APP/bin/AppSetup (deleted)" "$PROC/$pid/exe"
    printf 'APPID=60\000' >"$PROC/$pid/environ"
    printf '%s\000--mode=test\000-cnt:2\000' "$APP/bin/AppSetup" >"$PROC/$pid/cmdline"
}

t_run() {
    env PATH="$BIN:$PATH" AU_RELOAD_TEST_MODE=1 AU_RELOAD_TEST_UID="$(id -u)" \
        AU_RELOAD_PROC="$PROC" AU_RELOAD_TARGET="$APP/bin/AppSetup" \
        AU_RELOAD_SESSION="$TMP/session" AU_RELOAD_DBUS="$BIN/dbus-send" \
        AU_RELOAD_STAGE="$ROOT/rw" AU_RELOAD_TIMEOUT=5 AU_RELOAD_SLEEP=true \
        FAKE_PROC="$PROC" FAKE_EXE_SHA_FILE="${FAKE_EXE_SHA_FILE:-}" \
        sh "$TOOL" --generation "$GEN" "$@"
}

test_capture_success() {
    reset_capture_fixture
    out=$(t_run --capture)
    check_contains "$out" "au-capture: complete pid=100"
    record=$GDIR/appsetup-launch.before
    check_contains "$(cat "$record")" "version=1"
    check_contains "$(cat "$record")" "appid=60"
    check_contains "$(cat "$record")" "pid=100"
    check_contains "$(cat "$record")" "sha256=$CURRENT_SHA"
    check_contains "$(cat "$record")" "boot_id=fixture-boot-1"
    expected=$(base64 <"$PROC/100/cmdline" | tr -d '\n')
    check_contains "$(cat "$record")" "cmdline_b64=$expected"
    [ ! -s "$TMP/log" ] && PASS=$((PASS + 1)) || {
        FAILED=$((FAILED + 1)); printf 'FAIL: capture touched DBus\n'
    }
}

test_capture_slash_exe_success() {
    reset_capture_fixture
    ln -sfn / "$PROC/100/exe"
    write_detach_receipts
    out=$(t_run --capture)
    check_contains "$out" "au-capture: complete pid=100"
    check_contains "$(cat "$GDIR/appsetup-launch.before")" "sha256=$CURRENT_SHA"
    check_contains "$(cat "$GDIR/appsetup-launch.before")" "predecessor_exe=/"
    check_contains "$(cat "$GDIR/appsetup-launch.before")" \
        "predecessor_hash_source=detach-receipt"
}

test_capture_slash_missing_receipt_final_failure() {
    reset_capture_fixture
    ln -sfn / "$PROC/100/exe"
    expect_fail t_run --capture
    [ ! -e "$GDIR/appsetup-launch.before" ] && PASS=$((PASS + 1)) || {
        FAILED=$((FAILED + 1)); printf 'FAIL: slash without receipt wrote record\n'
    }
    check_contains "$(cat "$GDIR/reload.receipt")" "state=failed"
    check_contains "$(cat "$GDIR/reload.receipt")" "phase=capture"
    check_contains "$(cat "$GDIR/reload.receipt")" "detail=running-hash-record"
    check_contains "$(cat "$GDIR/reload.receipt")" "action=capture-failed-no-mutation"
}

test_capture_wrong_predecessor_no_record() {
    reset_capture_fixture
    cp -p "$CURRENT" "$TMP/unknown"
    printf 'X' | dd of="$TMP/unknown" bs=1 seek=4096 conv=notrunc 2>/dev/null
    cp -p "$TMP/unknown" "$APP/bin/AppSetup (deleted)"
    expect_fail t_run --capture
    [ ! -e "$GDIR/appsetup-launch.before" ] && PASS=$((PASS + 1)) || {
        FAILED=$((FAILED + 1)); printf 'FAIL: wrong predecessor wrote record\n'
    }
}

test_capture_duplicate_pid_refused() {
    reset_capture_fixture
    duplicate_settings_process
    expect_fail t_run --capture
    [ ! -e "$GDIR/appsetup-launch.before" ] && PASS=$((PASS + 1)) || {
        FAILED=$((FAILED + 1)); printf 'FAIL: duplicate PID wrote record\n'
    }
}

test_capture_missing_pid_refused() {
    reset_capture_fixture
    rm -rf "$PROC/100"
    expect_fail t_run --capture
    [ ! -e "$GDIR/appsetup-launch.before" ] && PASS=$((PASS + 1)) || {
        FAILED=$((FAILED + 1)); printf 'FAIL: missing PID wrote record\n'
    }
    check_contains "$(cat "$GDIR/reload.receipt")" "state=failed"
    check_contains "$(cat "$GDIR/reload.receipt")" "detail=settings-count"
}

test_reload_slash_exe_uses_recorded_hash() {
    reset_fixture
    ln -sfn / "$PROC/100/exe"
    export FAKE_RESPAWN=1
    out=$(t_run)
    check_contains "$out" "au-reload: complete"
}

test_capture_malformed_cmdline_refused() {
    reset_capture_fixture
    printf '%s' "$APP/bin/AppSetup" >"$PROC/100/cmdline"
    expect_fail t_run --capture
    [ ! -e "$GDIR/appsetup-launch.before" ] && PASS=$((PASS + 1)) || {
        FAILED=$((FAILED + 1)); printf 'FAIL: malformed cmdline wrote record\n'
    }
}

test_capture_boot_drift_refused() {
    reset_capture_fixture
    printf 'fixture-boot-2\n' >"$PROC/sys/kernel/random/boot_id"
    expect_fail t_run --capture
    [ ! -e "$GDIR/appsetup-launch.before" ] && PASS=$((PASS + 1)) || {
        FAILED=$((FAILED + 1)); printf 'FAIL: boot drift wrote record\n'
    }
}

test_capture_no_overwrite() {
    reset_capture_fixture
    printf 'sentinel\n' >"$GDIR/appsetup-launch.before"
    expect_fail t_run --capture
    [ "$(cat "$GDIR/appsetup-launch.before")" = sentinel ] &&
        PASS=$((PASS + 1)) || {
        FAILED=$((FAILED + 1)); printf 'FAIL: existing record was overwritten\n'
    }
}

PASS=0
FAILED=0
check_contains() {
    if printf '%s\n' "$1" | grep -F -- "$2" >/dev/null 2>&1; then
        PASS=$((PASS + 1))
    else
        FAILED=$((FAILED + 1))
        printf 'FAIL: expected [%s] in output: %s\n' "$2" "$1"
    fi
}
expect_fail() {
    if "$@" >"$TMP/out" 2>"$TMP/err"; then
        FAILED=$((FAILED + 1))
        printf 'FAIL: command unexpectedly succeeded: %s\n' "$*"
    else
        PASS=$((PASS + 1))
    fi
}

test_launch_success() {
    reset_fixture
    out=$(t_run)
    check_contains "$out" "au-reload: complete"
    check_contains "$(cat "$GDIR/reload.receipt")" "state=complete"
    check_contains "$(cat "$GDIR/reload.receipt")" "candidate_sha256=$PATCHED_SHA"
    check_contains "$(cat "$GDIR/reload.receipt")" "before_sha256=$CURRENT_SHA"
    check_contains "$(cat "$GDIR/reload.receipt")" "old_sha256=$CURRENT_SHA"
    check_contains "$(cat "$TMP/log")" "request.launch"
    check_contains "$(cat "$TMP/log")" "request.terminate"
}

test_stock_running_admitted() {
    reset_fixture
    cp -p "$APP/bin/AppSetup.stock" "$APP/bin/AppSetup (deleted)"
    sed "s/^sha256=.*/sha256=$STOCK_SHA/" \
        "$GDIR/appsetup-launch.before" >"$GDIR/before.new"
    mv -f "$GDIR/before.new" "$GDIR/appsetup-launch.before"
    out=$(t_run)
    check_contains "$out" "au-reload: complete"
    check_contains "$(cat "$GDIR/reload.receipt")" "old_sha256=$STOCK_SHA"
}

test_unknown_running_hash_no_dbus() {
    reset_fixture
    cp -p "$CURRENT" "$TMP/unknown"
    printf 'X' | dd of="$TMP/unknown" bs=1 seek=4096 conv=notrunc 2>/dev/null
    cp -p "$TMP/unknown" "$APP/bin/AppSetup (deleted)"
    expect_fail t_run
    [ ! -s "$TMP/log" ] && PASS=$((PASS + 1)) || {
        FAILED=$((FAILED + 1)); printf 'FAIL: DBus touched with unknown old process\n'
    }
}

test_respawn_skips_launch() {
    reset_fixture
    export FAKE_RESPAWN=1
    out=$(t_run)
    check_contains "$out" "au-reload: complete"
    if grep -F "request.launch" "$TMP/log" >/dev/null 2>&1; then
        FAILED=$((FAILED + 1)); printf 'FAIL: launched after respawn\n'
    else
        PASS=$((PASS + 1))
    fi
}

test_wrong_launch_hash_fails() {
    reset_fixture
    export FAKE_LAUNCH_WRONG=1
    expect_fail t_run
    check_contains "$(cat "$GDIR/reload.receipt")" "state=failed"
    check_contains "$(cat "$GDIR/reload.receipt")" "action=disable-bind-and-relaunch-stock"
}

test_duplicate_fails() {
    reset_fixture
    export FAKE_DUPLICATE=1
    expect_fail t_run
    check_contains "$(cat "$GDIR/reload.receipt")" "phase=verify"
}

test_wrong_before_appid_no_dbus() {
    reset_fixture
    sed 's/^appid=60$/appid=5/' "$GDIR/appsetup-launch.before" >"$GDIR/before.new"
    mv -f "$GDIR/before.new" "$GDIR/appsetup-launch.before"
    expect_fail t_run
    [ ! -s "$TMP/log" ] && PASS=$((PASS + 1)) || {
        FAILED=$((FAILED + 1)); printf 'FAIL: DBus touched before validation\n'
    }
}

test_candidate_not_visible_no_dbus() {
    reset_fixture
    cp -p "$APP/bin/AppSetup.stock" "$APP/bin/AppSetup"
    expect_fail t_run
    [ ! -s "$TMP/log" ] && PASS=$((PASS + 1)) || {
        FAILED=$((FAILED + 1)); printf 'FAIL: DBus touched before candidate check\n'
    }
}

test_manager_mismatch_no_mutation() {
    reset_fixture
    export FAKE_ASK_WRONG=1
    expect_fail t_run
    if grep -F "request.terminate" "$TMP/log" >/dev/null 2>&1; then
        FAILED=$((FAILED + 1)); printf 'FAIL: terminate after manager mismatch\n'
    else
        PASS=$((PASS + 1))
    fi
}

test_no_stop_timeout() {
    reset_fixture
    export FAKE_KEEP_OLD=1
    expect_fail t_run
    if grep -F "request.launch" "$TMP/log" >/dev/null 2>&1; then
        FAILED=$((FAILED + 1)); printf 'FAIL: launch while old process survived\n'
    else
        PASS=$((PASS + 1))
    fi
}

test_root_rw_no_dbus() {
    reset_fixture
    printf '/dev/root / ext4 rw,relatime 0 0\n' >"$PROC/mounts"
    expect_fail t_run
    [ ! -s "$TMP/log" ] && PASS=$((PASS + 1)) || {
        FAILED=$((FAILED + 1)); printf 'FAIL: DBus touched with writable root\n'
    }
}

test_target_mount_missing_no_dbus() {
    reset_fixture
    : >"$PROC/self/mountinfo"
    expect_fail t_run
    [ ! -s "$TMP/log" ] && PASS=$((PASS + 1)) || {
        FAILED=$((FAILED + 1)); printf 'FAIL: DBus touched without target mount\n'
    }
}

test_target_mount_rw_no_dbus() {
    reset_fixture
    printf '1 1 0:1 / %s rw,relatime - ext4 /dev/root rw\n' \
        "$APP/bin/AppSetup" >"$PROC/self/mountinfo"
    expect_fail t_run
    [ ! -s "$TMP/log" ] && PASS=$((PASS + 1)) || {
        FAILED=$((FAILED + 1)); printf 'FAIL: DBus touched with writable bind\n'
    }
}

test_wired_missing_no_dbus() {
    reset_fixture
    : >"$PROC/net/tcp"
    expect_fail t_run
    [ ! -s "$TMP/log" ] && PASS=$((PASS + 1)) || {
        FAILED=$((FAILED + 1)); printf 'FAIL: DBus touched without wired listener\n'
    }
}

test_capture_success
test_capture_slash_exe_success
test_capture_slash_missing_receipt_final_failure
test_capture_wrong_predecessor_no_record
test_capture_duplicate_pid_refused
test_capture_missing_pid_refused
test_capture_malformed_cmdline_refused
test_capture_boot_drift_refused
test_capture_no_overwrite
test_reload_slash_exe_uses_recorded_hash
test_launch_success
test_stock_running_admitted
test_unknown_running_hash_no_dbus
test_respawn_skips_launch
test_wrong_launch_hash_fails
test_duplicate_fails
test_wrong_before_appid_no_dbus
test_candidate_not_visible_no_dbus
test_manager_mismatch_no_mutation
test_no_stop_timeout
test_root_rw_no_dbus
test_target_mount_missing_no_dbus
test_target_mount_rw_no_dbus
test_wired_missing_no_dbus

printf 'checks passed=%s failed=%s\n' "$PASS" "$FAILED"
[ "$FAILED" -eq 0 ]
