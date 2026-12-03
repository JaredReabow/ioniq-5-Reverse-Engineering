#!/bin/sh
set -eu

BASE=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
SCRIPT=$BASE/bin/au-appnavi-live-handover.sh
TMP=$(mktemp -d "${TMPDIR:-/tmp}/au-live-handover.XXXXXX")
trap 'rm -rf "$TMP"' EXIT HUP INT TERM

fail() {
    printf 'FAIL: %s\n' "$*" >&2
    [ ! -r "$C/err" ] || sed -n '1,160p' "$C/err" >&2
    exit 1
}

make_case() {
    C=$1
    mkdir -p "$C/bin" "$C/app" "$C/navi" "$C/navi2" "$C/proc/1000" \
        "$C/proc/2000" "$C/proc/3000/fd" "$C/proc/4000"
    printf boot-ok >"$C/boot"
    printf '%s' "$C/navi/AppNavi" >"$C/pointer"
    printf au >"$C/navi/AppNavi"
    printf stock >"$C/navi2/AppNavi"
    printf launcher >"$C/app/AppLauncher"
    chmod 755 "$C/navi/AppNavi" "$C/navi2/AppNavi" "$C/app/AppLauncher"
    ln -s "$C/app/AppLauncher" "$C/proc/1000/exe"
    ln -s "$C/navi/AppNavi" "$C/proc/2000/exe"
    ln -s "$C/navi/AppNavi" "$C/proc/3000/exe"
    ln -s "$C/navi/AppNavi" "$C/proc/4000/exe"
    printf 'Name:\tAppLauncher\nPPid:\t1\n' >"$C/proc/1000/status"
    printf 'Name:\tAppNavi\nPPid:\t1000\n' >"$C/proc/2000/status"
    printf 'Name:\tAppNavi\nPPid:\t1000\n' >"$C/proc/3000/status"
    printf 'Name:\tAppNavi\nPPid:\t1000\n' >"$C/proc/4000/status"
    printf '%s\000-cv:5\000' "$C/navi/AppNavi" >"$C/proc/2000/cmdline"
    printf '%s\000-cv:12\000' "$C/navi/AppNavi" >"$C/proc/3000/cmdline"
    printf '%s\000-cv:5\000' "$C/navi/AppNavi" >"$C/proc/4000/cmdline"
    : >"$C/proc/2000/maps"; : >"$C/proc/3000/maps"; : >"$C/proc/4000/maps"
    : >"$C/proc/3000/fd/5"
    printf '00000000-00070000 r-xp 00000000 00:00 1 %s\n' "$C/app/AppLauncher" >"$C/proc/1000/maps"
    : >"$C/proc/1000/mem"
    /bin/dd if=/dev/zero of="$C/proc/1000/mem" bs=1 count=0 seek=$((0x34567 + 5)) 2>/dev/null
    printf '\101\017\266\135\102' | /bin/dd of="$C/proc/1000/mem" bs=1 seek=$((0x34567)) conv=notrunc 2>/dev/null
    printf 'DBUS_SESSION_BUS_ADDRESS=fake\n' >"$C/session"
    printf '/dev/a %s ext4 ro 0 0\n/dev/b %s ext4 ro 0 0\n' "$C/navi" "$C/navi2" >"$C/mounts"
    printf 2000 >"$C/state"

    cat >"$C/bin/pidof" <<EOF
#!/bin/sh
case "\$1" in AppLauncher) echo 1000;; AppNavi) cat '$C/state';; *) exit 1;; esac
EOF
    cat >"$C/bin/readlink" <<EOF
#!/bin/sh
case "\$1" in '$C/proc/3000/fd/5') echo /navi/DATA/NATION/AUS/MAP/AUS.map;; *) /usr/bin/readlink "\$1";; esac
EOF
    cat >"$C/bin/kill" <<'EOF'
#!/bin/sh
exit 0
EOF
    cat >"$C/bin/sleep" <<'EOF'
#!/bin/sh
exit 0
EOF
    cat >"$C/bin/dd" <<EOF
#!/bin/sh
case "\$*" in *'of=$C/proc/1000/mem'*)
    if [ -f '$C/fail-next-write' ]; then rm -f '$C/fail-next-write'; exit 1; fi;;
esac
exec /bin/dd "\$@"
EOF
    cat >"$C/bin/dbus-send" <<EOF
#!/bin/sh
case "\$*" in
 *NameHasOwner*)
    if printf '%s\n' "\$*" | grep -q com.lge.hkmc.avn.appnavi &&
       [ -f '$C/transient-bus' ] && [ "\$(cat '$C/state')" = 3000 ]; then
        rm -f '$C/transient-bus'; printf '   boolean false\n'
    else
        printf '   boolean true\n'
    fi;;
 *'.terminate '*) : >'$C/state';;
 *'.launch '*)
    if [ -f '$C/fail-next-launch' ]; then rm -f '$C/fail-next-launch'; exit 1; fi
    bytes=\$(/bin/dd if='$C/proc/1000/mem' bs=1 skip=214375 count=5 2>/dev/null | /usr/bin/od -An -tx1 | /usr/bin/tr -d ' \n')
    if [ "\$bytes" = bb0c000000 ]; then printf 3000 >'$C/state'; else printf 4000 >'$C/state'; fi;;
 *Peer.Ping*) :;;
esac
EOF
    chmod 755 "$C/bin/"*
}

run_case() {
    set +e
    PATH="$C/bin:$PATH" PROC_ROOT="$C/proc" BOOT_ID_FILE="$C/boot" POINTER="$C/pointer" \
      AU_BIN="$C/navi/AppNavi" STOCK_BIN="$C/navi2/AppNavi" AU_MOUNT="$C/navi" \
      STOCK_MOUNT="$C/navi2" MOUNTS_FILE="$C/mounts" SESSION_ENV="$C/session" \
      PIDOF="$C/bin/pidof" READLINK="$C/bin/readlink" DBUS_SEND="$C/bin/dbus-send" \
      SLEEP="$C/bin/sleep" DD="$C/bin/dd" KILL="$C/bin/kill" \
      AU_SHA="$(sha256sum "$C/navi/AppNavi" | cut -d' ' -f1)" \
      STOCK_SHA="$(sha256sum "$C/navi2/AppNavi" | cut -d' ' -f1)" \
      APPLAUNCHER_SHA="${TEST_LAUNCHER_SHA:-$(sha256sum "$C/app/AppLauncher" | cut -d' ' -f1)}" \
      "$SCRIPT" --expect-boot-id boot-ok >"$C/out" 2>"$C/err"
    RC=$?
    set -e
}

runtime_bytes() {
    /bin/dd if="$C/proc/1000/mem" bs=1 skip=214375 count=5 2>/dev/null |
        /usr/bin/od -An -tx1 | /usr/bin/tr -d ' \n'
}

make_case "$TMP/success"; run_case
[ "$RC" -eq 0 ] || fail "success case returned $RC"
grep -q 'LIVE_OK.*country=12' "$C/out" || fail 'success receipt is missing'
[ "$(cat "$C/state")" = 3000 ] || fail 'country-12 process was not retained'
[ "$(runtime_bytes)" = 410fb65d42 ] || fail 'launcher bytes were not restored'
printf 'PASS country-12 handover restores launcher bytes\n'

make_case "$TMP/transient-bus"; : >"$C/transient-bus"; run_case
[ "$RC" -eq 0 ] || fail "transient bus case returned $RC"
grep -q 'LIVE_OK.*country=12' "$C/out" || fail 'transient bus case lacks success receipt'
[ "$(cat "$C/state")" = 3000 ] || fail 'transient bus case did not retain country 12'
[ "$(runtime_bytes)" = 410fb65d42 ] || fail 'transient bus case did not restore launcher bytes'
printf 'PASS transient navigation bus registration is tolerated\n'

make_case "$TMP/patch-fail"; : >"$C/fail-next-write"; run_case
[ "$RC" -eq 64 ] || fail "patch-write refusal returned $RC"
[ "$(cat "$C/state")" = 2000 ] || fail 'patch-write refusal changed the navigation process'
[ "$(runtime_bytes)" = 410fb65d42 ] || fail 'patch-write refusal did not preserve launcher bytes'
printf 'PASS patch-write failure restores and refuses\n'

make_case "$TMP/launch-fail"; : >"$C/fail-next-launch"; run_case
[ "$RC" -eq 65 ] || fail "launch-failure recovery returned $RC"
[ "$(cat "$C/state")" = 4000 ] || fail 'launch-failure recovery did not retain country 5'
[ "$(runtime_bytes)" = 410fb65d42 ] || fail 'launch-failure recovery did not restore launcher bytes'
grep -q 'rollback verified country=5' "$C/err" || fail 'launch-failure rollback receipt is missing'
printf 'PASS launch failure rolls back to AU country 5\n'

make_case "$TMP/wrong-bytes"
printf '\000\000\000\000\000' | /bin/dd of="$C/proc/1000/mem" bs=1 seek=214375 conv=notrunc 2>/dev/null
run_case
[ "$RC" -eq 64 ] && [ "$(cat "$C/state")" = 2000 ]
printf 'PASS wrong runtime preimage refuses\n'

make_case "$TMP/wrong-hash"; TEST_LAUNCHER_SHA=00; export TEST_LAUNCHER_SHA; run_case; unset TEST_LAUNCHER_SHA
[ "$RC" -eq 64 ] && grep -q 'AppLauncher hash mismatch' "$C/err"
printf 'PASS wrong launcher hash refuses\n'

make_case "$TMP/wrong-base"; sed -i.bak 's/r-xp 00000000/r-xp 00001000/' "$C/proc/1000/maps"; run_case
[ "$RC" -eq 64 ] && grep -q 'no unique zero-offset' "$C/err"
printf 'PASS wrong launcher mapping refuses\n'

grep -q '^trap cleanup 0$' "$SCRIPT"
grep -A22 '^cleanup()' "$SCRIPT" | grep -q 'restore_runtime_patch'
grep -A22 '^cleanup()' "$SCRIPT" | grep -q 'continue_launcher'
printf 'PASS exit trap owns byte restoration and launcher continuation\n'

sh -n "$SCRIPT"; sh -n "$0"
command -v dash >/dev/null 2>&1 && { dash -n "$SCRIPT"; dash -n "$0"; }
printf 'PASS POSIX syntax\n'
