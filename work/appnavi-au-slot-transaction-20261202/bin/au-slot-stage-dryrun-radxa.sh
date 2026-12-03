#!/bin/sh
# Stage the qualified AU transaction from a Radxa, then run controller dry-run.
# This helper deliberately has no activation or rollback mode.

set -eu
LC_ALL=C
export LC_ALL
umask 077

OLD_TX_SHA=4b5293ed76e619e71a412b5aa1689f6f47e3cd492e94f0311e1de5c2254fd1d2
FINAL_TX_SHA=21e9b4b2d17a254e86282f437ec19a3753e3c2bb2817027c83ddf40bf3ec62ed
STOCK_APPSHA=62d6e0b3119b99b3fe322ec3bbe03366e9f71ed40dc18b0323d2a9da0e7fa1a3
AU_APPSHA=c3f604730b398f6b338684094d88e9842dda11d66662b253d00fe4fe046ff3c4
HELPER_VERSION=1.1.4

printf 'au-slot-stage-dryrun-radxa version=%s\n' "$HELPER_VERSION"

TARGET_RUN=
CONTROLLER=
SOURCE_TX=
STATE=
EXPECT_BOOT=
RUNS=
WORK=
ATTEMPTS=180
INTERVAL=10
NL='
'

usage() {
    cat <<'EOF'
Usage: au-slot-stage-dryrun-radxa.sh OPTIONS

Required:
  --target-run FILE    Radxa wrapper for one head-unit shell command; stdin is forwarded
  --controller FILE    Qualified au-slot-ctl.sh 1.1.3
  --source-tx FILE     Final local transaction source
  --state DIR          Head-unit prepared-state directory
  --expect-boot-id ID  Exact admitted head-unit boot ID
  --runs DIR           Durable Radxa controller receipt directory
  --work DIR           Durable Radxa output directory

Optional:
  --attempts N         Reachability attempts (default 180)
  --interval N         Seconds between attempts (default 10; zero allowed for tests)

This helper can stage and dry-run only. It never activates, rolls back, restarts,
reboots, flashes, or operates vehicle controls.
EOF
}

die() { printf 'ERROR: %s\n' "$*" >&2; exit 64; }
need_value() { [ -n "${2:-}" ] || die "$1 needs a value"; }
require_abs() { case "$2" in /*) ;; *) die "$1 must be absolute" ;; esac; }
need_safe() { case "$2" in *"'"*|*"$NL"*) die "$1 contains a quote or newline" ;; esac; }
is_uint() { case "$1" in ''|*[!0-9]*) return 1 ;; esac; }

while [ $# -gt 0 ]; do
    case "$1" in
        --target-run|--controller|--source-tx|--state|--expect-boot-id|--runs|--work|--attempts|--interval)
            need_value "$1" "${2:-}"
            case "$1" in
                --target-run) TARGET_RUN=$2 ;;
                --controller) CONTROLLER=$2 ;;
                --source-tx) SOURCE_TX=$2 ;;
                --state) STATE=$2 ;;
                --expect-boot-id) EXPECT_BOOT=$2 ;;
                --runs) RUNS=$2 ;;
                --work) WORK=$2 ;;
                --attempts) ATTEMPTS=$2 ;;
                --interval) INTERVAL=$2 ;;
            esac
            shift 2 ;;
        --help) usage; exit 0 ;;
        *) die "unknown option: $1" ;;
    esac
done

[ -n "$TARGET_RUN" ] && [ -n "$CONTROLLER" ] && [ -n "$SOURCE_TX" ] &&
    [ -n "$STATE" ] && [ -n "$EXPECT_BOOT" ] && [ -n "$RUNS" ] && [ -n "$WORK" ] ||
    die "all required options must be supplied"
require_abs --target-run "$TARGET_RUN"
require_abs --controller "$CONTROLLER"
require_abs --source-tx "$SOURCE_TX"
require_abs --state "$STATE"
require_abs --runs "$RUNS"
require_abs --work "$WORK"
need_safe --state "$STATE"
[ -x "$TARGET_RUN" ] || die "target wrapper is not executable"
[ -x "$CONTROLLER" ] || die "controller is not executable"
[ -r "$SOURCE_TX" ] || die "transaction source is not readable"
is_uint "$ATTEMPTS" && [ "$ATTEMPTS" -gt 0 ] || die "attempts must be a positive integer"
is_uint "$INTERVAL" || die "interval must be an unsigned integer"
mkdir -p "$RUNS" "$WORK" || die "cannot create durable output directories"

source_sha=$(sha256sum "$SOURCE_TX" | cut -d' ' -f1) || die "cannot hash source transaction"
[ "$source_sha" = "$FINAL_TX_SHA" ] || die "source transaction SHA mismatch: $source_sha"

i=1
while ! "$TARGET_RUN" 'true' >/dev/null 2>&1; do
    [ "$i" -lt "$ATTEMPTS" ] || die "head unit remained unreachable after $ATTEMPTS attempts"
    printf 'WAIT head unit unreachable attempt=%s/%s\n' "$i" "$ATTEMPTS"
    i=$((i + 1))
    [ "$INTERVAL" -eq 0 ] || sleep "$INTERVAL"
done
printf 'PROGRESS head unit reachable attempt=%s/%s\n' "$i" "$ATTEMPTS"

boot=$($TARGET_RUN 'cat /proc/sys/kernel/random/boot_id') || die "cannot read head-unit boot ID"
[ "$boot" = "$EXPECT_BOOT" ] || die "head-unit boot ID changed: $boot"

remote_tx="$STATE/au-slot-tx.sh"
current=$($TARGET_RUN "sha256sum '$remote_tx'" | cut -d' ' -f1) ||
    die "cannot hash staged transaction"
case "$current" in
    "$OLD_TX_SHA")
        printf 'PROGRESS preserving old transaction and staging final hash\n'
        stage_command="set -eu; state='$STATE'; old='$OLD_TX_SHA'; new='$FINAL_TX_SHA'; current=\"\$state/au-slot-tx.sh\"; backup=\"\$state/au-slot-tx.v1.0.6.\$old.sh\"; if test -e \"\$backup\"; then test \"\$(sha256sum \"\$backup\" | cut -d' ' -f1)\" = \"\$old\"; else cp -p \"\$current\" \"\$backup\"; fi; tmp=\"\$state/.au-slot-tx.v1.1.3.\$\$\"; trap 'rm -f \"\$tmp\"' 0 1 2 3 15; cat >\"\$tmp\"; chmod 755 \"\$tmp\"; test \"\$(sha256sum \"\$tmp\" | cut -d' ' -f1)\" = \"\$new\"; mv -f \"\$tmp\" \"\$current\"; trap - 0 1 2 3 15; sync; test \"\$(sha256sum \"\$current\" | cut -d' ' -f1)\" = \"\$new\""
        "$TARGET_RUN" "$stage_command" <"$SOURCE_TX" || die "transaction staging failed"
        ;;
    "$FINAL_TX_SHA")
        printf 'PROGRESS final transaction already staged\n'
        ;;
    *) die "foreign staged transaction SHA: $current" ;;
esac

after=$($TARGET_RUN "sha256sum '$remote_tx'" | cut -d' ' -f1) ||
    die "cannot verify staged transaction"
[ "$after" = "$FINAL_TX_SHA" ] || die "staged transaction verification failed: $after"

printf 'PROGRESS running controller dry-run only\n'
set +e
"$CONTROLLER" --state "$STATE" --tx "$remote_tx" --target-run "$TARGET_RUN" \
    --expect-boot-id "$EXPECT_BOOT" --expect-tx-sha "$FINAL_TX_SHA" \
    --stock-appnavi-sha "$STOCK_APPSHA" --au-appnavi-sha "$AU_APPSHA" \
    --runs "$RUNS" >"$WORK/dry-run.out" 2>"$WORK/dry-run.err"
rc=$?
set -e
printf '%s\n' "$rc" >"$WORK/dry-run.rc"
[ "$rc" -eq 0 ] || die "controller dry-run failed with exit $rc; see $WORK"
grep '^RECEIPT=' "$WORK/dry-run.out" >/dev/null || die "controller omitted receipt path"
printf 'DRY_RUN_OK transaction_sha=%s output=%s\n' "$FINAL_TX_SHA" "$WORK"
