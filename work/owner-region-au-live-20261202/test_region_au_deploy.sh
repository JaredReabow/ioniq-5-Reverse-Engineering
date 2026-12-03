#!/bin/sh
# Focused synthetic tests for region_au_deploy.sh. Uses a fake mount command,
# fake /proc and a private root. No device, real mount or reboot is touched.
set -u
umask 077
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
TOOL=$HERE/region_au_deploy.sh
STOCK=$HERE/../live-preinstall-20261114/rollback/app/bin/AppSetup
STOCK_SHA=5221ed11a7945eee448c39f8c0a6b52ee2e3130ff8df5fb8b0a9d1c2343200b3
CURRENT_SHA=557239b6b3627bcfdbcf058a13bfe38a1c4917d6896a2c9d3e2047fd79b0d286
PATCHED_SHA=e54af1104d34b9d530567e730525494cc5b021147e8ab5949a4a09c6e9bc646e

if [ ! -f "$STOCK" ]; then
    printf 'SKIP: retained AppSetup stock unavailable\n'
    exit 77
fi

TMP=$(mktemp -d "${TMPDIR:-/tmp}/au-region-shell.XXXXXX") || exit 1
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
cat >"$BIN/stat" <<'EOF'
#!/bin/sh
[ "${1:-}" = -c ] && shift
fmt=$1
path=$2
case $fmt in
    '%u:%g:%a') stat -f '%u:%g:%Lp' "$path" ;;
    '%u') stat -f '%u' "$path" ;;
    '%a') stat -f '%Lp' "$path" ;;
    '%s') stat -f '%z' "$path" ;;
    '%d:%i') stat -f '%d:%i' "$path" ;;
    *) exec /usr/bin/stat "$@" ;;
esac
EOF
cat >"$BIN/mount" <<'EOF'
#!/bin/sh
set -eu
if [ "${1:-}" = --bind ]; then
    src=$2
    tgt=$3
    [ -f "$src" ] && [ -f "$tgt" ] || exit 1
    id=$(cat "$FAKE_ID")
    id=$((id + 1))
    printf '%s\n' "$id" >"$FAKE_ID"
    mkdir -p "$FAKE_SAVE"
    cp -p "$tgt" "$FAKE_SAVE/$id"
    rm -f "$tgt"
    ln "$src" "$tgt"
    printf '%s 1 0:1 / %s rw,relatime - ext4 %s rw\n' "$id" "$tgt" "$src" >>"$FAKE_MOUNTINFO"
    exit 0
fi
if [ "${1:-}" = -o ] && [ "${2:-}" = remount,bind,ro ]; then
    if [ "${FAKE_SIGNAL:-}" = 1 ]; then
        kill -TERM "$PPID" 2>/dev/null || true
        exit 1
    fi
    if [ "${FAKE_FAIL:-}" = remount ]; then exit 1; fi
    tgt=$3
    : >"$FAKE_MOUNTINFO.new"
    while read -r id parent majmin root mnt opts rest; do
        if [ "$mnt" = "$tgt" ]; then
            printf '%s %s %s %s %s ro,relatime %s\n' \
                "$id" "$parent" "$majmin" "$root" "$mnt" "$rest" >>"$FAKE_MOUNTINFO.new"
        else
            printf '%s %s %s %s %s %s %s\n' \
                "$id" "$parent" "$majmin" "$root" "$mnt" "$opts" "$rest" >>"$FAKE_MOUNTINFO.new"
        fi
    done <"$FAKE_MOUNTINFO"
    mv -f "$FAKE_MOUNTINFO.new" "$FAKE_MOUNTINFO"
    exit 0
fi
exit 1
EOF
cat >"$BIN/umount" <<'EOF'
#!/bin/sh
set -eu
[ -n "${FAKE_UMOUNT_LOG:-}" ] && printf '%s\n' "$*" >>"$FAKE_UMOUNT_LOG"
lazy=0
if [ "${1:-}" = -l ]; then
    lazy=1
    shift
fi
tgt=$1
if [ "$lazy" = 1 ] && [ "${FAKE_LAZY:-ok}" = unsupported ]; then
    exit 1
fi
line=
while read -r id parent majmin root mnt opts rest; do
    if [ "$mnt" = "$tgt" ]; then line=$id; break; fi
done <"$FAKE_MOUNTINFO"
[ -n "$line" ] || exit 1
if [ "$lazy" = 1 ] && [ "${FAKE_LAZY:-ok}" = kept ]; then
    exit 0
fi
rm -f "$tgt"
cp -p "$FAKE_SAVE/$line" "$tgt"
if [ "$lazy" = 1 ] && [ "${FAKE_LAZY:-ok}" = wrong-stock ]; then
    printf 'X' | dd of="$tgt" bs=1 seek=4096 conv=notrunc 2>/dev/null
fi
if [ "$lazy" = 1 ] && [ "${FAKE_LAZY:-ok}" = kill ]; then
    rm -rf "$FAKE_PROC/100"
fi
: >"$FAKE_MOUNTINFO.new"
while read -r id parent majmin root mnt opts rest; do
    [ "$mnt" = "$tgt" ] || printf '%s %s %s %s %s %s %s\n' \
        "$id" "$parent" "$majmin" "$root" "$mnt" "$opts" "$rest" >>"$FAKE_MOUNTINFO.new"
done <"$FAKE_MOUNTINFO"
mv -f "$FAKE_MOUNTINFO.new" "$FAKE_MOUNTINFO"
exit 0
EOF
chmod 755 "$BIN/sha256sum" "$BIN/stat" "$BIN/mount" "$BIN/umount"

reset_fixture() {
    rm -rf "$TMP/root" "$TMP/proc"
    ROOT=$TMP/root
    mkdir -p "$ROOT/app/bin" "$ROOT/rw_data"
    mkdir -p "$TMP/proc/self/ns" "$TMP/proc/1/ns" \
        "$TMP/proc/sys/kernel/random" "$TMP/proc/net"
    cp -p "$STOCK" "$ROOT/app/bin/AppSetup"
    chmod 755 "$ROOT/app/bin/AppSetup"
    printf 'fixture-boot-1\n' >"$TMP/proc/sys/kernel/random/boot_id"
    printf '/dev/root / ext4 ro,relatime 0 0\n' >"$TMP/proc/mounts"
    : >"$TMP/proc/self/mountinfo"
    ln -sfn ns1 "$TMP/proc/self/ns/mnt"
    ln -sfn ns1 "$TMP/proc/1/ns/mnt"
    printf ' 0: 01002A0A:0016 00000000:0000 0A 00000000:00000000 00:00000000 00000000 0 0 0\n' \
        >"$TMP/proc/net/tcp"
    : >"$TMP/proc/net/tcp6"
    printf '0\n' >"$TMP/id"
    rm -rf "$TMP/saved"
    export FAKE_ID=$TMP/id
    export FAKE_SAVE=$TMP/saved
    export FAKE_MOUNTINFO=$TMP/proc/self/mountinfo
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
    [ "$(shasum -a 256 "$CURRENT" | cut -d' ' -f1)" = "$CURRENT_SHA" ] ||
        { printf 'fixture current candidate mismatch\n' >&2; exit 1; }
    got=$(shasum -a 256 "$CAND" | cut -d' ' -f1)
    [ "$got" = "$PATCHED_SHA" ] || { printf 'fixture candidate mismatch\n' >&2; exit 1; }
}

t_run() {
    env AU_REGION_TEST_MODE=1 AU_REGION_TEST_UID="$(id -u)" \
        AU_REGION_PROC=$TMP/proc AU_REGION_RW="$ROOT/rw_data" AU_REGION_APP="$ROOT/app" \
        AU_REGION_MOUNT=$BIN/mount AU_REGION_UMOUNT=$BIN/umount \
        AU_REGION_SHA256=$BIN/sha256sum AU_REGION_STAT=$BIN/stat \
        FAKE_FAIL="${FAKE_FAIL:-}" FAKE_SIGNAL="${FAKE_SIGNAL:-}" \
        FAKE_LAZY="${FAKE_LAZY:-}" FAKE_PROC=$TMP/proc \
        FAKE_EXE_SHA_FILE="${FAKE_EXE_SHA_FILE:-}" \
        FAKE_UMOUNT_LOG="${FAKE_UMOUNT_LOG:-}" sh "$TOOL" "$@"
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

test_full_cycle() {
    reset_fixture
    out=$(t_run stage --candidate "$CAND")
    check_contains "$out" "generation=gen-"
    GEN=$(printf '%s\n' "$out" | sed -n 's/^generation=//p')
    out=$(t_run apply --generation "$GEN")
    check_contains "$out" "state=applied"
    out=$(t_run status)
    check_contains "$out" "au_presentation_bound=yes"
    check_contains "$out" "visible_appsetup=$PATCHED_SHA"
    out=$(t_run disable)
    check_contains "$out" "state=disabled"
    check_contains "$out" "visible_appsetup=$STOCK_SHA"
    out=$(t_run restore)
    check_contains "$out" "state=restored"
}

test_wrong_candidate() {
    reset_fixture
    printf 'X' | dd of="$CAND" bs=1 seek=4096 conv=notrunc 2>/dev/null
    expect_fail t_run stage --candidate "$CAND"
}

test_current_candidate_admitted() {
    reset_fixture
    out=$(t_run stage --candidate "$CURRENT")
    check_contains "$out" "candidate=$CURRENT_SHA"
    GEN=$(printf '%s\n' "$out" | sed -n 's/^generation=//p')
    out=$(t_run apply --generation "$GEN")
    check_contains "$out" "candidate=$CURRENT_SHA"
    out=$(t_run status)
    check_contains "$out" "visible_appsetup=$CURRENT_SHA"
    out=$(t_run disable)
    check_contains "$out" "visible_appsetup=$STOCK_SHA"
}

test_current_to_startup_migration() {
    reset_fixture
    out=$(t_run stage --candidate "$CURRENT")
    OLD_GEN=$(printf '%s\n' "$out" | sed -n 's/^generation=//p')
    t_run apply --generation "$OLD_GEN" >/dev/null
    t_run disable --generation "$OLD_GEN" >/dev/null
    out=$(t_run stage --candidate "$CAND")
    NEW_GEN=$(printf '%s\n' "$out" | sed -n 's/^generation=//p')
    out=$(t_run apply --generation "$NEW_GEN")
    check_contains "$out" "candidate=$PATCHED_SHA"
    out=$(t_run status)
    check_contains "$out" "visible_appsetup=$PATCHED_SHA"
    out=$(t_run restore --generation "$NEW_GEN")
    check_contains "$out" "visible_appsetup=$STOCK_SHA"
}

prepare_busy_detach() {
    reset_fixture
    out=$(t_run stage --candidate "$CAND")
    GEN=$(printf '%s\n' "$out" | sed -n 's/^generation=//p')
    t_run apply --generation "$GEN" >/dev/null
    cp -p "$ROOT/app/bin/AppSetup" "$ROOT/app/bin/AppSetup (deleted)"
    mkdir -p "$TMP/proc/100"
    ln -s "$ROOT/app/bin/AppSetup (deleted)" "$TMP/proc/100/exe"
    printf 'APPID=60\000' >"$TMP/proc/100/environ"
    printf '%s\000-cv:5\000-cnt:4\000' "$ROOT/app/bin/AppSetup" \
        >"$TMP/proc/100/cmdline"
}

test_detach_busy_success() {
    prepare_busy_detach
    out=$(t_run disable --detach-busy --generation "$GEN")
    check_contains "$out" "state=disabled generation=$GEN detach=lazy"
    check_contains "$out" "old_pid=100 old_sha256=$PATCHED_SHA"
    out=$(t_run status)
    check_contains "$out" "visible_appsetup=$STOCK_SHA"
    check_contains "$out" "mounts=0"
    check_contains "$(cat "$ROOT/rw_data/owner-region-au/detach.receipt")" "state=detached"
}

test_detach_busy_unsupported() {
    prepare_busy_detach
    FAKE_LAZY=unsupported expect_fail t_run disable --detach-busy --generation "$GEN"
    check_contains "$(cat "$ROOT/rw_data/owner-region-au/detach.receipt")" "detail=lazy-umount-unsupported"
    out=$(t_run status)
    check_contains "$out" "au_presentation_bound=yes"
}

test_detach_busy_foreign_mount() {
    prepare_busy_detach
    cp -p "$STOCK" "$TMP/foreign"
    rm -f "$ROOT/app/bin/AppSetup"
    ln "$TMP/foreign" "$ROOT/app/bin/AppSetup"
    sed 's# - ext4 .* rw$# - ext4 /foreign rw#' "$FAKE_MOUNTINFO" >"$TMP/mountinfo.foreign"
    mv -f "$TMP/mountinfo.foreign" "$FAKE_MOUNTINFO"
    expect_fail t_run disable --detach-busy --generation "$GEN"
    check_contains "$(cat "$ROOT/rw_data/owner-region-au/detach.receipt")" "detail=owned-mount"
}

test_detach_busy_wrong_pid() {
    prepare_busy_detach
    mkdir -p "$TMP/proc/101"
    ln -s "$ROOT/app/bin/AppSetup (deleted)" "$TMP/proc/101/exe"
    printf 'APPID=60\000' >"$TMP/proc/101/environ"
    printf '%s\000-cv:5\000' "$ROOT/app/bin/AppSetup" >"$TMP/proc/101/cmdline"
    expect_fail t_run disable --detach-busy --generation "$GEN"
    check_contains "$(cat "$ROOT/rw_data/owner-region-au/detach.receipt")" "detail=settings-count"
}

test_detach_busy_wrong_hash() {
    prepare_busy_detach
    printf 'X' | dd of="$ROOT/app/bin/AppSetup (deleted)" bs=1 seek=4096 conv=notrunc 2>/dev/null
    expect_fail t_run disable --detach-busy --generation "$GEN"
    check_contains "$(cat "$ROOT/rw_data/owner-region-au/detach.receipt")" "detail=running-hash"
}

test_detach_busy_mount_remains() {
    prepare_busy_detach
    FAKE_LAZY=kept expect_fail t_run disable --detach-busy --generation "$GEN"
    check_contains "$(cat "$ROOT/rw_data/owner-region-au/detach.receipt")" "detail=mount-remains"
}

test_detach_busy_stock_missing() {
    prepare_busy_detach
    FAKE_LAZY=wrong-stock expect_fail t_run disable --detach-busy --generation "$GEN"
    check_contains "$(cat "$ROOT/rw_data/owner-region-au/detach.receipt")" "detail=stock-not-visible"
}

test_detach_busy_process_death() {
    prepare_busy_detach
    FAKE_LAZY=kill expect_fail t_run disable --detach-busy --generation "$GEN"
    check_contains "$(cat "$ROOT/rw_data/owner-region-au/detach.receipt")" "detail=process-death"
}

prepare_reconcile_state() {
    prepare_busy_detach
    mount_id=$(awk '$5 == "'"$ROOT/app/bin/AppSetup"'" {print $1}' "$FAKE_MOUNTINFO")
    old_sha=$(shasum -a 256 "$ROOT/app/bin/AppSetup (deleted)" | cut -d' ' -f1)
    cmdline_sha=$(shasum -a 256 "$TMP/proc/100/cmdline" | cut -d' ' -f1)
    FAKE_PROC=$TMP/proc FAKE_LAZY=ok FAKE_UMOUNT_LOG=$TMP/umount.log \
        "$BIN/umount" -l "$ROOT/app/bin/AppSetup"
    : >"$TMP/umount.log"
    ln -sfn / "$TMP/proc/100/exe"
    cp -p "$ROOT/app/bin/AppSetup (deleted)" "$TMP/live-exe"
    export FAKE_EXE_SHA_FILE=$TMP/live-exe
    export FAKE_UMOUNT_LOG=$TMP/umount.log
    {
        printf 'version=0.7.0\n'
        printf 'state=detach-failed\n'
        printf 'detail=exe-path\n'
        printf 'generation=%s\n' "$GEN"
        printf 'candidate=%s\n' "$PATCHED_SHA"
        printf 'stock=%s\n' "$STOCK_SHA"
        printf 'mount_id=%s\n' "$mount_id"
        printf 'old_pid=100\n'
        printf 'old_sha256=%s\n' "$old_sha"
        printf 'old_cmdline_sha256=%s\n' "$cmdline_sha"
        printf 'old_exe=/\n'
    } >"$ROOT/rw_data/owner-region-au/detach.receipt"
    chmod 600 "$ROOT/rw_data/owner-region-au/detach.receipt"
}

test_reconcile_detach_success() {
    prepare_reconcile_state
    out=$(t_run reconcile-detach --generation "$GEN")
    check_contains "$out" "state=detached-reconciled generation=$GEN"
    check_contains "$out" "old_exe=/"
    check_contains "$(cat "$ROOT/rw_data/owner-region-au/detach.receipt")" "state=detached"
    check_contains "$(cat "$ROOT/rw_data/owner-region-au/receipt")" "state=disabled"
    [ ! -s "$FAKE_UMOUNT_LOG" ] && PASS=$((PASS + 1)) || {
        FAILED=$((FAILED + 1)); printf 'FAIL: reconcile performed second umount\n'
    }
}

test_reconcile_wrong_argv0() {
    prepare_reconcile_state
    printf '/not/AppSetup\000-cv:5\000' >"$TMP/proc/100/cmdline"
    expect_fail t_run reconcile-detach --generation "$GEN"
    check_contains "$(cat "$ROOT/rw_data/owner-region-au/detach.receipt")" "state=detach-refused"
}

test_reconcile_wrong_hash() {
    prepare_reconcile_state
    printf 'X' | dd of="$FAKE_EXE_SHA_FILE" bs=1 seek=4096 conv=notrunc 2>/dev/null
    expect_fail t_run reconcile-detach --generation "$GEN"
    check_contains "$(cat "$ROOT/rw_data/owner-region-au/detach.receipt")" "detail=process-hash"
}

test_reconcile_wrong_appid() {
    prepare_reconcile_state
    printf 'APPID=5\000' >"$TMP/proc/100/environ"
    expect_fail t_run reconcile-detach --generation "$GEN"
    check_contains "$(cat "$ROOT/rw_data/owner-region-au/detach.receipt")" "detail=appid"
}

test_reconcile_duplicates() {
    prepare_reconcile_state
    mkdir -p "$TMP/proc/101"
    printf '%s\000-cv:5\000' "$ROOT/app/bin/AppSetup" >"$TMP/proc/101/cmdline"
    expect_fail t_run reconcile-detach --generation "$GEN"
    check_contains "$(cat "$ROOT/rw_data/owner-region-au/detach.receipt")" "detail=settings-count"
}

test_reconcile_stale_pid() {
    prepare_reconcile_state
    sed 's/^old_pid=.*/old_pid=999/' "$ROOT/rw_data/owner-region-au/detach.receipt" \
        >"$TMP/detach.new"
    mv -f "$TMP/detach.new" "$ROOT/rw_data/owner-region-au/detach.receipt"
    chmod 600 "$ROOT/rw_data/owner-region-au/detach.receipt"
    expect_fail t_run reconcile-detach --generation "$GEN"
    check_contains "$(cat "$ROOT/rw_data/owner-region-au/detach.receipt")" "detail=stale-pid"
}

test_reconcile_cmdline_drift() {
    prepare_reconcile_state
    printf '%s\000-cv:12\000' "$ROOT/app/bin/AppSetup" >"$TMP/proc/100/cmdline"
    expect_fail t_run reconcile-detach --generation "$GEN"
    check_contains "$(cat "$ROOT/rw_data/owner-region-au/detach.receipt")" "detail=cmdline-drift"
}

test_symlink_candidate() {
    reset_fixture
    ln -s "$CAND" "$TMP/candidate-link"
    expect_fail t_run stage --candidate "$TMP/candidate-link"
}

test_symlink_target() {
    reset_fixture
    mv "$ROOT/app/bin/AppSetup" "$TMP/stock-real"
    ln -s "$TMP/stock-real" "$ROOT/app/bin/AppSetup"
    expect_fail t_run stage --candidate "$CAND"
}

test_wrong_stock_hash() {
    reset_fixture
    printf 'X' | dd of="$ROOT/app/bin/AppSetup" bs=1 seek=4096 conv=notrunc 2>/dev/null
    expect_fail t_run stage --candidate "$CAND"
}

test_candidate_size() {
    reset_fixture
    cp -p "$CAND" "$TMP/short"
    truncate -s 1024 "$TMP/short" 2>/dev/null || {
        dd if=/dev/zero of="$TMP/short" bs=1024 count=1 2>/dev/null
    }
    expect_fail t_run stage --candidate "$TMP/short"
}

test_foreign_mount() {
    reset_fixture
    out=$(t_run stage --candidate "$CAND")
    GEN=$(printf '%s\n' "$out" | sed -n 's/^generation=//p')
    printf '99 1 0:1 / %s ro - ext4 /foreign rw\n' "$ROOT/app/bin/AppSetup" >>"$FAKE_MOUNTINFO"
    expect_fail t_run apply --generation "$GEN"
    out=$(t_run status)
    check_contains "$out" "mounts=1"
    check_contains "$out" "au_presentation_bound=no"
}

test_root_not_ro() {
    reset_fixture
    printf '/dev/root / ext4 rw,relatime 0 0\n' >"$TMP/proc/mounts"
    expect_fail t_run stage --candidate "$CAND"
}

test_namespace_mismatch() {
    reset_fixture
    ln -sfn ns2 "$TMP/proc/1/ns/mnt"
    expect_fail t_run stage --candidate "$CAND"
}

test_wired_recovery_absent() {
    reset_fixture
    : >"$TMP/proc/net/tcp"
    expect_fail t_run stage --candidate "$CAND"
}

test_failed_remount_reentry() {
    reset_fixture
    out=$(t_run stage --candidate "$CAND")
    GEN=$(printf '%s\n' "$out" | sed -n 's/^generation=//p')
    FAKE_FAIL=remount expect_fail t_run apply --generation "$GEN"
    out=$(t_run status)
    check_contains "$out" "mounts=0"
    check_contains "$out" "visible_appsetup=$STOCK_SHA"
    out=$(t_run apply --generation "$GEN")
    check_contains "$out" "state=applied"
    out=$(t_run status)
    check_contains "$out" "au_presentation_bound=yes"
}

test_signal_rolls_back_writable_bind() {
    reset_fixture
    out=$(t_run stage --candidate "$CAND")
    GEN=$(printf '%s\n' "$out" | sed -n 's/^generation=//p')
    FAKE_SIGNAL=1 expect_fail t_run apply --generation "$GEN"
    out=$(t_run status)
    check_contains "$out" "mounts=0"
    check_contains "$out" "visible_appsetup=$STOCK_SHA"
}

test_status_absent() {
    reset_fixture
    out=$(t_run status)
    check_contains "$out" "state=absent"
    check_contains "$out" "au_presentation_bound=no"
}

test_adopt_unjournaled_owned_mount() {
    reset_fixture
    out=$(t_run stage --candidate "$CAND")
    GEN=$(printf '%s\n' "$out" | sed -n 's/^generation=//p')
    SAVED=$TMP/stock-saved
    cp -p "$ROOT/app/bin/AppSetup" "$SAVED"
    rm -f "$ROOT/app/bin/AppSetup"
    ln "$ROOT/rw_data/owner-region-au/$GEN/appsetup/candidate" "$ROOT/app/bin/AppSetup"
    printf '50 1 0:1 / %s ro - ext4 %s rw\n' "$ROOT/app/bin/AppSetup" \
        "$ROOT/rw_data/owner-region-au/$GEN/appsetup/candidate" >>"$FAKE_MOUNTINFO"
    out=$(t_run apply --generation "$GEN")
    check_contains "$out" "state=applied"
}

test_disable_without_wired_listener() {
    reset_fixture
    out=$(t_run stage --candidate "$CAND")
    GEN=$(printf '%s\n' "$out" | sed -n 's/^generation=//p')
    t_run apply --generation "$GEN" >/dev/null
    : >"$TMP/proc/net/tcp"
    out=$(t_run disable)
    check_contains "$out" "state=disabled"
}

test_full_cycle
test_wrong_candidate
test_current_candidate_admitted
test_current_to_startup_migration
test_detach_busy_success
test_detach_busy_unsupported
test_detach_busy_foreign_mount
test_detach_busy_wrong_pid
test_detach_busy_wrong_hash
test_detach_busy_mount_remains
test_detach_busy_stock_missing
test_detach_busy_process_death
test_reconcile_detach_success
test_reconcile_wrong_argv0
test_reconcile_wrong_hash
test_reconcile_wrong_appid
test_reconcile_duplicates
test_reconcile_stale_pid
test_reconcile_cmdline_drift
test_symlink_candidate
test_symlink_target
test_wrong_stock_hash
test_candidate_size
test_foreign_mount
test_root_not_ro
test_namespace_mismatch
test_wired_recovery_absent
test_failed_remount_reentry
test_signal_rolls_back_writable_bind
test_status_absent
test_adopt_unjournaled_owned_mount
test_disable_without_wired_listener

printf 'checks passed=%s failed=%s\n' "$PASS" "$FAILED"
[ "$FAILED" -eq 0 ]
