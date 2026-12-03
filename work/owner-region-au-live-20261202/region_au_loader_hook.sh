#!/bin/sh
# Hash-pinned invocation boundary for a future initial-root loader hook.
# The live loader is intentionally unchanged by this source bundle.
set -eu
umask 077
export LC_ALL=C

EXPECTED_SHA=2a88aec50b721198645520193904d9e626ac912be7013c163fea73dad13f082f
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
TOOL=$HERE/region_au_persist.sh
SHA_CMD=${AU_PERSIST_HOOK_SHA256:-sha256sum}

[ -f "$TOOL" ] && [ ! -L "$TOOL" ] || {
    printf 'au-loader-hook: transaction missing or symlinked\n' >&2
    exit 78
}
actual=$("$SHA_CMD" "$TOOL" | cut -d' ' -f1)
[ "$actual" = "$EXPECTED_SHA" ] || {
    printf 'au-loader-hook: transaction hash mismatch\n' >&2
    exit 78
}

exec /bin/sh "$TOOL" boot "$@"
