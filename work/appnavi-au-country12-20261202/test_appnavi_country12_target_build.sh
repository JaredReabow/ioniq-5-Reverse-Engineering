#!/bin/sh
set -eu
umask 077
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
TOOL=$HERE/appnavi_country12_target_build.sh
TMP=$(mktemp -d "${TMPDIR:-/tmp}/appnavi-target-build.XXXXXX") || exit 1
trap 'rm -rf "$TMP"' 0 HUP INT TERM
FAKE_SHA=$TMP/sha256-fixture
SOURCE=$TMP/AppNavi-stock
EXPECTED=$TMP/AppNavi-expected
RW=$TMP/rw-data
OUT=$RW/AppNavi-AU-country12
PASS=0
FAILED=0
OFFSET=
SIZE=
TEST_SIZE=
PROFILE=

cat >"$FAKE_SHA" <<'EOF'
#!/bin/sh
size=$(wc -c <"$1" | tr -d '[:space:]')
case $size in
    143718392) offset=46052720; stock=62d6e0b3119b99b3fe322ec3bbe03366e9f71ed40dc18b0323d2a9da0e7fa1a3; candidate=504e7bdd20a6f7c89d3821f089762bf3f2e10e98c80611d646cb8bf522fa90cf ;;
    143903376) offset=46070768; stock=c3f604730b398f6b338684094d88e9842dda11d66662b253d00fe4fe046ff3c4; candidate=7585c9bb092c2626a0af1fc3d4103876155829f7fcb3a8d2883b4ba4bf015181 ;;
    *) echo 0000000000000000000000000000000000000000000000000000000000000000; exit 0 ;;
esac
[ -z "${APPNAVI_FAKE_HASH_OVERRIDE:-}" ] || { echo "$APPNAVI_FAKE_HASH_OVERRIDE"; exit 0; }
block=$((offset / 4096)); within=$((offset % 4096))
bytes=$(dd if="$1" bs=4096 skip="$block" count=1 2>/dev/null | dd bs=1 skip="$within" count=6 2>/dev/null | od -An -tx1 | tr -d '[:space:]')
if [ "$bytes" = b80c000000c3 ]; then echo "$candidate"; else echo "$stock"; fi
EOF
chmod 755 "$FAKE_SHA"

check_eq() {
    if [ "$1" = "$2" ]; then
        PASS=$((PASS + 1))
    else
        FAILED=$((FAILED + 1))
        printf 'FAIL expected=[%s] actual=[%s]\n' "$2" "$1"
    fi
}

check_has() {
    if printf '%s\n' "$1" | grep -F -- "$2" >/dev/null 2>&1; then
        PASS=$((PASS + 1))
    else
        FAILED=$((FAILED + 1))
        printf 'FAIL missing=[%s]\n' "$2"
    fi
}

fail_test() { FAILED=$((FAILED + 1)); printf 'FAIL: %s\n' "$1"; }

digest() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | cut -d' ' -f1
    else
        shasum -a 256 "$1" | cut -d' ' -f1
    fi
}

size_of() { wc -c <"$1" | tr -d '[:space:]'; }

select_case() {
    PROFILE=$1
    case $PROFILE in
        eu-260128) OFFSET=46052720 ;;
        au-260319) OFFSET=46070768 ;;
        *) fail_test "unknown test profile: $PROFILE"; return 1 ;;
    esac
    SIZE=$((OFFSET + 6))
    TEST_SIZE=$SIZE
}

exact_profile() {
    PROFILE=$1
    case $PROFILE in
        eu-260128) SIZE=143718392; OFFSET=46052720 ;;
        au-260319) SIZE=143903376; OFFSET=46070768 ;;
        *) fail_test "unknown exact profile: $PROFILE"; return 1 ;;
    esac
}

new_fixture() {
    select_case "$1"
    rm -rf "$RW" "$SOURCE" "$EXPECTED"
    mkdir -p "$RW"
    dd if=/dev/zero of="$SOURCE" bs=1 count=0 seek="$SIZE" 2>/dev/null
    printf '\101\127\101\126\101\125' |
        dd of="$SOURCE" bs=1 seek="$OFFSET" conv=notrunc 2>/dev/null
    [ "$(size_of "$SOURCE")" = "$SIZE" ] || fail_test 'fixture size incorrect'
}

new_policy_fixture() {
    exact_profile "$1"
    rm -rf "$RW" "$SOURCE" "$EXPECTED"
    mkdir -p "$RW"
    dd if=/dev/zero of="$SOURCE" bs=1 count=0 seek="$SIZE" 2>/dev/null
    printf '\101\127\101\126\101\125' |
        dd of="$SOURCE" bs=1 seek="$OFFSET" conv=notrunc 2>/dev/null
    [ "$(size_of "$SOURCE")" = "$SIZE" ] || fail_test 'policy fixture size incorrect'
}

valid_pins() {
    STOCK_SHA=$(digest "$SOURCE")
    cp "$SOURCE" "$EXPECTED"
    printf '\270\014\000\000\000\303' |
        dd of="$EXPECTED" bs=1 seek="$OFFSET" conv=notrunc 2>/dev/null
    chmod 755 "$EXPECTED"
    CANDIDATE_SHA=$(digest "$EXPECTED")
}

run_builder() {
    profile=$1
    output=$2
    APPNAVI_TEST_MODE=1 \
    APPNAVI_TEST_PROFILE="$profile" \
    APPNAVI_TEST_SOURCE="$SOURCE" \
    APPNAVI_TEST_RW="$RW" \
    APPNAVI_TEST_STOCK_SHA="$STOCK_SHA" \
    APPNAVI_TEST_CANDIDATE_SHA="$CANDIDATE_SHA" \
    APPNAVI_TEST_SIZE="$TEST_SIZE" \
        sh "$TOOL" --output "$output"
}

refuse() {
    profile=$1
    output=$2
    if run_builder "$profile" "$output" >"$TMP/out" 2>"$TMP/err"; then
        fail_test "unexpectedly accepted output path: $output"
    else
        PASS=$((PASS + 1))
    fi
}

run_auto_builder() {
    output=$1
    shift
    APPNAVI_TEST_MODE=1 \
    APPNAVI_TEST_SOURCE="$SOURCE" \
    APPNAVI_TEST_RW="$RW" \
    APPNAVI_TEST_SHA256="$FAKE_SHA" \
        sh "$TOOL" "$@" --output "$output"
}

assert_no_output_or_temp() {
    if [ -e "$OUT" ] || [ -L "$OUT" ]; then
        fail_test 'output was published on refusal'
    else
        PASS=$((PASS + 1))
    fi
    if [ -n "$(find "$RW" -name 'AppNavi-AU-country12.tmp.*' -print -quit 2>/dev/null)" ]; then
        fail_test 'temporary output survived refusal'
    else
        PASS=$((PASS + 1))
    fi
}

test_exact_build_and_candidate_hash() {
    for profile in eu-260128 au-260319; do
        new_fixture "$profile"; valid_pins
        output=$(run_builder "$profile" "$OUT")
        check_has "$output" 'state=built_only'
        check_has "$output" "profile=$profile"
        check_has "$output" "sha256=$CANDIDATE_SHA"
        check_eq "$(digest "$OUT")" "$CANDIDATE_SHA"
        check_eq "$(size_of "$OUT")" "$SIZE"
        check_eq "$(cmp -s "$OUT" "$EXPECTED"; printf '%s' "$?")" 0
        [ -x "$OUT" ] && PASS=$((PASS + 1)) || fail_test 'candidate is not executable'
        check_eq "$(digest "$SOURCE")" "$STOCK_SHA"
    done
}

test_wrong_stock_hash_refused() {
    for profile in eu-260128 au-260319; do
        new_fixture "$profile"; valid_pins
        STOCK_SHA=0000000000000000000000000000000000000000000000000000000000000000
        refuse "$profile" "$OUT"
        [ ! -e "$OUT" ] && [ ! -L "$OUT" ] && PASS=$((PASS + 1)) || fail_test 'wrong-hash output exists'
    done
}

test_wrong_stock_size_refused() {
    for profile in eu-260128 au-260319; do
        new_fixture "$profile"; valid_pins
        TEST_SIZE=$((SIZE - 1))
        refuse "$profile" "$OUT"
        [ ! -e "$OUT" ] && [ ! -L "$OUT" ] && PASS=$((PASS + 1)) || fail_test 'wrong-size output exists'
    done
}

test_wrong_preimage_refused() {
    for profile in eu-260128 au-260319; do
        new_fixture "$profile"
        printf '\000\000\000\000\000\000' |
            dd of="$SOURCE" bs=1 seek="$OFFSET" conv=notrunc 2>/dev/null
        STOCK_SHA=$(digest "$SOURCE")
        CANDIDATE_SHA=0000000000000000000000000000000000000000000000000000000000000000
        refuse "$profile" "$OUT"
        [ ! -e "$OUT" ] && [ ! -L "$OUT" ] && PASS=$((PASS + 1)) || fail_test 'wrong-preimage output exists'
    done
}

test_existing_output_preserved() {
    new_fixture eu-260128; valid_pins
    printf 'keep-existing\n' >"$OUT"
    refuse eu-260128 "$OUT"
    check_eq "$(cat "$OUT")" 'keep-existing'
}

test_symlink_output_refused() {
    new_fixture eu-260128; valid_pins
    printf 'keep-link-target\n' >"$TMP/target"
    ln -s "$TMP/target" "$OUT"
    refuse eu-260128 "$OUT"
    [ -L "$OUT" ] && PASS=$((PASS + 1)) || fail_test 'destination symlink was removed'
    check_eq "$(cat "$TMP/target")" 'keep-link-target'
}

test_output_must_be_under_rw_data() {
    new_fixture eu-260128; valid_pins
    refuse eu-260128 "$TMP/outside-candidate"
    [ ! -e "$TMP/outside-candidate" ] && PASS=$((PASS + 1)) || fail_test 'outside output exists'
}

test_production_auto_profile_selection() {
    for profile in eu-260128 au-260319; do
        new_policy_fixture "$profile"
        output=$(run_auto_builder "$OUT")
        check_has "$output" "profile=$profile"
        check_has "$output" 'state=built_only'
        check_eq "$(size_of "$OUT")" "$SIZE"
        cp "$SOURCE" "$EXPECTED"
        printf '\270\014\000\000\000\303' |
            dd of="$EXPECTED" bs=1 seek="$OFFSET" conv=notrunc 2>/dev/null
        check_eq "$(cmp -s "$OUT" "$EXPECTED"; printf '%s' "$?")" 0
    done
}

test_production_auto_refusals() {
    new_policy_fixture eu-260128
    if run_auto_builder "$OUT" --profile au-260319 >"$TMP/out" 2>"$TMP/err"; then
        fail_test 'explicit profile mismatch accepted'
    else
        PASS=$((PASS + 1))
    fi
    assert_no_output_or_temp

    new_policy_fixture eu-260128
    if APPNAVI_FAKE_HASH_OVERRIDE=c3f604730b398f6b338684094d88e9842dda11d66662b253d00fe4fe046ff3c4 \
        run_auto_builder "$OUT" >"$TMP/out" 2>"$TMP/err"; then
        fail_test 'size/hash profile mismatch accepted'
    else
        PASS=$((PASS + 1))
    fi
    assert_no_output_or_temp

    rm -rf "$RW" "$SOURCE"; mkdir -p "$RW"
    printf '\101\127\101\126\101\125' >"$SOURCE"
    if run_auto_builder "$OUT" >"$TMP/out" 2>"$TMP/err"; then
        fail_test 'unknown stock size accepted'
    else
        PASS=$((PASS + 1))
    fi
    assert_no_output_or_temp
}

test_late_candidate_hash_cleanup() {
    new_fixture eu-260128; valid_pins
    CANDIDATE_SHA=0000000000000000000000000000000000000000000000000000000000000000
    refuse eu-260128 "$OUT"
    assert_no_output_or_temp
}

test_exact_build_and_candidate_hash
test_wrong_stock_hash_refused
test_wrong_stock_size_refused
test_wrong_preimage_refused
test_existing_output_preserved
test_symlink_output_refused
test_output_must_be_under_rw_data
test_production_auto_profile_selection
test_production_auto_refusals
test_late_candidate_hash_cleanup
printf 'checks passed=%s failed=%s\n' "$PASS" "$FAILED"
[ "$FAILED" -eq 0 ]
