#!/bin/sh
set -eu

BASE=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
HELPER="$BASE/bin/au-slot-stage-dryrun-radxa.sh"
TMP=$(mktemp -d "${TMPDIR:-/tmp}/au-stage-dryrun.XXXXXX")
trap 'rm -rf "$TMP"' EXIT HUP INT TERM
PASS=0

ok() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$1"; }
fail() { printf 'FAIL %s\n' "$1" >&2; exit 1; }
sha() { sha256sum "$1" | cut -d' ' -f1; }
REAL_SHA256SUM=$(command -v sha256sum)

make_case() {
    CASE=$1
    ROOT="$CASE/root"
    STATE="$ROOT/state"
    mkdir -p "$STATE" "$CASE/runs" "$CASE/work"
    printf '%s\n' boot-ok >"$ROOT/boot_id"
    cp "$BASE/bin/au-slot-tx.sh" "$CASE/source-tx.sh"
    chmod 755 "$CASE/source-tx.sh"
    : >"$CASE/wrapper.calls"
    : >"$CASE/controller.calls"
    cat >"$CASE/wrapper.sh" <<'EOF'
#!/bin/sh
set -eu
printf '%s\n' "$1" >>"$FAKE_CALLS"
[ "${FAKE_OFFLINE:-0}" = 0 ] || exit 255
FAKE_ROOT=${FAKE_ROOT:?}
export FAKE_ROOT
cmd=$(printf '%s\n' "$1" | sed "s#/proc/sys/kernel/random/boot_id#$FAKE_ROOT/boot_id#g; s#/media/usb/1/au-payload/state#$FAKE_ROOT/state#g")
/bin/sh -c "$cmd"
EOF
    chmod 755 "$CASE/wrapper.sh"
    cat >"$CASE/controller.sh" <<'EOF'
#!/bin/sh
set -eu
printf '%s\n' "$*" >>"$FAKE_CONTROLLER_CALLS"
case " $* " in *' --apply '*|*' --rollback '*) exit 90 ;; esac
[ "${FAKE_CONTROLLER_FAIL:-0}" = 0 ] || exit 2
mkdir -p "$FAKE_RECEIPT"
printf 'result=DRY_RUN_OK\n' >"$FAKE_RECEIPT/receipt.env"
printf 'RECEIPT=%s\n' "$FAKE_RECEIPT"
EOF
    chmod 755 "$CASE/controller.sh"
}

run_helper() {
    set +e
    FAKE_ROOT="$ROOT" FAKE_CALLS="$CASE/wrapper.calls" \
    FAKE_CONTROLLER_CALLS="$CASE/controller.calls" FAKE_RECEIPT="$CASE/receipt" \
    "$HELPER" --target-run "$CASE/wrapper.sh" --controller "$CASE/controller.sh" \
      --source-tx "$CASE/source-tx.sh" --state /media/usb/1/au-payload/state \
      --expect-boot-id boot-ok --runs "$CASE/runs" --work "$CASE/work" \
      --attempts 2 --interval 0 >"$CASE/out" 2>"$CASE/err"
    RC=$?
    set -e
}

OLD=4b5293ed76e619e71a412b5aa1689f6f47e3cd492e94f0311e1de5c2254fd1d2
FINAL=21e9b4b2d17a254e86282f437ec19a3753e3c2bb2817027c83ddf40bf3ec62ed

make_case "$TMP/offline"
FAKE_OFFLINE=1; export FAKE_OFFLINE
run_helper
unset FAKE_OFFLINE
[ "$RC" -eq 64 ] || fail "offline rc $RC"
[ ! -s "$CASE/controller.calls" ] || fail "offline invoked controller"
ok "bounded offline timeout never invokes controller"

make_case "$TMP/boot"
printf '%s\n' changed >"$ROOT/boot_id"
cp "$BASE/bin/au-slot-tx.sh" "$STATE/au-slot-tx.sh"
run_helper
[ "$RC" -eq 64 ] || fail "boot drift rc $RC"
[ ! -s "$CASE/controller.calls" ] || fail "boot drift invoked controller"
ok "boot drift refuses before staging"

make_case "$TMP/old"
printf '%s' old >"$STATE/au-slot-tx.sh"
# The historical bytes need not remain in Git forever. Model only their pinned
# digest at the wrapper boundary while retaining real hashing for every other
# file, including the newly staged transaction.
mkdir -p "$CASE/bin"
cat >"$CASE/bin/sha256sum" <<EOF
#!/bin/sh
if [ "\$#" -eq 1 ] && [ "\$1" = "$STATE/au-slot-tx.sh" ] && [ "\$(cat "\$1")" = old ]; then
    printf '%s  %s\n' '$OLD' "\$1"
else
    '$REAL_SHA256SUM' "\$@"
fi
EOF
chmod 755 "$CASE/bin/sha256sum"
OLD_PATH=$PATH
PATH="$CASE/bin:$PATH"
export PATH
run_helper
PATH=$OLD_PATH
export PATH
[ "$RC" -eq 0 ] || { cat "$CASE/err" >&2; fail "old staging rc $RC"; }
[ "$(sha "$STATE/au-slot-tx.sh")" = "$FINAL" ] || fail "old transaction not replaced"
[ "$(cat "$STATE/au-slot-tx.v1.0.6.$OLD.sh")" = old ] || fail "old backup missing or changed"
grep -- '--apply\|--rollback' "$CASE/controller.calls" >/dev/null && fail "unsafe controller flag"
grep -- '--stock-appnavi-sha 62d6e0b3119b99b3fe322ec3bbe03366e9f71ed40dc18b0323d2a9da0e7fa1a3' "$CASE/controller.calls" >/dev/null ||
    fail "controller did not receive the qualified stock AppNavi pin"
ok "old transaction is backed up and atomically staged before dry-run"

make_case "$TMP/final"
cp "$BASE/bin/au-slot-tx.sh" "$STATE/au-slot-tx.sh"
run_helper
[ "$RC" -eq 0 ] || fail "already-final rc $RC"
[ ! -e "$STATE/au-slot-tx.v1.0.6.$OLD.sh" ] || fail "already-final created backup"
grep -- '--apply\|--rollback' "$CASE/controller.calls" >/dev/null && fail "unsafe controller flag"
ok "already-final transaction runs dry-run without restaging"

make_case "$TMP/foreign"
printf foreign >"$STATE/au-slot-tx.sh"
run_helper
[ "$RC" -eq 64 ] || fail "foreign rc $RC"
[ ! -s "$CASE/controller.calls" ] || fail "foreign invoked controller"
ok "foreign transaction refuses before controller"

make_case "$TMP/source"
printf wrong >"$CASE/source-tx.sh"
cp "$BASE/bin/au-slot-tx.sh" "$STATE/au-slot-tx.sh"
run_helper
[ "$RC" -eq 64 ] || fail "source mismatch rc $RC"
[ ! -s "$CASE/wrapper.calls" ] || fail "source mismatch contacted target"
ok "source hash mismatch refuses before target access"

make_case "$TMP/controller"
cp "$BASE/bin/au-slot-tx.sh" "$STATE/au-slot-tx.sh"
FAKE_CONTROLLER_FAIL=1; export FAKE_CONTROLLER_FAIL
run_helper
unset FAKE_CONTROLLER_FAIL
[ "$RC" -eq 64 ] || fail "controller failure rc $RC"
[ "$(cat "$CASE/work/dry-run.rc")" -eq 2 ] || fail "controller rc not recorded"
ok "dry-run failure is recorded and returned"

printf 'ALL STAGE-DRYRUN TESTS PASSED (%s)\n' "$PASS"
