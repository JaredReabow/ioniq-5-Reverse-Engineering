#!/bin/sh
# Focused synthetic tests for the source-only per-boot AU transaction.
# No device, real mount, reboot, service or rootfs is touched.
set -u
umask 077
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
TOOL=$HERE/region_au_persist.sh
DEPLOY=$HERE/region_au_deploy.sh
STOCK=$HERE/../live-preinstall-20261114/rollback/app/bin/AppSetup
STOCK_SHA=5221ed11a7945eee448c39f8c0a6b52ee2e3130ff8df5fb8b0a9d1c2343200b3
CURRENT_SHA=557239b6b3627bcfdbcf058a13bfe38a1c4917d6896a2c9d3e2047fd79b0d286
PATCHED_SHA=e54af1104d34b9d530567e730525494cc5b021147e8ab5949a4a09c6e9bc646e

if [ ! -f "$STOCK" ]; then
    printf 'SKIP: retained AppSetup stock unavailable\n'
    exit 77
fi

TMP=$(mktemp -d "${TMPDIR:-/tmp}/au-persist.XXXXXX") || exit 1
trap 'rm -rf "$TMP"' EXIT HUP INT TERM
BIN=$TMP/bin
mkdir -p "$BIN"

cat >"$BIN/sha256sum" <<'EOF'
#!/bin/sh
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
    printf '%s 1 0:1 / %s rw,relatime - ext4 %s rw\n' \
        "$id" "$tgt" "$src" >>"$FAKE_MOUNTINFO"
    exit 0
fi
if [ "${1:-}" = -o ] && [ "${2:-}" = remount,bind,ro ]; then
    tgt=$3
    : >"$FAKE_MOUNTINFO.new"
    while read -r id parent majmin root mnt opts rest; do
        if [ "$mnt" = "$tgt" ]; then
            printf '%s %s %s %s %s ro,relatime %s\n' \
                "$id" "$parent" "$majmin" "$root" "$mnt" "$rest" \
                >>"$FAKE_MOUNTINFO.new"
        else
            printf '%s %s %s %s %s %s %s\n' \
                "$id" "$parent" "$majmin" "$root" "$mnt" "$opts" "$rest" \
                >>"$FAKE_MOUNTINFO.new"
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
[ "${1:-}" = -l ] && shift
[ "${AU_PERSIST_TEST_MODE:-0}" = 1 ]  # only accepted under fixture mode
tgt=$1
line=
while read -r id parent majmin root mnt opts rest; do
    if [ "$mnt" = "$tgt" ]; then line=$id; break; fi
done <"$FAKE_MOUNTINFO"
[ -n "$line" ] || exit 1
rm -f "$tgt"
cp -p "$FAKE_SAVE/$line" "$tgt"
: >"$FAKE_MOUNTINFO.new"
while read -r id parent majmin root mnt opts rest; do
    [ "$mnt" = "$tgt" ] || printf '%s %s %s %s %s %s %s\n' \
        "$id" "$parent" "$majmin" "$root" "$mnt" "$opts" "$rest" \
        >>"$FAKE_MOUNTINFO.new"
done <"$FAKE_MOUNTINFO"
mv -f "$FAKE_MOUNTINFO.new" "$FAKE_MOUNTINFO"
exit 0
EOF
chmod 755 "$BIN/sha256sum" "$BIN/stat" "$BIN/mount" "$BIN/umount"

RELOAD=$BIN/reload
cat >"$RELOAD" <<'EOF'
#!/bin/sh
set -eu
printf '%s\n' "$*" >>"$RELOAD_LOG"
target=$FAKE_APP/bin/AppSetup
mounts=0
if [ -f "$FAKE_MOUNTINFO" ]; then
    mounts=$(grep -F " $target " "$FAKE_MOUNTINFO" | wc -l | tr -d ' ')
fi
case " $* " in
    *" --capture "*)
        [ "$mounts" = 0 ] || { echo "capture after bind" >&2; exit 41; }
        ;;
    *)
        [ "$mounts" = 1 ] || { echo "reload before bind" >&2; exit 42; }
        ;;
esac
exit 0
EOF
chmod 700 "$RELOAD"
RELOAD_SHA=$("$BIN/sha256sum" "$RELOAD" | cut -d' ' -f1)

reset_fixture() {
    rm -rf "$TMP/root" "$TMP/proc" "$TMP/saved" "$TMP/id" "$TMP/reload.log"
    ROOT=$TMP/root
    mkdir -p "$ROOT/app/bin" "$ROOT/rw_data"
    mkdir -p "$TMP/proc/self/ns" "$TMP/proc/1/ns" \
        "$TMP/proc/sys/kernel/random" "$TMP/proc/net"
    cp -p "$STOCK" "$ROOT/app/bin/AppSetup"
    chmod 755 "$ROOT/app/bin/AppSetup"
    printf 'boot-0001\n' >"$TMP/proc/sys/kernel/random/boot_id"
    printf '/dev/root / ext4 ro,relatime 0 0\n' >"$TMP/proc/mounts"
    : >"$TMP/proc/self/mountinfo"
    ln -sfn ns1 "$TMP/proc/self/ns/mnt"
    ln -sfn ns1 "$TMP/proc/1/ns/mnt"
    printf ' 0: 01002A0A:0016 00000000:0000 0A 00000000:00000000 00:00000000 00000000 0 0 0\n' \
        >"$TMP/proc/net/tcp"
    : >"$TMP/proc/net/tcp6"
    printf '0\n' >"$TMP/id"
    : >"$TMP/reload.log"
    export FAKE_ID=$TMP/id
    export FAKE_SAVE=$TMP/saved
    export FAKE_MOUNTINFO=$TMP/proc/self/mountinfo
    export FAKE_APP=$ROOT/app
    export RELOAD_LOG=$TMP/reload.log
    CURRENT=$TMP/AppSetup-current
    CANDIDATE=$TMP/AppSetup-AU
    cp -p "$STOCK" "$CURRENT"
    printf '\276\014\000\000\000' |
        dd of="$CURRENT" bs=1 seek=$((0x29D7F7)) conv=notrunc 2>/dev/null
    printf '\061\300\220\220\220' |
        dd of="$CURRENT" bs=1 seek=$((0x29D819)) conv=notrunc 2>/dev/null
    cp -p "$CURRENT" "$CANDIDATE"
    printf '\123\137\152\014\130' |
        dd of="$CANDIDATE" bs=1 seek=$((0x2D6EFC)) conv=notrunc 2>/dev/null
    chmod 700 "$CURRENT" "$CANDIDATE"
    [ "$("$BIN/sha256sum" "$CURRENT" | cut -d' ' -f1)" = "$CURRENT_SHA" ] ||
        { printf 'fixture current candidate mismatch\n' >&2; exit 1; }
    [ "$("$BIN/sha256sum" "$CANDIDATE" | cut -d' ' -f1)" = "$PATCHED_SHA" ] ||
        { printf 'fixture candidate mismatch\n' >&2; exit 1; }
}

set_fixture_env() {
    export AU_PERSIST_TEST_MODE=1
    export AU_PERSIST_TEST_UID="$(id -u)"
    export AU_PERSIST_TEST_RELOAD_SHA=$RELOAD_SHA
    export AU_PERSIST_PROC=$TMP/proc
    export AU_PERSIST_RW=$ROOT/rw_data
    export AU_PERSIST_APP=$ROOT/app
    export AU_PERSIST_DEPLOY=$DEPLOY
    export AU_PERSIST_RELOAD=$RELOAD
    export AU_PERSIST_CANDIDATE=$CANDIDATE
    export AU_PERSIST_SHA256=$BIN/sha256sum
    export AU_REGION_TEST_MODE=1
    export AU_REGION_TEST_UID="$(id -u)"
    export AU_REGION_PROC=$TMP/proc
    export AU_REGION_RW=$ROOT/rw_data
    export AU_REGION_APP=$ROOT/app
    export AU_REGION_MOUNT=$BIN/mount
    export AU_REGION_UMOUNT=$BIN/umount
    export AU_REGION_SHA256=$BIN/sha256sum
    export AU_REGION_STAT=$BIN/stat
    export FAKE_ID=$TMP/id
    export FAKE_SAVE=$TMP/saved
    export FAKE_MOUNTINFO=$TMP/proc/self/mountinfo
    export FAKE_APP=$ROOT/app
    export RELOAD_LOG=$TMP/reload.log
}

t_run() {
    set_fixture_env
    sh "$TOOL" "$@"
}

t_deploy() {
    env AU_REGION_TEST_MODE=1 AU_REGION_TEST_UID="$(id -u)" \
        AU_REGION_PROC=$TMP/proc AU_REGION_RW="$ROOT/rw_data" \
        AU_REGION_APP="$ROOT/app" AU_REGION_MOUNT=$BIN/mount \
        AU_REGION_UMOUNT=$BIN/umount AU_REGION_SHA256=$BIN/sha256sum \
        AU_REGION_STAT=$BIN/stat FAKE_ID=$FAKE_ID FAKE_SAVE=$FAKE_SAVE \
        FAKE_MOUNTINFO=$FAKE_MOUNTINFO \
        sh "$DEPLOY" "$@"
}

status() {
    t_run status
}

generation_count() {
    find "$ROOT/rw_data/owner-region-au" -maxdepth 1 -type d -name 'gen-*' \
        2>/dev/null | wc -l | tr -d ' '
}

mount_id() {
    grep -F " $ROOT/app/bin/AppSetup " "$FAKE_MOUNTINFO" |
        sed -n '1s/ .*//p'
}

make_running_appsetup() {
    mkdir -p "$TMP/proc/4242"
    ln -s "$ROOT/app/bin/AppSetup" "$TMP/proc/4242/exe"
    printf 'APPID=60\000' >"$TMP/proc/4242/environ"
    printf '%s\000-cv:5\000' "$ROOT/app/bin/AppSetup" \
        >"$TMP/proc/4242/cmdline"
}

PASS=0
FAILED=0
check() {
    description=$1
    shift
    if "$@"; then
        PASS=$((PASS + 1))
    else
        FAILED=$((FAILED + 1))
        printf 'FAIL: %s\n' "$description"
    fi
}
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
receipt_has() {
    grep -F -- "$1" "$ROOT/rw_data/owner-region-au/persist/v0.7.1/boot.receipt" \
        >/dev/null 2>&1
}

test_stock_boot_and_idempotence() {
    reset_fixture
    out=$(t_run boot --candidate "$CANDIDATE")
    check_contains "$out" "state=applied"
    check_contains "$out" "action=fresh-boot"
    check_contains "$out" "visible_appsetup=$PATCHED_SHA"
    GEN1=$(printf '%s\n' "$out" | sed -n 's/^generation=//p')
    MID1=$(mount_id)
    COUNT1=$(generation_count)
    mv "$CANDIDATE" "$TMP/candidate.saved"
    out=$(t_run boot --candidate "$CANDIDATE")
    mv "$TMP/candidate.saved" "$CANDIDATE"
    check_contains "$out" "state=already-au"
    check_contains "$out" "generation=$GEN1"
    check "idempotent generation count" test "$(generation_count)" = "$COUNT1"
    check "idempotent read-only mount id" test "$(mount_id)" = "$MID1"
    out=$(status)
    check_contains "$out" "mounts=1"
    check_contains "$out" "mount_ro=yes"
    check_contains "$out" "root_ro=yes"
    check_contains "$out" "wired_recovery=yes"
    check "one bind" test "$(printf '%s\n' "$out" | sed -n 's/^mounts=//p')" = 1
    check "stock preimage preserved" test \
        "$("$BIN/sha256sum" \
        "$ROOT/rw_data/owner-region-au/$GEN1/appsetup/stock" | cut -d' ' -f1)" \
        = "$STOCK_SHA"
}

test_fresh_boot_id() {
    reset_fixture
    out=$(t_run boot --candidate "$CANDIDATE")
    GEN1=$(printf '%s\n' "$out" | sed -n 's/^generation=//p')
    env FAKE_ID=$FAKE_ID FAKE_SAVE=$FAKE_SAVE FAKE_MOUNTINFO=$FAKE_MOUNTINFO \
        AU_PERSIST_TEST_MODE=1 "$BIN/umount" "$ROOT/app/bin/AppSetup"
    printf 'boot-0002\n' >"$TMP/proc/sys/kernel/random/boot_id"
    out=$(t_run boot --candidate "$CANDIDATE")
    GEN2=$(printf '%s\n' "$out" | sed -n 's/^generation=//p')
    check_contains "$out" "state=applied"
    check_contains "$out" "boot=boot-0002"
    check "fresh boot generation changed" test "$GEN2" != "$GEN1"
    check_contains "$(status)" "visible_appsetup=$PATCHED_SHA"
}

test_prior_candidate_migration() {
    reset_fixture
    out=$(t_deploy stage --candidate "$CURRENT")
    OLD_GEN=$(printf '%s\n' "$out" | sed -n 's/^generation=//p')
    t_deploy apply --generation "$OLD_GEN" >/dev/null
    out=$(t_run boot --candidate "$CANDIDATE")
    check_contains "$out" "state=applied"
    check_contains "$out" "action=migrate-prior-candidate"
    check_contains "$out" "visible_appsetup=$PATCHED_SHA"
    check "prior generation replaced" test "$(generation_count)" -ge 2
    check "migration leaves one bind" test \
        "$(status | sed -n 's/^mounts=//p')" = 1
}

test_appsetup_only_reload() {
    reset_fixture
    make_running_appsetup
    out=$(t_run boot --candidate "$CANDIDATE" --reload-appsetup)
    check_contains "$out" "state=applied"
    check_contains "$out" "action=fresh-boot-with-appsetup-reload"
    check "reload helper called twice" test "$(wc -l <"$TMP/reload.log" | tr -d ' ')" = 2
    check "capture precedes bind" grep -F -- "--capture" "$TMP/reload.log" >/dev/null
    check "only AppSetup target is bound" test \
        "$(status | sed -n 's/^mounts=//p')" = 1
}

test_missing_recovery_refusal() {
    reset_fixture
    : >"$TMP/proc/net/tcp"
    expect_fail t_run boot --candidate "$CANDIDATE"
    check "refusal receipt recovery" receipt_has "detail=wired-recovery"
    check "refusal does not stage" test "$(generation_count)" = 0
    check "refusal leaves stock" test \
        "$("$BIN/sha256sum" "$ROOT/app/bin/AppSetup" | cut -d' ' -f1)" = "$STOCK_SHA"
}

test_hash_mismatch_refusal() {
    reset_fixture
    printf 'X' | dd of="$CANDIDATE" bs=1 seek=4096 conv=notrunc 2>/dev/null
    expect_fail t_run boot --candidate "$CANDIDATE"
    check "refusal receipt hash" receipt_has "detail=candidate-hash"
    check "hash refusal does not stage" test "$(generation_count)" = 0
    check "hash refusal leaves stock" test \
        "$("$BIN/sha256sum" "$ROOT/app/bin/AppSetup" | cut -d' ' -f1)" = "$STOCK_SHA"
}

test_rollback() {
    reset_fixture
    t_run boot --candidate "$CANDIDATE" >/dev/null
    out=$(t_run rollback)
    check_contains "$out" "state=rolled-back"
    check_contains "$out" "visible_appsetup=$STOCK_SHA"
    check "rollback removes bind" test \
        "$(status | sed -n 's/^mounts=//p')" = 0
    check "rollback preserves stock" test \
        "$("$BIN/sha256sum" "$ROOT/app/bin/AppSetup" | cut -d' ' -f1)" = "$STOCK_SHA"
    out=$(t_run rollback)
    check_contains "$out" "action=rollback-idempotent"
}

test_loader_hook_pin() {
    reset_fixture
    actual=$(sha256sum "$HERE/region_au_persist.sh" | cut -d' ' -f1)
    pinned=$(sed -n 's/^EXPECTED_SHA=//p' "$HERE/region_au_loader_hook.sh")
    check "hook pins final transaction bytes" test "$actual" = "$pinned"
    HOOK=$TMP/hook
    mkdir -p "$HOOK"
    cp -p "$HERE/region_au_loader_hook.sh" "$HOOK/"
    cp -p "$HERE/region_au_persist.sh" "$HOOK/"
    set_fixture_env
    out=$(sh "$HOOK/region_au_loader_hook.sh" --candidate "$CANDIDATE")
    check_contains "$out" "state=applied"
    reset_fixture
    HOOK=$TMP/hook
    printf '\n# drift\n' >>"$HOOK/region_au_persist.sh"
    set_fixture_env
    expect_fail sh "$HOOK/region_au_loader_hook.sh" --candidate "$CANDIDATE"
    check "hash-pinned hook leaves stock" test \
        "$("$BIN/sha256sum" "$ROOT/app/bin/AppSetup" | cut -d' ' -f1)" = "$STOCK_SHA"
}

test_stock_boot_and_idempotence
test_fresh_boot_id
test_prior_candidate_migration
test_appsetup_only_reload
test_missing_recovery_refusal
test_hash_mismatch_refusal
test_rollback
test_loader_hook_pin

printf 'checks passed=%s failed=%s\n' "$PASS" "$FAILED"
[ "$FAILED" -eq 0 ]
