#!/bin/sh
# Build the pinned EU or AU AppNavi candidate into a new file under /rw_data only.
# This utility never installs, mounts, or launches the generated candidate.
set -eu
umask 077
export LC_ALL=C

VERSION=0.4.0
SOURCE=/app/bin/AppNavi
RW=/rw_data
PREIMAGE=415741564155
PROFILE=auto
SHA_FILE_CMD=

if [ "${APPNAVI_TEST_MODE:-0}" = 1 ]; then
    SOURCE=${APPNAVI_TEST_SOURCE:?}
    RW=${APPNAVI_TEST_RW:?}
    SHA_FILE_CMD=${APPNAVI_TEST_SHA256:-}
    case $SOURCE in /app/bin/AppNavi) printf 'target-build: test source is not isolated\n' >&2; exit 78 ;; esac
    case $RW in /rw_data|/rw_data/*) printf 'target-build: test output root is not isolated\n' >&2; exit 78 ;; esac
fi

fail() { printf 'target-build: %s\n' "$1" >&2; exit 78; }
say() { printf '%s\n' "$1"; }

load_profile() {
    case $1 in
        eu-260128)
            PROFILE=eu-260128
            SIZE=143718392
            OFFSET=46052720
            STOCK_SHA=62d6e0b3119b99b3fe322ec3bbe03366e9f71ed40dc18b0323d2a9da0e7fa1a3
            CANDIDATE_SHA=504e7bdd20a6f7c89d3821f089762bf3f2e10e98c80611d646cb8bf522fa90cf
            ;;
        au-260319)
            PROFILE=au-260319
            SIZE=143903376
            OFFSET=46070768
            STOCK_SHA=c3f604730b398f6b338684094d88e9842dda11d66662b253d00fe4fe046ff3c4
            CANDIDATE_SHA=7585c9bb092c2626a0af1fc3d4103876155829f7fcb3a8d2883b4ba4bf015181
            ;;
        auto) ;;
        *) fail "unknown profile: $1" ;;
    esac
}

size_file() {
    count=$(wc -c <"$1") || fail "cannot read file size: $1"
    printf '%s\n' "$count" | tr -d '[:space:]'
}

sha_file() {
    if [ -n "$SHA_FILE_CMD" ]; then
        output=$("$SHA_FILE_CMD" "$1") || fail "SHA-256 failed: $1"
    elif command -v sha256sum >/dev/null 2>&1; then
        output=$(sha256sum "$1") || fail "SHA-256 failed: $1"
    elif command -v shasum >/dev/null 2>&1; then
        output=$(shasum -a 256 "$1") || fail "SHA-256 failed: $1"
    else
        fail "sha256sum or shasum is required"
    fi
    printf '%s\n' "$output" | cut -d' ' -f1
}

bytes_at() {
    block=$((OFFSET / 4096))
    within=$((OFFSET % 4096))
    dd if="$1" bs=4096 skip="$block" count=1 2>/dev/null |
        dd bs=1 skip="$within" count=6 2>/dev/null |
        od -An -tx1 | tr -d '[:space:]'
}

verify_stock() {
    [ -f "$1" ] && [ ! -L "$1" ] || fail "stock must be a regular non-symlink file"
    [ "$(size_file "$1")" = "$SIZE" ] || fail "stock size mismatch for $PROFILE"
    [ "$(sha_file "$1")" = "$STOCK_SHA" ] || fail "stock SHA-256 mismatch for $PROFILE"
    [ "$(bytes_at "$1")" = "$PREIMAGE" ] || fail "stock function preimage mismatch"
}

select_profile() {
    observed_size=$(size_file "$1")
    case $observed_size in
        143718392) requested=eu-260128 ;;
        143903376) requested=au-260319 ;;
        *) fail "stock size matches no pinned profile" ;;
    esac
    [ "$PROFILE" = auto ] || [ "$PROFILE" = "$requested" ] ||
        fail "stock size selects $requested, requested $PROFILE"
    load_profile "$requested"
}

check_output_path() {
    [ -d "$RW" ] && [ ! -L "$RW" ] || fail "output root must be an existing non-symlink directory"
    case $OUTPUT in
        "$RW"/*) relative=${OUTPUT#"$RW"/} ;;
        *) fail "output must be a new path beneath $RW" ;;
    esac
    case $relative in
        ""|*/|*//* ) fail "invalid output path" ;;
    esac
    case "/$relative/" in
        *"/../"*|*"/./"*) fail "dot path components are not allowed" ;;
    esac

    parent_relative=$relative
    case $parent_relative in
        */*) parent_relative=${parent_relative%/*} ;;
        *) parent_relative= ;;
    esac
    current=$RW
    while [ -n "$parent_relative" ]; do
        case $parent_relative in
            */*) part=${parent_relative%%/*}; parent_relative=${parent_relative#*/} ;;
            *) part=$parent_relative; parent_relative= ;;
        esac
        [ -n "$part" ] || fail "invalid output parent"
        current=$current/$part
        [ -d "$current" ] && [ ! -L "$current" ] || fail "output parent is missing or symlinked"
    done
    [ ! -e "$OUTPUT" ] && [ ! -L "$OUTPUT" ] || fail "output already exists"
}

cleanup() {
    result=$?
    trap - 0 HUP INT TERM
    if [ "${TMP_CREATED:-0}" = 1 ]; then rm -f "$TMP" || true; fi
    exit "$result"
}

usage() {
    printf 'usage: appnavi_country12_target_build.sh [--profile eu-260128|au-260319] --output /rw_data/new/AppNavi-country12\n' >&2
    exit 64
}

OUTPUT=
while [ "$#" -gt 0 ]; do
    case $1 in
        --profile)
            [ "$#" -ge 2 ] || usage
            PROFILE=$2
            shift 2
            ;;
        --output)
            [ "$#" -ge 2 ] || usage
            OUTPUT=$2
            shift 2
            ;;
        *) usage ;;
    esac
done
[ -n "$OUTPUT" ] || usage

if [ "${APPNAVI_TEST_MODE:-0}" = 1 ]; then
    if [ -n "${APPNAVI_TEST_STOCK_SHA:-}${APPNAVI_TEST_CANDIDATE_SHA:-}${APPNAVI_TEST_SIZE:-}" ]; then
        [ -n "${APPNAVI_TEST_STOCK_SHA:-}" ] &&
            [ -n "${APPNAVI_TEST_CANDIDATE_SHA:-}" ] &&
            [ -n "${APPNAVI_TEST_SIZE:-}" ] || fail "test pin overrides must be complete"
        [ "$PROFILE" = auto ] && PROFILE=${APPNAVI_TEST_PROFILE:-eu-260128}
        load_profile "$PROFILE"
        STOCK_SHA=$APPNAVI_TEST_STOCK_SHA
        CANDIDATE_SHA=$APPNAVI_TEST_CANDIDATE_SHA
        SIZE=$APPNAVI_TEST_SIZE
    else
        select_profile "$SOURCE"
    fi
else
    select_profile "$SOURCE"
fi

check_output_path
verify_stock "$SOURCE"

TMP=$OUTPUT.tmp.$$
TMP_CREATED=0
trap cleanup 0
trap 'exit 78' HUP INT TERM
(set -C; : >"$TMP") || fail "temporary output already exists"
TMP_CREATED=1
cat "$SOURCE" >"$TMP" || fail "stock copy failed"
verify_stock "$TMP"

printf '\270\014\000\000\000\303' |
    dd of="$TMP" bs=1 seek="$OFFSET" conv=notrunc 2>/dev/null || fail "candidate patch failed"
chmod 755 "$TMP" || fail "cannot set executable mode"
sync
[ "$(size_file "$TMP")" = "$SIZE" ] || fail "candidate size mismatch"
[ "$(bytes_at "$TMP")" = b80c000000c3 ] || fail "candidate patch bytes mismatch"
[ "$(sha_file "$TMP")" = "$CANDIDATE_SHA" ] || fail "candidate SHA-256 mismatch"

ln "$TMP" "$OUTPUT" || fail "output appeared before publication"
rm -f "$TMP" || fail "temporary cleanup failed"
TMP_CREATED=0
sync
[ -x "$OUTPUT" ] || fail "published candidate is not executable"
[ "$(size_file "$OUTPUT")" = "$SIZE" ] || fail "published candidate size mismatch"
[ "$(sha_file "$OUTPUT")" = "$CANDIDATE_SHA" ] || fail "published candidate SHA-256 mismatch"
say "version=$VERSION"
say "candidate=$OUTPUT"
say "profile=$PROFILE"
say "size=$SIZE"
say "sha256=$CANDIDATE_SHA"
say "state=built_only"
