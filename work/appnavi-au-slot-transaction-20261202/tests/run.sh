#!/bin/sh
set -eu

BASE=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
TX="$BASE/bin/au-slot-tx.sh"
TMPROOT=$(mktemp -d "${TMPDIR:-/tmp}/au-slot-tx-tests.XXXXXX")
trap 'rm -rf "$TMPROOT"' EXIT HUP INT TERM

PASS=0
REAL_UNZIP=$(command -v unzip)
REAL_CHMOD=$(command -v chmod)

ok() {
    PASS=$((PASS + 1))
    printf 'PASS %s\n' "$1"
}

fail() {
    printf 'FAIL %s\n' "$1" >&2
    exit 1
}

sha() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{print $1}'
    else
        shasum -a 256 "$1" | awk '{print $1}'
    fi
}

sha_text() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum | awk '{print $1}'
    else
        shasum -a 256 | awk '{print $1}'
    fi
}

mode_of() {
    if stat -c '%a' "$1" >/dev/null 2>&1; then
        stat -c '%a' "$1"
    else
        stat -f '%Lp' "$1"
    fi
}

tree_manifest() {
    root=$1
    find "$root" -type f | sort | while IFS= read -r path; do
        rel=${path#"$root"/}
        printf '%s\t%s\t%s\n' "$(sha "$path")" "$(mode_of "$path")" "$rel"
    done
}

snapshot_manifest() {
    root=$1
    find "$root" -type d -o -type f -o -type l | sort | while IFS= read -r path; do
        rel=${path#"$root"/}
        [ "$path" = "$root" ] && rel=.
        if stat -c '%a' "$path" >/dev/null 2>&1; then
            fields=$(stat -c '%a	%u	%g' "$path")
        else
            fields=$(printf '%s\t%s\t%s' "$(stat -f '%Lp' "$path")" \
                "$(stat -f '%u' "$path")" "$(stat -f '%g' "$path")")
        fi
        mode=${fields%%	*}
        rest=${fields#*	}
        uid=${rest%%	*}
        gid=${rest#*	}
        if command -v getfattr >/dev/null 2>&1; then
            smack=$(getfattr --only-values -n security.SMACK64 "$path" 2>/dev/null) ||
                smack=
            [ -n "$smack" ] || smack=-
        else
            smack=-
        fi
        if [ -L "$path" ]; then
            target=$(readlink "$path")
            printf 'l\t%s\t%s\t%s\t0\t%s\t%s\t%s\n' \
                "$mode" "$uid" "$gid" "$(printf '%s' "$target" | sha_text)" "$smack" "$rel"
        elif [ -d "$path" ]; then
            printf 'd\t%s\t%s\t%s\t0\t-\t%s\t%s\n' \
                "$mode" "$uid" "$gid" "$smack" "$rel"
        else
            printf 'f\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
                "$mode" "$uid" "$gid" "$(wc -c <"$path" | tr -d ' ')" \
                "$(sha "$path")" "$smack" "$rel"
        fi
    done
}

make_inputs() {
    work="$TMPROOT/inputs"
    mkdir -p "$work/app/Bin/Config/PRM6/AUS" "$work/map/DATA/NATION/AUS/MAP"
    printf 'stock fixture\n' >"$work/stock-appnavi"
    cp "$work/stock-appnavi" "$work/app/Bin/AppNavi"
    printf 'AU fixture\n' >"$work/app/Bin/AppNavi.sign"
    printf 'AUS config fixture\n' >"$work/app/Bin/Config/PRM6/AUS/LI_Config.bin"
    printf 'AU map fixture\n' >"$work/map/DATA/NATION/AUS/MAP/MAPVERSION.bin"
    printf 'spaced AU map fixture\n' >"$work/map/DATA/NATION/AUS/MAP/name with space.bin"
    tar -cf "$work/appnavi.tar" -C "$work/app" Bin
    (
        cd "$work/map"
        zip -q -r "$work/map.zip" DATA
    )

    : >"$work/map.tsv"
    unzip -Z1 "$work/map.zip" | while IFS= read -r member; do
        case "$member" in
            */)
                printf '%s\t0\t00000000\t0\n' "$member" >>"$work/map.tsv"
                ;;
            *)
                size=$(wc -c <"$work/map/$member" | tr -d ' ')
                printf '%s\t%s\t00000000\t0\n' "$member" "$size" >>"$work/map.tsv"
                ;;
        esac
    done

    : >"$work/appnavi.tsv"
    tar -tf "$work/appnavi.tar" | while IFS= read -r member; do
        case "$member" in
            */) continue ;;
        esac
        size=$(wc -c <"$work/app/$member" | tr -d ' ')
        printf '%s\t%s\t%s\n' "$member" "$size" "$(sha "$work/app/$member")" >>"$work/appnavi.tsv"
    done
    printf '%s\n' "$work"
}

new_root() {
    root=$1
    mkdir -p "$root/update" "$root/navi/Bin/Config/PRM6/EUR" \
        "$root/navi/DATA/NATION/EUR" "$root/navi2/Bin/Config/PRM6/EUR" \
        "$root/navi2/DATA/NATION/EUR" "$root/rw_data"
    cp "$INPUTS/stock-appnavi" "$root/navi/Bin/AppNavi"
    cp "$INPUTS/stock-appnavi" "$root/navi2/Bin/AppNavi"
    chmod 755 "$root/navi/Bin/AppNavi" "$root/navi2/Bin/AppNavi"
    chmod 700 "$root/navi2/Bin/AppNavi"
    chmod 750 "$root/navi2/Bin/Config/PRM6"
    i=0
    while [ "$i" -lt 20 ]; do
        printf 'old EU config\n'
        i=$((i + 1))
    done >"$root/navi/Bin/Config/PRM6/EUR/config.bin"
    i=0
    while [ "$i" -lt 20 ]; do
        printf 'old EU map\n'
        i=$((i + 1))
    done >"$root/navi/DATA/NATION/EUR/map.bin"
    printf 'old active EU config\n' >"$root/navi2/Bin/Config/PRM6/EUR/config.bin"
    printf 'old active EU map\n' >"$root/navi2/DATA/NATION/EUR/map.bin"
    printf '%s' /navi2/Bin/AppNavi >"$root/update/activeNaviPath"
    chmod 640 "$root/update/activeNaviPath"
    printf '%s\n' "$root"
}

tx() {
    root=$1
    state=$2
    shift 2
    "$TX" --root "$root" --state "$state" --no-remount --allow-nonroot \
        --allow-test-inputs --map-inventory "$INPUTS/map.tsv" \
        --appnavi-inventory "$INPUTS/appnavi.tsv" "$@"
}

prepare() {
    tx "$1" "$2" prepare --map-zip "$INPUTS/map.zip" --appnavi-tar "$INPUTS/appnavi.tar"
}

make_mount_fixture() {
    root=$1
    update_mode=$2
    mounts=$3
    stub=$4
    log=$5
    active_mode=${6:-ro}
    inactive_mode=${7:-ro}
    mkdir -p "$stub"
    {
        printf 'fake %s ext4 %s 0 0\n' "$root/update" "$update_mode"
        printf 'fake %s ext4 %s 0 0\n' "$root/navi" "$inactive_mode"
        printf 'fake %s ext4 %s 0 0\n' "$root/navi2" "$active_mode"
    } >"$mounts"
    : >"$log"
    cat >"$stub/mount" <<'EOF'
#!/bin/sh
set -eu
[ "$1" = -o ] || exit 2
case "$2" in
    remount,rw) mode=rw ;;
    remount,ro) mode=ro ;;
    *) exit 2 ;;
esac
target=$3
tmp="$AU_TX_PROC_MOUNTS.tmp.$$"
found=0
while IFS=' ' read -r device path type options dump pass; do
    if [ "$path" = "$target" ]; then
        options=$mode
        found=1
    fi
    printf '%s %s %s %s %s %s\n' "$device" "$path" "$type" "$options" "$dump" "$pass" >>"$tmp"
done <"$AU_TX_PROC_MOUNTS"
[ "$found" = 1 ] || { rm -f "$tmp"; exit 1; }
mv "$tmp" "$AU_TX_PROC_MOUNTS"
printf '%s %s\n' "$mode" "$target" >>"$AU_TX_MOUNT_LOG"
EOF
    chmod 755 "$stub/mount"
}

tx_mounted() {
    root=$1
    state=$2
    mounts=$3
    stub=$4
    log=$5
    shift 5
    AU_TX_PROC_MOUNTS="$mounts" AU_TX_MOUNT_LOG="$log" \
        PATH="$stub:$PATH" \
        "$TX" --root "$root" --state "$state" --allow-nonroot \
        --allow-test-inputs --map-inventory "$INPUTS/map.tsv" \
        --appnavi-inventory "$INPUTS/appnavi.tsv" "$@"
}

mount_mode() {
    mounts=$1
    path=$2
    while IFS=' ' read -r _device mount_path _type options _rest; do
        [ "$mount_path" = "$path" ] || continue
        printf '%s\n' "$options"
        return 0
    done <"$mounts"
    return 1
}

INPUTS=$(make_inputs)

# Default invocation and help are read-only.
ROOT1=$(new_root "$TMPROOT/root-default")
before=$(tree_manifest "$ROOT1")
"$TX" --root "$ROOT1" --no-remount --allow-nonroot >"$TMPROOT/default.out"
after=$(tree_manifest "$ROOT1")
[ "$(sed -n '1p' "$TMPROOT/default.out")" = "au-slot-tx $(cat "$BASE/VERSION")" ] ||
    fail "startup did not print VERSION"
[ "$before" = "$after" ] || fail "default changed fixture tree"
[ "$(cat "$ROOT1/update/activeNaviPath")" = /navi2/Bin/AppNavi ] ||
    fail "default changed pointer"
ok "default invocation is read-only"

# Successful prepare leaves active slot and pointer byte-identical.
ROOT2=$(new_root "$TMPROOT/root-prepare")
STATE2="$ROOT2/rw_data/tx"
active_before=$(tree_manifest "$ROOT2/navi2")
pointer_before=$(sha "$ROOT2/update/activeNaviPath")
prepare "$ROOT2" "$STATE2" >"$TMPROOT/prepare.out"
active_after=$(tree_manifest "$ROOT2/navi2")
[ "$active_before" = "$active_after" ] || fail "prepare changed active navi2"
[ "$pointer_before" = "$(sha "$ROOT2/update/activeNaviPath")" ] ||
    fail "prepare changed active pointer"
[ "$(sha "$ROOT2/navi/Bin/AppNavi")" = "$(sha "$INPUTS/app/Bin/AppNavi")" ] ||
    fail "inactive AppNavi was not installed"
[ "$(sha "$ROOT2/navi/Bin/Config/PRM6/AUS/LI_Config.bin")" = \
    "$(sha "$INPUTS/app/Bin/Config/PRM6/AUS/LI_Config.bin")" ] ||
    fail "case-preserved AUS config was not installed"
[ "$(mode_of "$ROOT2/navi/Bin/AppNavi")" = 700 ] ||
    fail "stock AppNavi mode was not applied"
[ "$(mode_of "$ROOT2/navi/Bin/Config/PRM6/AUS")" = 750 ] ||
    fail "stock directory mode was not applied to AUS"
[ ! -e "$ROOT2/navi/.au-slot-tx-tmp" ] || fail "prepare left temp directory"
[ "$(sed -n '1p' "$STATE2/status")" = prepared ] || fail "prepare status not prepared"
tx "$ROOT2" "$STATE2" verify >/dev/null || fail "verify rejected valid prepare"
ok "prepare is complete and keeps active slot/pointer immutable"

# The optimized snapshot is byte-identical to the independent v1.0.4-format
# oracle, including directories, spaces and a symlink.
ROOT20=$(new_root "$TMPROOT/root-snapshot-equivalence")
STATE20="$ROOT20/rw_data/tx"
mkdir -p "$ROOT20/navi/DATA/NATION/AUS/directory with space"
printf 'fixture with space\n' >"$ROOT20/navi/DATA/NATION/AUS/file with space.bin"
ln -s '../Bin/AppNavi' "$ROOT20/navi/DATA/NATION/AUS/appnavi-link"
snapshot_manifest "$ROOT20/navi" >"$TMPROOT/snapshot.expected"
prepare "$ROOT20" "$STATE20" >/dev/null
cmp -s "$TMPROOT/snapshot.expected" "$STATE20/inactive-preimage.manifest" ||
    fail "optimized snapshot differs byte-for-byte from the v1.0.4 format"
if find "$STATE20" -name 'inactive-preimage.manifest.tmp.*' | grep . >/dev/null; then
    fail "successful snapshot left temporary files"
fi
ok "snapshot manifest is byte-identical and has no temporary residue"

# A hashing failure midway through the scan must stop prepare before remount,
# remove partial snapshot files and preserve the active and inactive state.
ROOT21=$(new_root "$TMPROOT/root-snapshot-failure")
STATE21="$ROOT21/rw_data/tx"
mkdir -p "$TMPROOT/snapshot-hash-fail"
REAL_SHA256SUM=$(command -v sha256sum || :)
REAL_SHASUM=$(command -v shasum || :)
cat >"$TMPROOT/snapshot-hash-fail/sha256sum" <<'EOF'
#!/bin/sh
case "$*" in
    */navi/DATA/NATION/EUR/map.bin) exit 1 ;;
esac
if [ -n "${AU_TX_REAL_SHA256SUM:-}" ]; then
    exec "$AU_TX_REAL_SHA256SUM" "$@"
fi
exec "$AU_TX_REAL_SHASUM" -a 256 "$@"
EOF
chmod 755 "$TMPROOT/snapshot-hash-fail/sha256sum"
pointer21=$(sha "$ROOT21/update/activeNaviPath")
active21=$(tree_manifest "$ROOT21/navi2")
inactive21=$(tree_manifest "$ROOT21/navi")
if (
    AU_TX_REAL_SHA256SUM="$REAL_SHA256SUM"
    AU_TX_REAL_SHASUM="$REAL_SHASUM"
    PATH="$TMPROOT/snapshot-hash-fail:$PATH"
    export AU_TX_REAL_SHA256SUM AU_TX_REAL_SHASUM PATH
    prepare "$ROOT21" "$STATE21"
) >"$TMPROOT/snapshot-failure.out" 2>"$TMPROOT/snapshot-failure.err"; then
    fail "snapshot hash failure unexpectedly succeeded"
fi
[ "$pointer21" = "$(sha "$ROOT21/update/activeNaviPath")" ] ||
    fail "snapshot failure changed active pointer"
[ "$active21" = "$(tree_manifest "$ROOT21/navi2")" ] ||
    fail "snapshot failure changed active slot"
[ "$inactive21" = "$(tree_manifest "$ROOT21/navi")" ] ||
    fail "snapshot failure changed inactive slot"
[ "$(sed -n '1p' "$STATE21/status")" = FAILED ] ||
    fail "snapshot failure did not mark the transaction FAILED"
grep 'cannot complete inactive-slot snapshot' "$TMPROOT/snapshot-failure.err" >/dev/null ||
    fail "snapshot failure did not report its fail-closed boundary"
if find "$STATE21" -name 'inactive-preimage.manifest.tmp.*' | grep . >/dev/null; then
    fail "snapshot failure left partial metadata files"
fi
ok "snapshot failure is fail-closed, clean and mutation-free"

# A signal during the same scan also removes temporary metadata and leaves both
# slots and the pointer untouched.
ROOT22=$(new_root "$TMPROOT/root-snapshot-interrupt")
STATE22="$ROOT22/rw_data/tx"
mkdir -p "$TMPROOT/snapshot-hash-interrupt"
cat >"$TMPROOT/snapshot-hash-interrupt/sha256sum" <<'EOF'
#!/bin/sh
case "$*" in
    */navi/DATA/NATION/EUR/map.bin)
        printf '%s\n' "$$" >"$AU_TX_SNAPSHOT_HASH_PID"
        : >"$AU_TX_SNAPSHOT_MARKER"
        while :; do sleep 1; done
        ;;
esac
if [ -n "${AU_TX_REAL_SHA256SUM:-}" ]; then
    exec "$AU_TX_REAL_SHA256SUM" "$@"
fi
exec "$AU_TX_REAL_SHASUM" -a 256 "$@"
EOF
chmod 755 "$TMPROOT/snapshot-hash-interrupt/sha256sum"
pointer22=$(sha "$ROOT22/update/activeNaviPath")
active22=$(tree_manifest "$ROOT22/navi2")
inactive22=$(tree_manifest "$ROOT22/navi")
AU_TX_REAL_SHA256SUM="$REAL_SHA256SUM" \
AU_TX_REAL_SHASUM="$REAL_SHASUM" \
AU_TX_SNAPSHOT_HASH_PID="$TMPROOT/snapshot-hash.pid" \
AU_TX_SNAPSHOT_MARKER="$TMPROOT/snapshot-hash.marker" \
PATH="$TMPROOT/snapshot-hash-interrupt:$PATH" \
    "$TX" --root "$ROOT22" --state "$STATE22" --no-remount --allow-nonroot \
    --allow-test-inputs --map-inventory "$INPUTS/map.tsv" \
    --appnavi-inventory "$INPUTS/appnavi.tsv" prepare \
    --map-zip "$INPUTS/map.zip" --appnavi-tar "$INPUTS/appnavi.tar" \
    >"$TMPROOT/snapshot-interrupt.out" 2>"$TMPROOT/snapshot-interrupt.err" &
txpid=$!
i=0
while [ ! -s "$TMPROOT/snapshot-hash.pid" ] && [ "$i" -lt 20 ]; do
    sleep 1
    i=$((i + 1))
done
[ -s "$TMPROOT/snapshot-hash.pid" ] || {
    kill "$txpid" 2>/dev/null || :
    fail "snapshot interruption stub did not start"
}
hashpid=$(sed -n '1p' "$TMPROOT/snapshot-hash.pid")
kill -TERM "$txpid" "$hashpid" 2>/dev/null || :
set +e
wait "$txpid"
interrupt22_rc=$?
set -e
[ "$interrupt22_rc" -ne 0 ] || fail "interrupted snapshot unexpectedly succeeded"
[ "$pointer22" = "$(sha "$ROOT22/update/activeNaviPath")" ] ||
    fail "snapshot interruption changed active pointer"
[ "$active22" = "$(tree_manifest "$ROOT22/navi2")" ] ||
    fail "snapshot interruption changed active slot"
[ "$inactive22" = "$(tree_manifest "$ROOT22/navi")" ] ||
    fail "snapshot interruption changed inactive slot"
[ "$(sed -n '1p' "$STATE22/status")" = FAILED ] ||
    fail "snapshot interruption did not mark the transaction FAILED"
if find "$STATE22" -name 'inactive-preimage.manifest.tmp.*' | grep . >/dev/null; then
    fail "snapshot interruption left partial metadata files"
fi
ok "snapshot interruption is clean and mutation-free"

# A failed row append must stop before publishing the snapshot or remounting.
# Source verification has completed at this point, so the state directory may
# record only the failure marker; active and inactive state remain untouched.
ROOT25=$(new_root "$TMPROOT/root-snapshot-row-failure")
STATE25="$ROOT25/rw_data/tx"
MOUNTS25="$TMPROOT/mounts-snapshot-row-failure"
MOUNTSTUB25="$TMPROOT/mountstub-snapshot-row-failure"
MOUNTLOG25="$TMPROOT/mountlog-snapshot-row-failure"
make_mount_fixture "$ROOT25" rw "$MOUNTS25" "$MOUNTSTUB25" "$MOUNTLOG25"
pointer25=$(sha "$ROOT25/update/activeNaviPath")
active25=$(tree_manifest "$ROOT25/navi2")
inactive25=$(tree_manifest "$ROOT25/navi")
if AU_TX_SNAPSHOT_FAIL_ROW=2 AU_TX_PROC_MOUNTS="$MOUNTS25" \
    AU_TX_MOUNT_LOG="$MOUNTLOG25" PATH="$MOUNTSTUB25:$PATH" \
    "$TX" --root "$ROOT25" --state "$STATE25" --allow-nonroot \
    --allow-test-inputs --map-inventory "$INPUTS/map.tsv" \
    --appnavi-inventory "$INPUTS/appnavi.tsv" prepare \
    --map-zip "$INPUTS/map.zip" --appnavi-tar "$INPUTS/appnavi.tar" \
    >"$TMPROOT/snapshot-row-failure.out" \
    2>"$TMPROOT/snapshot-row-failure.err"; then
    fail "injected snapshot row write failure unexpectedly succeeded"
fi
grep 'injected snapshot row write failure' "$TMPROOT/snapshot-row-failure.err" >/dev/null ||
    fail "snapshot row failure did not identify the failed append"
grep 'cannot complete inactive-slot snapshot' "$TMPROOT/snapshot-row-failure.err" >/dev/null ||
    fail "snapshot row failure did not stop prepare"
[ ! -e "$STATE25/inactive-preimage.manifest" ] ||
    fail "snapshot row failure published a partial manifest"
[ ! -e "$STATE25/transaction.env" ] ||
    fail "snapshot row failure published transaction state"
[ ! -e "$STATE25/pointer.before.sha256" ] ||
    fail "snapshot row failure advanced prepared metadata"
[ ! -e "$STATE25/installed.tsv" ] ||
    fail "snapshot row failure reached installed inventory publication"
if find "$STATE25" -name 'inactive-preimage.manifest.tmp.*' | grep . >/dev/null; then
    fail "snapshot row failure left partial manifest files"
fi
[ ! -s "$MOUNTLOG25" ] ||
    fail "snapshot row failure remounted an inactive slot"
[ "$pointer25" = "$(sha "$ROOT25/update/activeNaviPath")" ] ||
    fail "snapshot row failure changed active pointer"
[ "$active25" = "$(tree_manifest "$ROOT25/navi2")" ] ||
    fail "snapshot row failure changed active slot"
[ "$inactive25" = "$(tree_manifest "$ROOT25/navi")" ] ||
    fail "snapshot row failure changed inactive slot"
[ "$(sed -n '1p' "$STATE25/status")" = FAILED ] ||
    fail "snapshot row failure did not record FAILED"
ok "snapshot row write failure publishes no manifest and never remounts"

# Available SMACK metadata is applied and required during verification.
ROOT11=$(new_root "$TMPROOT/root-smack")
STATE11="$ROOT11/rw_data/tx"
mkdir -p "$TMPROOT/smackstub"
cat >"$TMPROOT/smackstub/getfattr" <<'EOF'
#!/bin/sh
case "$*" in
    *"/navi/"*|*"/navi")
        if [ -e "${AU_TX_SMACK_APPLIED:-}" ]; then
            printf '%s' StockLabel
        else
            printf '%s' OtherLabel
        fi
        ;;
    *)
        printf '%s' StockLabel
        ;;
esac
EOF
cat >"$TMPROOT/smackstub/setfattr" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >>"$AU_TX_SMACK_LOG"
: >"$AU_TX_SMACK_APPLIED"
EOF
chmod 755 "$TMPROOT/smackstub/getfattr" "$TMPROOT/smackstub/setfattr"
: >"$TMPROOT/smack.log"
rm -f "$TMPROOT/smack.applied"
(
    AU_TX_SMACK_LOG="$TMPROOT/smack.log"
    AU_TX_SMACK_APPLIED="$TMPROOT/smack.applied"
    PATH="$TMPROOT/smackstub:$PATH"
    export AU_TX_SMACK_LOG AU_TX_SMACK_APPLIED PATH
    prepare "$ROOT11" "$STATE11"
    tx "$ROOT11" "$STATE11" verify
) >"$TMPROOT/smack.out" 2>"$TMPROOT/smack.err" ||
    fail "SMACK apply/verify path failed"
grep 'security.SMACK64' "$TMPROOT/smack.log" >/dev/null ||
    fail "SMACK label was never applied"
grep '/navi/' "$TMPROOT/smack.log" >/dev/null ||
    fail "SMACK label was not applied to installed payload"
ok "available SMACK labels are applied and verified"

# A current label exactly matching the stock analog already satisfies the
# requested metadata. setfattr is modelled as EPERM to prove no no-op write is
# attempted, while prepare and verify must still succeed.
ROOT23=$(new_root "$TMPROOT/root-smack-same")
STATE23="$ROOT23/rw_data/tx"
mkdir -p "$TMPROOT/smack-same"
cat >"$TMPROOT/smack-same/getfattr" <<'EOF'
#!/bin/sh
printf '%s' StockLabel
EOF
cat >"$TMPROOT/smack-same/setfattr" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >>"$AU_TX_SMACK_LOG"
printf '%s\n' 'setfattr: Permission denied' >&2
exit 1
EOF
chmod 755 "$TMPROOT/smack-same/getfattr" "$TMPROOT/smack-same/setfattr"
rm -f "$TMPROOT/smack-same.log"
(
    AU_TX_SMACK_LOG="$TMPROOT/smack-same.log"
    PATH="$TMPROOT/smack-same:$PATH"
    export AU_TX_SMACK_LOG PATH
    prepare "$ROOT23" "$STATE23"
    tx "$ROOT23" "$STATE23" verify
) >"$TMPROOT/smack-same.out" 2>"$TMPROOT/smack-same.err" ||
    fail "same-label SMACK path failed despite no write being needed"
[ ! -e "$TMPROOT/smack-same.log" ] ||
    fail "same-label SMACK path invoked setfattr"
ok "same-label SMACK metadata avoids setfattr and succeeds"

# If the destination differs, EPERM from setfattr remains fatal. Cleanup must
# remove the extraction temporary directory and restore /navi read-only.
ROOT24=$(new_root "$TMPROOT/root-smack-different")
STATE24="$ROOT24/rw_data/tx"
MOUNTS24="$TMPROOT/mounts-smack-different"
MOUNTSTUB24="$TMPROOT/mountstub-smack-different"
MOUNTLOG24="$TMPROOT/mountlog-smack-different"
make_mount_fixture "$ROOT24" rw "$MOUNTS24" "$MOUNTSTUB24" "$MOUNTLOG24"
mkdir -p "$TMPROOT/smack-different"
cat >"$TMPROOT/smack-different/getfattr" <<'EOF'
#!/bin/sh
case "$*" in
    *"/navi/"*|*"/navi") printf '%s' OtherLabel ;;
    *) printf '%s' StockLabel ;;
esac
EOF
cat >"$TMPROOT/smack-different/setfattr" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >>"$AU_TX_SMACK_LOG"
printf '%s\n' 'setfattr: Permission denied' >&2
exit 1
EOF
chmod 755 "$TMPROOT/smack-different/getfattr" "$TMPROOT/smack-different/setfattr"
: >"$TMPROOT/smack-different.log"
pointer24=$(sha "$ROOT24/update/activeNaviPath")
active24=$(tree_manifest "$ROOT24/navi2")
if AU_TX_PROC_MOUNTS="$MOUNTS24" AU_TX_MOUNT_LOG="$MOUNTLOG24" \
    AU_TX_SMACK_LOG="$TMPROOT/smack-different.log" \
    PATH="$TMPROOT/smack-different:$MOUNTSTUB24:$PATH" \
    "$TX" --root "$ROOT24" --state "$STATE24" --allow-nonroot \
    --allow-test-inputs --map-inventory "$INPUTS/map.tsv" \
    --appnavi-inventory "$INPUTS/appnavi.tsv" prepare \
    --map-zip "$INPUTS/map.zip" --appnavi-tar "$INPUTS/appnavi.tar" \
    >"$TMPROOT/smack-different.out" 2>"$TMPROOT/smack-different.err"; then
    fail "differing-label SMACK EPERM unexpectedly succeeded"
fi
[ -s "$TMPROOT/smack-different.log" ] ||
    fail "differing-label SMACK path did not attempt setfattr"
grep 'security.SMACK64' "$TMPROOT/smack-different.log" >/dev/null ||
    fail "differing-label SMACK path did not set security.SMACK64"
grep 'cannot apply stock .*metadata' "$TMPROOT/smack-different.err" >/dev/null ||
    fail "differing-label SMACK failure did not name metadata application"
[ ! -e "$ROOT24/navi/.au-slot-tx-tmp" ] ||
    fail "differing-label SMACK failure left extraction temporary state"
[ "$(sed -n '1p' "$STATE24/status")" = FAILED ] ||
    fail "differing-label SMACK failure did not record FAILED"
[ "$(mount_mode "$MOUNTS24" "$ROOT24/navi")" = ro ] ||
    fail "differing-label SMACK failure did not restore /navi read-only"
grep "rw $ROOT24/navi" "$MOUNTLOG24" >/dev/null ||
    fail "differing-label SMACK fixture never remounted /navi read-write"
grep "ro $ROOT24/navi" "$MOUNTLOG24" >/dev/null ||
    fail "differing-label SMACK failure did not remount /navi read-only"
[ "$pointer24" = "$(sha "$ROOT24/update/activeNaviPath")" ] ||
    fail "differing-label SMACK failure changed pointer"
[ "$active24" = "$(tree_manifest "$ROOT24/navi2")" ] ||
    fail "differing-label SMACK failure changed active slot"
ok "differing-label SMACK EPERM remains fail-closed and cleaned up"

# Foreign active state is refused without touching pointer or inactive data.
ROOT3=$(new_root "$TMPROOT/root-foreign")
printf 'foreign\n' >"$ROOT3/navi2/Bin/AppNavi"
STATE3="$ROOT3/rw_data/tx"
pointer3=$(sha "$ROOT3/update/activeNaviPath")
inactive3=$(tree_manifest "$ROOT3/navi")
if prepare "$ROOT3" "$STATE3" >"$TMPROOT/foreign.out" 2>"$TMPROOT/foreign.err"; then
    fail "foreign active slot was accepted"
fi
[ "$pointer3" = "$(sha "$ROOT3/update/activeNaviPath")" ] ||
    fail "foreign refusal changed pointer"
[ "$inactive3" = "$(tree_manifest "$ROOT3/navi")" ] ||
    fail "foreign refusal changed inactive slot"
ok "foreign active state is refused"

# A wrong pointer is also foreign state.
ROOT4=$(new_root "$TMPROOT/root-pointer")
printf '%s\n' /navi/Bin/AppNavi >"$ROOT4/update/activeNaviPath"
STATE4="$ROOT4/rw_data/tx"
if prepare "$ROOT4" "$STATE4" >"$TMPROOT/pointer.out" 2>"$TMPROOT/pointer.err"; then
    fail "foreign pointer was accepted"
fi
[ "$(cat "$ROOT4/update/activeNaviPath")" = /navi/Bin/AppNavi ] ||
    fail "foreign pointer refusal changed pointer"
ok "foreign pointer is refused"

# Installed inventory tampering blocks verify and activation.
ROOT5=$(new_root "$TMPROOT/root-verify")
STATE5="$ROOT5/rw_data/tx"
prepare "$ROOT5" "$STATE5" >/dev/null
printf 'tampered\n' >"$ROOT5/navi/DATA/NATION/AUS/MAP/MAPVERSION.bin"
if tx "$ROOT5" "$STATE5" verify >"$TMPROOT/verify.out" 2>"$TMPROOT/verify.err"; then
    fail "verify accepted a modified payload"
fi
if tx "$ROOT5" "$STATE5" activate >"$TMPROOT/activate-bad.out" 2>"$TMPROOT/activate-bad.err"; then
    fail "activation accepted a modified payload"
fi
[ "$(cat "$ROOT5/update/activeNaviPath")" = /navi2/Bin/AppNavi ] ||
    fail "failed activation changed pointer"
ok "full installed inventory verification blocks bad activation"

# Source archive extras are refused.
ROOT6=$(new_root "$TMPROOT/root-extra")
STATE6="$ROOT6/rw_data/tx"
mkdir -p "$TMPROOT/extra/Bin"
printf 'extra\n' >"$TMPROOT/extra/Bin/Extra.bin"
cp "$INPUTS/appnavi.tar" "$TMPROOT/appnavi-extra.tar"
tar -rf "$TMPROOT/appnavi-extra.tar" -C "$TMPROOT/extra" Bin/Extra.bin
if tx "$ROOT6" "$STATE6" prepare --map-zip "$INPUTS/map.zip" \
    --appnavi-tar "$TMPROOT/appnavi-extra.tar" >"$TMPROOT/extra.out" 2>"$TMPROOT/extra.err"; then
    fail "extra source archive member was accepted"
fi
[ "$(cat "$ROOT6/update/activeNaviPath")" = /navi2/Bin/AppNavi ] ||
    fail "source inventory refusal changed pointer"
ok "source archive inventory is exact"

# BusyBox unzip has no -Z1; its -l fallback retains complete names and still
# rejects an extra source member before any slot mutation.
mkdir -p "$TMPROOT/unzip-fallback"
cat >"$TMPROOT/unzip-fallback/unzip" <<'EOF'
#!/bin/sh
if [ "${1:-}" = -h ]; then
    printf '%s\n' 'BusyBox unzip usage: unzip [-lnopq] FILE'
    exit 1
fi
if [ "${1:-}" = -Z1 ]; then
    exit 1
fi
if [ "${1:-}" = -t ]; then
    printf '%s\n' 'unexpected unsupported -t invocation' >&2
    exit 97
fi
if [ "${1:-}" = -l ]; then
    archive=$2
    printf 'Archive:  %s\n' "$archive"
    printf '%s\n' '  Length      Date    Time    Name'
    printf '%s\n' '---------  ---------- -----   ----'
    if [ "${AU_TX_UNZIP_MALFORMED:-0}" = 1 ]; then
        printf '%s\n' 'this is not a member row'
        exit 0
    fi
    "$AU_TX_REAL_UNZIP" -Z1 "$archive" | while IFS= read -r member; do
        printf '%9s  12-02-2026 18:09   %s\n' 0 "$member"
    done
    printf '%s\n' ' --------                     -------'
    printf '%s\n' '        0                     0 files'
    exit 0
fi
exec "$AU_TX_REAL_UNZIP" "$@"
EOF
chmod 755 "$TMPROOT/unzip-fallback/unzip"
ROOT14=$(new_root "$TMPROOT/root-unzip-fallback")
STATE14="$ROOT14/rw_data/tx"
(
    AU_TX_REAL_UNZIP="$REAL_UNZIP"
    PATH="$TMPROOT/unzip-fallback:$PATH"
    export AU_TX_REAL_UNZIP PATH
    prepare "$ROOT14" "$STATE14"
) >"$TMPROOT/unzip-fallback.out" 2>"$TMPROOT/unzip-fallback.err" ||
    fail "BusyBox unzip -l fallback rejected exact archive"
[ -f "$ROOT14/navi/DATA/NATION/AUS/MAP/name with space.bin" ] ||
    fail "BusyBox unzip -l fallback lost a member name containing spaces"
grep 'NOTICE: unzip has no -t mode' "$TMPROOT/unzip-fallback.out" >/dev/null ||
    fail "BusyBox unzip fallback did not disclose the fixed-SHA integrity path"
ok "BusyBox unzip listing fallback preserves exact member names"

mkdir -p "$TMPROOT/map-extra/DATA/NATION/AUS/MAP"
printf 'extra map member\n' >"$TMPROOT/map-extra/DATA/NATION/AUS/MAP/EXTRA.bin"
cp "$INPUTS/map.zip" "$TMPROOT/map-extra.zip"
(
    cd "$TMPROOT/map-extra"
    zip -q "$TMPROOT/map-extra.zip" DATA/NATION/AUS/MAP/EXTRA.bin
)
ROOT15=$(new_root "$TMPROOT/root-unzip-extra")
STATE15="$ROOT15/rw_data/tx"
if (
    AU_TX_REAL_UNZIP="$REAL_UNZIP"
    PATH="$TMPROOT/unzip-fallback:$PATH"
    export AU_TX_REAL_UNZIP PATH
    tx "$ROOT15" "$STATE15" prepare --map-zip "$TMPROOT/map-extra.zip" \
        --appnavi-tar "$INPUTS/appnavi.tar"
) >"$TMPROOT/unzip-extra.out" 2>"$TMPROOT/unzip-extra.err"; then
    fail "BusyBox unzip fallback accepted an extra map member"
fi
[ "$(cat "$ROOT15/update/activeNaviPath")" = /navi2/Bin/AppNavi ] ||
    fail "BusyBox unzip fallback refusal changed pointer"
ok "BusyBox unzip listing fallback rejects extra members"

ROOT16=$(new_root "$TMPROOT/root-unzip-malformed")
STATE16="$ROOT16/rw_data/tx"
if (
    AU_TX_REAL_UNZIP="$REAL_UNZIP"
    AU_TX_UNZIP_MALFORMED=1
    PATH="$TMPROOT/unzip-fallback:$PATH"
    export AU_TX_REAL_UNZIP AU_TX_UNZIP_MALFORMED PATH
    prepare "$ROOT16" "$STATE16"
) >"$TMPROOT/unzip-malformed.out" 2>"$TMPROOT/unzip-malformed.err"; then
    fail "BusyBox unzip fallback accepted malformed listing output"
fi
[ "$(cat "$ROOT16/update/activeNaviPath")" = /navi2/Bin/AppNavi ] ||
    fail "malformed unzip listing refusal changed pointer"
ok "BusyBox unzip listing fallback fails closed on malformed output"

# The physical stock baseline has /update rw and both navigation slots ro.
# Prepare must accept it and pointer operations must preserve that mode.
ROOT12=$(new_root "$TMPROOT/root-update-rw")
STATE12="$ROOT12/rw_data/tx"
MOUNTS12="$TMPROOT/mounts-update-rw"
MOUNTSTUB12="$TMPROOT/mountstub-update-rw"
MOUNTLOG12="$TMPROOT/mountlog-update-rw"
make_mount_fixture "$ROOT12" rw "$MOUNTS12" "$MOUNTSTUB12" "$MOUNTLOG12"
tx_mounted "$ROOT12" "$STATE12" "$MOUNTS12" "$MOUNTSTUB12" "$MOUNTLOG12" \
    prepare --map-zip "$INPUTS/map.zip" --appnavi-tar "$INPUTS/appnavi.tar" >/dev/null
[ "$(mount_mode "$MOUNTS12" "$ROOT12/update")" = rw ] ||
    fail "prepare changed stock rw /update mode"
tx_mounted "$ROOT12" "$STATE12" "$MOUNTS12" "$MOUNTSTUB12" "$MOUNTLOG12" activate >/dev/null
tx_mounted "$ROOT12" "$STATE12" "$MOUNTS12" "$MOUNTSTUB12" "$MOUNTLOG12" rollback >/dev/null
[ "$(mount_mode "$MOUNTS12" "$ROOT12/update")" = rw ] ||
    fail "pointer operations changed stock rw /update mode"
if grep "$ROOT12/update" "$MOUNTLOG12" >/dev/null; then
    fail "stock rw /update was unnecessarily remounted"
fi
ok "stock read-write update mount is accepted and preserved"

# A read-only /update variant is remounted only for the pointer write and is
# restored read-only afterward.
ROOT13=$(new_root "$TMPROOT/root-update-ro")
STATE13="$ROOT13/rw_data/tx"
MOUNTS13="$TMPROOT/mounts-update-ro"
MOUNTSTUB13="$TMPROOT/mountstub-update-ro"
MOUNTLOG13="$TMPROOT/mountlog-update-ro"
make_mount_fixture "$ROOT13" ro "$MOUNTS13" "$MOUNTSTUB13" "$MOUNTLOG13"
tx_mounted "$ROOT13" "$STATE13" "$MOUNTS13" "$MOUNTSTUB13" "$MOUNTLOG13" \
    prepare --map-zip "$INPUTS/map.zip" --appnavi-tar "$INPUTS/appnavi.tar" >/dev/null
tx_mounted "$ROOT13" "$STATE13" "$MOUNTS13" "$MOUNTSTUB13" "$MOUNTLOG13" activate >/dev/null
[ "$(mount_mode "$MOUNTS13" "$ROOT13/update")" = ro ] ||
    fail "originally ro /update was not restored"
grep "rw $ROOT13/update" "$MOUNTLOG13" >/dev/null ||
    fail "originally ro /update was not remounted rw for activation"
grep "ro $ROOT13/update" "$MOUNTLOG13" >/dev/null ||
    fail "originally ro /update was not remounted ro after activation"
ok "read-only update mount is restored after activation"

# The active slot read-only gate remains mandatory.
ROOT17=$(new_root "$TMPROOT/root-active-rw")
STATE17="$ROOT17/rw_data/tx"
MOUNTS17="$TMPROOT/mounts-active-rw"
MOUNTSTUB17="$TMPROOT/mountstub-active-rw"
MOUNTLOG17="$TMPROOT/mountlog-active-rw"
make_mount_fixture "$ROOT17" rw "$MOUNTS17" "$MOUNTSTUB17" "$MOUNTLOG17" rw
if tx_mounted "$ROOT17" "$STATE17" "$MOUNTS17" "$MOUNTSTUB17" "$MOUNTLOG17" \
    prepare --map-zip "$INPUTS/map.zip" --appnavi-tar "$INPUTS/appnavi.tar" \
    >"$TMPROOT/active-rw.out" 2>"$TMPROOT/active-rw.err"; then
    fail "read-write active navi2 slot was accepted"
fi
[ "$(cat "$ROOT17/update/activeNaviPath")" = /navi2/Bin/AppNavi ] ||
    fail "active-slot mount refusal changed pointer"
ok "active navi2 slot must remain read-only"

# The inactive slot has the matching read-only admission gate. Failure occurs
# before source verification, snapshot creation, state creation or remount.
ROOT26=$(new_root "$TMPROOT/root-inactive-rw")
STATE26="$ROOT26/rw_data/tx"
MOUNTS26="$TMPROOT/mounts-inactive-rw"
MOUNTSTUB26="$TMPROOT/mountstub-inactive-rw"
MOUNTLOG26="$TMPROOT/mountlog-inactive-rw"
make_mount_fixture "$ROOT26" rw "$MOUNTS26" "$MOUNTSTUB26" "$MOUNTLOG26" ro rw
pointer26=$(sha "$ROOT26/update/activeNaviPath")
active26=$(tree_manifest "$ROOT26/navi2")
inactive26=$(tree_manifest "$ROOT26/navi")
if tx_mounted "$ROOT26" "$STATE26" "$MOUNTS26" "$MOUNTSTUB26" "$MOUNTLOG26" \
    prepare --map-zip "$TMPROOT/source-must-not-be-read.zip" \
    --appnavi-tar "$TMPROOT/source-must-not-be-read.tar" \
    >"$TMPROOT/inactive-rw.out" 2>"$TMPROOT/inactive-rw.err"; then
    fail "read-write inactive navi slot was accepted"
fi
grep 'inactive slot is not mounted read-only' "$TMPROOT/inactive-rw.err" >/dev/null ||
    fail "inactive-rw refusal was not the first prepare gate"
[ ! -e "$STATE26" ] ||
    fail "inactive-rw refusal created transaction state"
[ ! -e "$STATE26/map.inventory" ] ||
    fail "inactive-rw refusal reached source verification"
[ ! -e "$STATE26/inactive-preimage.manifest" ] ||
    fail "inactive-rw refusal reached snapshot creation"
[ ! -s "$MOUNTLOG26" ] ||
    fail "inactive-rw refusal remounted a slot"
[ "$pointer26" = "$(sha "$ROOT26/update/activeNaviPath")" ] ||
    fail "inactive-rw refusal changed pointer"
[ "$active26" = "$(tree_manifest "$ROOT26/navi2")" ] ||
    fail "inactive-rw refusal changed active slot"
[ "$inactive26" = "$(tree_manifest "$ROOT26/navi")" ] ||
    fail "inactive-rw refusal changed inactive slot"
ok "read-write inactive navi is refused before source, snapshot or remount"

# A partial same-inode pointer write restores the exact preimage and returns
# /update to read-only without creating or replacing a pointer inode.
ROOT18=$(new_root "$TMPROOT/root-update-ro-failure")
STATE18="$ROOT18/rw_data/tx"
MOUNTS18="$TMPROOT/mounts-update-ro-failure"
MOUNTSTUB18="$TMPROOT/mountstub-update-ro-failure"
MOUNTLOG18="$TMPROOT/mountlog-update-ro-failure"
make_mount_fixture "$ROOT18" ro "$MOUNTS18" "$MOUNTSTUB18" "$MOUNTLOG18"
tx_mounted "$ROOT18" "$STATE18" "$MOUNTS18" "$MOUNTSTUB18" "$MOUNTLOG18" \
    prepare --map-zip "$INPUTS/map.zip" --appnavi-tar "$INPUTS/appnavi.tar" >/dev/null
inode18=$(stat -f '%i' "$ROOT18/update/activeNaviPath" 2>/dev/null || \
    stat -c '%i' "$ROOT18/update/activeNaviPath")
if AU_TX_TEST_PARTIAL_POINTER_WRITE=1 AU_TX_PROC_MOUNTS="$MOUNTS18" \
    AU_TX_MOUNT_LOG="$MOUNTLOG18" PATH="$MOUNTSTUB18:$PATH" \
    "$TX" --root "$ROOT18" --state "$STATE18" --allow-nonroot \
    --allow-test-inputs --map-inventory "$INPUTS/map.tsv" \
    --appnavi-inventory "$INPUTS/appnavi.tsv" activate \
    >"$TMPROOT/update-ro-failure.out" 2>"$TMPROOT/update-ro-failure.err"; then
    fail "activation succeeded after injected partial pointer write"
fi
[ "$(mount_mode "$MOUNTS18" "$ROOT18/update")" = ro ] ||
    fail "failed activation did not restore /update read-only"
[ "$(cat "$ROOT18/update/activeNaviPath")" = /navi2/Bin/AppNavi ] ||
    fail "failed activation changed pointer"
[ "$(stat -f '%i' "$ROOT18/update/activeNaviPath" 2>/dev/null || stat -c '%i' "$ROOT18/update/activeNaviPath")" = "$inode18" ] ||
    fail "failed activation replaced the pointer inode"
ok "partial same-inode activation restores exact pointer and update mount mode"

# Exercise byte arithmetic above signed 32-bit range without touching a real
# slot. The later fixture-size mismatch is expected; the calculated growth must
# remain numeric and larger than 2 GiB.
LARGE_MAP_INVENTORY="$TMPROOT/map-large.tsv"
while IFS='	' read -r rel size crc method; do
    case "$rel" in
        */MAPVERSION.bin) size=3000000000 ;;
    esac
    printf '%s\t%s\t%s\t%s\n' "$rel" "$size" "$crc" "$method"
done <"$INPUTS/map.tsv" >"$LARGE_MAP_INVENTORY"
ROOT19=$(new_root "$TMPROOT/root-large-arithmetic")
STATE19="$ROOT19/rw_data/tx"
if "$TX" --root "$ROOT19" --state "$STATE19" --no-remount --allow-nonroot \
    --allow-test-inputs --map-inventory "$LARGE_MAP_INVENTORY" \
    --appnavi-inventory "$INPUTS/appnavi.tsv" prepare \
    --map-zip "$INPUTS/map.zip" --appnavi-tar "$INPUTS/appnavi.tar" \
    >"$TMPROOT/large-arithmetic.out" 2>"$TMPROOT/large-arithmetic.err"; then
    fail "large arithmetic fixture unexpectedly completed"
fi
large_required=$(sed -n 's/.*required_extra=\([0-9][0-9]*\).*/\1/p' "$TMPROOT/large-arithmetic.out" | sed -n '1p')
[ -n "$large_required" ] && [ "$large_required" -gt 2147483647 ] ||
    fail "required-space arithmetic did not preserve a value above 2 GiB"
ok "target byte arithmetic preserves values above 32-bit range"

if grep 'awk -v' "$TX" >/dev/null; then
    fail "target script retains vendor-incompatible awk -v"
fi
ok "target script avoids vendor-incompatible awk -v"

# Interrupted extraction removes hidden temp state and never changes the pointer.
ROOT7=$(new_root "$TMPROOT/root-interrupt")
STATE7="$ROOT7/rw_data/tx"
mkdir -p "$TMPROOT/stub"
cat >"$TMPROOT/stub/tar" <<'EOF'
#!/bin/sh
countfile=$AU_TX_COUNT
if [ "$1" = -xOf ]; then
    n=0
    [ -r "$countfile" ] && n=$(cat "$countfile")
    n=$((n + 1))
    printf '%s\n' "$n" >"$countfile"
    if [ "$n" -ge 4 ]; then
        /usr/bin/tar "$@" | head -c 1
        exit 1
    fi
fi
exec /usr/bin/tar "$@"
EOF
chmod 755 "$TMPROOT/stub/tar"
rm -f "$TMPROOT/tar-count"
pointer7=$(sha "$ROOT7/update/activeNaviPath")
active7=$(tree_manifest "$ROOT7/navi2")
set +e
(
    AU_TX_COUNT="$TMPROOT/tar-count"
    PATH="$TMPROOT/stub:$PATH"
    export AU_TX_COUNT PATH
    prepare "$ROOT7" "$STATE7"
) >"$TMPROOT/interrupt.out" 2>"$TMPROOT/interrupt.err"
interrupt_rc=$?
set -e
if [ "$interrupt_rc" -eq 0 ]; then
    fail "interrupted extraction unexpectedly succeeded"
fi
[ "$pointer7" = "$(sha "$ROOT7/update/activeNaviPath")" ] ||
    fail "interrupted extraction changed pointer"
[ "$active7" = "$(tree_manifest "$ROOT7/navi2")" ] ||
    fail "interrupted extraction changed active slot"
[ ! -e "$ROOT7/navi/.au-slot-tx-tmp" ] || fail "interrupted extraction left temp files"
[ "$(sed -n '1p' "$STATE7/status")" = FAILED ] || fail "interrupted state lacks FAILED marker"
ok "interrupted extraction cleans temp files and preserves pointer"

# Space pressure prunes only recognized inactive regional directories.
ROOT10=$(new_root "$TMPROOT/root-space")
STATE10="$ROOT10/rw_data/tx"
mkdir -p "$TMPROOT/spacestub"
cat >"$TMPROOT/spacestub/df" <<'EOF'
#!/bin/sh
n=0
[ -r "$AU_TX_DF_COUNT" ] && n=$(cat "$AU_TX_DF_COUNT")
n=$((n + 1))
printf '%s\n' "$n" >"$AU_TX_DF_COUNT"
available=65536
[ "$n" -gt 1 ] && available=66560
printf '%s\n' 'Filesystem 1024-blocks Used Available Capacity Mounted'
printf 'fake 1 1 %s 1%% /\n' "$available"
EOF
chmod 755 "$TMPROOT/spacestub/df"
rm -f "$TMPROOT/df-count"
set +e
(
    AU_TX_DF_COUNT="$TMPROOT/df-count"
    PATH="$TMPROOT/spacestub:$PATH"
    export AU_TX_DF_COUNT PATH
    prepare "$ROOT10" "$STATE10"
) >"$TMPROOT/space.out" 2>"$TMPROOT/space.err"
space_rc=$?
set -e
[ "$space_rc" -eq 0 ] || fail "space-pressure prepare failed"
[ -s "$STATE10/prune-plan.tsv" ] || fail "space-pressure test did not plan a prune"
if grep -v '/EUR$' "$STATE10/prune-plan.tsv" >/dev/null; then
    fail "prune plan included a non-EUR regional directory"
fi
[ -f "$ROOT10/navi/DATA/NATION/AUS/MAP/MAPVERSION.bin" ] ||
    fail "space-pressure prepare lost AUS payload"
ok "space pruning is limited to inactive regional directories"

# Explicit activation changes only the pointer, then rollback restores exact bytes.
ROOT8=$(new_root "$TMPROOT/root-activate")
STATE8="$ROOT8/rw_data/tx"
prepare "$ROOT8" "$STATE8" >/dev/null
pointer8=$(sha "$ROOT8/update/activeNaviPath")
inode8=$(stat -f '%i' "$ROOT8/update/activeNaviPath" 2>/dev/null || \
    stat -c '%i' "$ROOT8/update/activeNaviPath")
navi8=$(tree_manifest "$ROOT8/navi")
active8=$(tree_manifest "$ROOT8/navi2")
tx "$ROOT8" "$STATE8" activate >"$TMPROOT/activate.out"
[ "$(cat "$ROOT8/update/activeNaviPath")" = /navi/Bin/AppNavi ] ||
    fail "activation did not change pointer"
[ "$(mode_of "$ROOT8/update/activeNaviPath")" = 640 ] ||
    fail "activation did not preserve pointer metadata"
[ "$(stat -f '%i' "$ROOT8/update/activeNaviPath" 2>/dev/null || stat -c '%i' "$ROOT8/update/activeNaviPath")" = "$inode8" ] ||
    fail "activation replaced the pointer inode"
[ "$pointer8" != "$(sha "$ROOT8/update/activeNaviPath")" ] ||
    fail "activation pointer hash did not change"
[ "$navi8" = "$(tree_manifest "$ROOT8/navi")" ] || fail "activation changed payload"
[ "$active8" = "$(tree_manifest "$ROOT8/navi2")" ] || fail "activation changed stock slot"
tx "$ROOT8" "$STATE8" rollback >"$TMPROOT/rollback.out"
[ "$pointer8" = "$(sha "$ROOT8/update/activeNaviPath")" ] ||
    fail "rollback did not restore exact pointer preimage"
[ "$(mode_of "$ROOT8/update/activeNaviPath")" = 640 ] ||
    fail "rollback did not restore pointer metadata"
[ "$(stat -f '%i' "$ROOT8/update/activeNaviPath" 2>/dev/null || stat -c '%i' "$ROOT8/update/activeNaviPath")" = "$inode8" ] ||
    fail "rollback replaced the pointer inode"
[ "$navi8" = "$(tree_manifest "$ROOT8/navi")" ] || fail "rollback changed payload"
[ "$active8" = "$(tree_manifest "$ROOT8/navi2")" ] || fail "rollback changed stock slot"
ok "activation and rollback are pointer-only, byte-exact operations"

# Recovery reclone is separately explicit and restores stock from navi2.
ROOT9=$(new_root "$TMPROOT/root-reclone")
STATE9="$ROOT9/rw_data/tx"
active9=$(tree_manifest "$ROOT9/navi2")
prepare "$ROOT9" "$STATE9" >/dev/null
if tx "$ROOT9" "$STATE9" recover-reclone >"$TMPROOT/reclone-no-confirm.out" 2>"$TMPROOT/reclone-no-confirm.err"; then
    fail "reclone was accepted without --confirm"
fi
tx "$ROOT9" "$STATE9" recover-reclone --confirm >"$TMPROOT/reclone.out"
[ "$(sha "$ROOT9/navi/Bin/AppNavi")" = "$(sha "$ROOT9/navi2/Bin/AppNavi")" ] ||
    fail "reclone did not restore stock AppNavi"
[ "$(cat "$ROOT9/update/activeNaviPath")" = /navi2/Bin/AppNavi ] ||
    fail "reclone changed pointer"
[ "$active9" = "$(tree_manifest "$ROOT9/navi2")" ] ||
    fail "reclone changed active stock slot"
[ "$(sed -n '1p' "$STATE9/status")" = recloned ] ||
    fail "reclone did not record its phase"
ok "confirmed recovery reclone restores inactive stock"

printf 'ALL TESTS PASSED (%s)\n' "$PASS"
