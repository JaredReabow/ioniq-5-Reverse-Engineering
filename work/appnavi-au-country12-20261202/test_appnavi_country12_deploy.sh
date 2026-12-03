#!/bin/sh
set -eu
umask 077
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
TOOL=$HERE/appnavi_country12_deploy.sh

if grep -F 'awk -v' "$TOOL" >/dev/null 2>&1; then
    printf 'FAIL: target deploy helper uses unsupported BusyBox awk -v\n'
    exit 1
fi
TMP=$(mktemp -d "${TMPDIR:-/tmp}/appnavi-deploy.XXXXXX") || exit 1
trap 'rm -rf "$TMP"' 0 HUP INT TERM
PASS=0
FAILED=0
check_eq() { if [ "$1" = "$2" ]; then PASS=$((PASS + 1)); else FAILED=$((FAILED + 1)); printf 'FAIL expected=[%s] actual=[%s]\n' "$2" "$1"; fi; }
check_has() { if printf '%s\n' "$1" | grep -F -- "$2" >/dev/null 2>&1; then PASS=$((PASS + 1)); else FAILED=$((FAILED + 1)); printf 'FAIL missing=[%s]\n' "$2"; fi; }
refuse() { if "$@" >"$TMP/out" 2>"$TMP/err"; then FAILED=$((FAILED + 1)); printf 'FAIL unexpectedly accepted: %s\n' "$*"; else PASS=$((PASS + 1)); fi; }
fail_test() { FAILED=$((FAILED + 1)); printf 'FAIL: %s\n' "$1"; }

make_image() {
    printf '%s\n' "$3" >"$1"
}

profile_values() {
    case $1 in
        eu-260128)
            SIZE=143718392
            STOCK_SHA=62d6e0b3119b99b3fe322ec3bbe03366e9f71ed40dc18b0323d2a9da0e7fa1a3
            CANDIDATE_SHA=504e7bdd20a6f7c89d3821f089762bf3f2e10e98c80611d646cb8bf522fa90cf
            STOCK_LABEL=EU-stock
            CANDIDATE_LABEL=EU-candidate
            ;;
        au-260319)
            SIZE=143903376
            STOCK_SHA=c3f604730b398f6b338684094d88e9842dda11d66662b253d00fe4fe046ff3c4
            CANDIDATE_SHA=7585c9bb092c2626a0af1fc3d4103876155829f7fcb3a8d2883b4ba4bf015181
            STOCK_LABEL=AU-stock
            CANDIDATE_LABEL=AU-candidate
            ;;
        *) fail_test "unknown profile fixture: $1"; return 1 ;;
    esac
}

reset_fixture() {
    FIXTURE_PROFILE=${1:-eu-260128}
    rm -rf "$TMP/root" "$TMP/bin"
    ROOT=$TMP/root; PROC=$ROOT/proc; RW=$ROOT/rw_data; APP=$ROOT/app
    mkdir -p "$PROC/self/ns" "$PROC/1/ns" "$PROC/net" "$PROC/sys/kernel/random" "$RW" "$APP/bin" "$TMP/bin"
    profile_values "$FIXTURE_PROFILE"
    make_image "$APP/bin/AppNavi" "$SIZE" "$STOCK_LABEL"
    make_image "$ROOT/candidate" "$SIZE" "$CANDIDATE_LABEL"
    chmod 755 "$APP/bin/AppNavi" "$ROOT/candidate"
    ln -s mnt-fixture "$PROC/self/ns/mnt"; ln -s mnt-fixture "$PROC/1/ns/mnt"
    printf '/dev/root / ext4 ro,relatime 0 0\n' >"$PROC/mounts"
    : >"$PROC/self/mountinfo"
    printf 'boot-fixture\n' >"$PROC/sys/kernel/random/boot_id"
    printf ' 0: 01002A0A:0016 00000000:0000 0A 0 0 0 0 0 0\n' >"$PROC/net/tcp"
    : >"$PROC/net/tcp6"
    UNDERLYING=$ROOT/underlying; : >"$ROOT/mount-log"
    STAT_REAL=$(command -v stat); SHA_REAL=$(command -v shasum || command -v sha256sum)
    cat >"$TMP/bin/stat" <<'EOF'
#!/bin/sh
format=$2; file=$3
if [ "$format" = %s ]; then
    case $(head -n 1 "$file" 2>/dev/null || true) in
        EU-stock|EU-candidate) echo 143718392; exit 0 ;;
        AU-stock|AU-candidate) echo 143903376; exit 0 ;;
    esac
fi
if [ "$(uname -s)" = Darwin ]; then
    case $format in
        %u) exec "$APPNAVI_STAT_REAL" -f '%u' "$file" ;;
        %a) exec "$APPNAVI_STAT_REAL" -f '%Lp' "$file" ;;
        %s) exec "$APPNAVI_STAT_REAL" -f '%z' "$file" ;;
        %d:%i) exec "$APPNAVI_STAT_REAL" -f '%d:%i' "$file" ;;
    esac
fi
exec "$APPNAVI_STAT_REAL" -c "$format" "$file"
EOF
    cat >"$TMP/bin/sha256sum" <<'EOF'
#!/bin/sh
label=$(head -n 1 "$1" 2>/dev/null || true)
case $label in
    EU-stock) digest=62d6e0b3119b99b3fe322ec3bbe03366e9f71ed40dc18b0323d2a9da0e7fa1a3 ;;
    EU-candidate) digest=504e7bdd20a6f7c89d3821f089762bf3f2e10e98c80611d646cb8bf522fa90cf ;;
    AU-stock) digest=c3f604730b398f6b338684094d88e9842dda11d66662b253d00fe4fe046ff3c4 ;;
    AU-candidate) digest=7585c9bb092c2626a0af1fc3d4103876155829f7fcb3a8d2883b4ba4bf015181 ;;
    *) case "$APPNAVI_SHA_REAL" in */shasum) exec "$APPNAVI_SHA_REAL" -a 256 "$@" ;; *) exec "$APPNAVI_SHA_REAL" "$@" ;; esac ;;
esac
printf '%s  %s\n' "$digest" "$1"
EOF
    cat >"$TMP/bin/mount" <<'EOF'
#!/bin/sh
set -eu
if [ "${1:-}" = --bind ]; then
    source=$2; target=$3
    cp -p "$target" "$APPNAVI_UNDERLYING"
    rm -f "$target"; ln "$source" "$target"
    printf '200 1 0:2 /candidate %s rw,relatime - ext4 %s rw\n' "$target" "$source" >"$APPNAVI_MOUNTINFO"
    printf 'bind\n' >>"$APPNAVI_MOUNT_LOG"
    exit 0
fi
if [ "${1:-}" = -o ] && [ "${2:-}" = remount,bind,ro ]; then
    printf 'remount\n' >>"$APPNAVI_MOUNT_LOG"
    [ "${APPNAVI_FAIL_REMOUNT:-0}" = 0 ] || exit 1
    sed 's/ rw,relatime / ro,relatime /' "$APPNAVI_MOUNTINFO" >"$APPNAVI_MOUNTINFO.new"
    mv "$APPNAVI_MOUNTINFO.new" "$APPNAVI_MOUNTINFO"
    exit 0
fi
exit 2
EOF
    cat >"$TMP/bin/umount" <<'EOF'
#!/bin/sh
set -eu
rm -f "$1"
cp -p "$APPNAVI_UNDERLYING" "$1"
: >"$APPNAVI_MOUNTINFO"
printf 'umount\n' >>"$APPNAVI_MOUNT_LOG"
EOF
    chmod 755 "$TMP/bin/stat" "$TMP/bin/sha256sum" "$TMP/bin/mount" "$TMP/bin/umount"
    export APPNAVI_TEST_MODE=1 APPNAVI_TEST_UID="$(id -u)"
    export APPNAVI_PROC=$PROC APPNAVI_RW=$RW APPNAVI_APP=$APP
    export APPNAVI_STAT="$TMP/bin/stat" APPNAVI_STAT_REAL=$STAT_REAL
    export APPNAVI_SHA256="$TMP/bin/sha256sum" APPNAVI_SHA_REAL=$SHA_REAL
    export APPNAVI_MOUNT="$TMP/bin/mount" APPNAVI_UMOUNT="$TMP/bin/umount"
    export APPNAVI_UNDERLYING=$UNDERLYING APPNAVI_MOUNTINFO="$PROC/self/mountinfo"
    export APPNAVI_MOUNT_LOG="$ROOT/mount-log" APPNAVI_FAIL_REMOUNT=0
}

run() { sh "$TOOL" "$@"; }
stage() {
    output=$(run stage --candidate "$ROOT/candidate")
    GEN=$(printf '%s\n' "$output" | sed -n 's/^generation=//p')
    STAGED_PROFILE=$(printf '%s\n' "$output" | sed -n 's/^profile=//p')
    GDIR=$RW/appnavi-au-country12/$GEN
    [ -n "$GEN" ] && [ "$STAGED_PROFILE" = "$FIXTURE_PROFILE" ]
}
digest() { "$TMP/bin/sha256sum" "$1" | cut -d' ' -f1; }
real_digest() { shasum -a 256 "$1" | cut -d' ' -f1; }
seal_generation() {
    printf '%s %s\n' "$GEN" "$(real_digest "$GDIR/manifest")" >"$GDIR/.complete"
}

test_install_idempotence_disable_restore() {
    reset_fixture eu-260128; stage
    check_has "$(cat "$GDIR/manifest")" 'profile=eu-260128'
    check_has "$(cat "$RW/appnavi-au-country12/receipt")" 'profile=eu-260128'
    check_eq "$(digest "$GDIR/appnavi/stock")" "$STOCK_SHA"
    check_eq "$(digest "$GDIR/appnavi/candidate")" "$CANDIDATE_SHA"
    out=$(run apply --generation "$GEN"); check_has "$out" 'state=applied generation='
    check_has "$out" 'profile=eu-260128'
    check_eq "$(digest "$APP/bin/AppNavi")" "$CANDIDATE_SHA"
    check_has "$(cat "$PROC/self/mountinfo")" ' ro,relatime '
    check_has "$(cat "$GDIR/journal/appnavi.intent")" 'profile=eu-260128'
    out=$(run apply --generation "$GEN"); check_has "$out" 'state=applied'
    check_eq "$(wc -l <"$ROOT/mount-log" | tr -d ' ')" 2
    out=$(run disable --generation "$GEN"); check_has "$out" 'state=disabled'
    check_eq "$(digest "$APP/bin/AppNavi")" "$STOCK_SHA"
    check_eq "$(wc -l <"$PROC/self/mountinfo" | tr -d ' ')" 0
    out=$(run apply --generation "$GEN"); check_has "$out" 'state=applied'
    out=$(run restore --generation "$GEN"); check_has "$out" 'state=restored'
    check_eq "$(digest "$APP/bin/AppNavi")" "$STOCK_SHA"
    check_eq "$(digest "$GDIR/appnavi/stock")" "$STOCK_SHA"
}

test_au_profile_install_and_restore() {
    reset_fixture au-260319; stage
    check_has "$(run status)" 'profile=au-260319'
    out=$(run apply --generation "$GEN")
    check_has "$out" 'profile=au-260319'
    check_eq "$(digest "$APP/bin/AppNavi")" "$CANDIDATE_SHA"
    out=$(run restore --generation "$GEN")
    check_has "$out" 'profile=au-260319'
    check_eq "$(digest "$APP/bin/AppNavi")" "$STOCK_SHA"
}

test_hash_admission() {
    reset_fixture; make_image "$ROOT/candidate" "$SIZE" unknown-candidate
    refuse run stage --candidate "$ROOT/candidate"
    reset_fixture; make_image "$APP/bin/AppNavi" "$SIZE" unknown-stock
    refuse run stage --candidate "$ROOT/candidate"
}

test_cross_profile_stage_refused() {
    reset_fixture eu-260128
    make_image "$ROOT/candidate" 143903376 AU-candidate
    refuse run stage --candidate "$ROOT/candidate"
    reset_fixture au-260319
    make_image "$ROOT/candidate" 143718392 EU-candidate
    refuse run stage --candidate "$ROOT/candidate"
    [ ! -e "$RW/appnavi-au-country12" ] && PASS=$((PASS + 1)) ||
        fail_test 'cross-profile stage published metadata'
}

test_legacy_and_malformed_manifest_refused() {
    reset_fixture; stage
    sed '/^profile=/d' "$GDIR/manifest" >"$GDIR/manifest.new"
    mv "$GDIR/manifest.new" "$GDIR/manifest"
    seal_generation
    refuse run apply --generation "$GEN"

    reset_fixture; stage
    printf 'profile=eu-260128\n' >>"$GDIR/manifest"
    seal_generation
    refuse run apply --generation "$GEN"

    reset_fixture; stage
    sed 's/^stock=.*/stock=c3f604730b398f6b338684094d88e9842dda11d66662b253d00fe4fe046ff3c4/' \
        "$GDIR/manifest" >"$GDIR/manifest.new"
    mv "$GDIR/manifest.new" "$GDIR/manifest"
    seal_generation
    refuse run apply --generation "$GEN"
}

test_apply_uses_manifest_profile() {
    reset_fixture eu-260128; stage
    make_image "$APP/bin/AppNavi" 143903376 AU-stock
    refuse run apply --generation "$GEN"
    check_eq "$(wc -l <"$ROOT/mount-log" | tr -d ' ')" 0
}

test_foreign_mount_is_preserved() {
    reset_fixture; stage
    printf 'foreign\n' >"$ROOT/foreign"
    rm -f "$APP/bin/AppNavi"; ln "$ROOT/foreign" "$APP/bin/AppNavi"
    printf '777 1 0:3 /foreign %s ro,relatime - ext4 %s ro\n' "$APP/bin/AppNavi" "$ROOT/foreign" >"$PROC/self/mountinfo"
    refuse run apply --generation "$GEN"
    check_eq "$(sed -n 's/^\([0-9]*\) .*/\1/p' "$PROC/self/mountinfo")" 777
    check_eq "$(wc -l <"$ROOT/mount-log" | tr -d ' ')" 0
}

test_remount_failure_rolls_back() {
    reset_fixture; stage; export APPNAVI_FAIL_REMOUNT=1
    if run apply --generation "$GEN" >"$TMP/out" 2>"$TMP/err"; then fail_test 'remount failure accepted'; fi
    export APPNAVI_FAIL_REMOUNT=0
    check_eq "$(digest "$APP/bin/AppNavi")" "$STOCK_SHA"
    check_eq "$(wc -l <"$PROC/self/mountinfo" | tr -d ' ')" 0
    check_has "$(cat "$RW/appnavi-au-country12/receipt")" 'state=failed'
}

test_wired_gate() {
    reset_fixture; : >"$PROC/net/tcp"
    refuse run stage --candidate "$ROOT/candidate"
    check_eq "$(wc -l <"$PROC/self/mountinfo" | tr -d ' ')" 0
}

test_disable_staged_generation_without_journal() {
    reset_fixture; stage
    [ ! -e "$GDIR/journal" ] || fail_test 'stage unexpectedly created mount journal'
    out=$(run disable --generation "$GEN")
    check_has "$out" 'state=disabled'
    check_eq "$(digest "$APP/bin/AppNavi")" "$STOCK_SHA"
    journal_state=no
    [ ! -e "$GDIR/journal" ] || journal_state=yes
    check_eq "$journal_state" no
}

test_receipt_profile_mismatch_refused() {
    reset_fixture eu-260128; stage
    sed 's/^profile=.*/profile=au-260319/' "$RW/appnavi-au-country12/receipt" \
        >"$RW/appnavi-au-country12/receipt.new"
    chmod 600 "$RW/appnavi-au-country12/receipt.new"
    mv "$RW/appnavi-au-country12/receipt.new" "$RW/appnavi-au-country12/receipt"
    refuse run disable --generation "$GEN"
    check_eq "$(wc -l <"$ROOT/mount-log" | tr -d ' ')" 0
    check_eq "$(wc -l <"$PROC/self/mountinfo" | tr -d ' ')" 0
}

test_stale_boot_reconciles_disappeared_bind() {
    for profile in eu-260128 au-260319; do
        reset_fixture "$profile"; stage
        run apply --generation "$GEN" >/dev/null
        printf 'boot-after-restart\n' >"$PROC/sys/kernel/random/boot_id"
        rm -f "$APP/bin/AppNavi"
        cp -p "$UNDERLYING" "$APP/bin/AppNavi"
        : >"$PROC/self/mountinfo"
        out=$(run disable --generation "$GEN")
        check_has "$out" 'stale_mount_reconciled=yes'
        check_has "$out" "profile=$profile"
        check_eq "$(digest "$APP/bin/AppNavi")" "$STOCK_SHA"
        check_eq "$(wc -l <"$PROC/self/mountinfo" | tr -d ' ')" 0
        check_has "$(cat "$RW/appnavi-au-country12/receipt")" 'state=disabled'
    done
}

test_install_idempotence_disable_restore
test_au_profile_install_and_restore
test_hash_admission
test_cross_profile_stage_refused
test_legacy_and_malformed_manifest_refused
test_apply_uses_manifest_profile
test_foreign_mount_is_preserved
test_remount_failure_rolls_back
test_wired_gate
test_disable_staged_generation_without_journal
test_receipt_profile_mismatch_refused
test_stale_boot_reconciles_disappeared_bind
printf 'checks passed=%s failed=%s\n' "$PASS" "$FAILED"
[ "$FAILED" -eq 0 ]
