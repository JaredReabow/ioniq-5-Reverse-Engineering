# Converting the Gen5W unit to the Australian region

This page explains, in full, how the owned EU Gen5W bench unit was moved onto
Australian navigation content, why the Australian map now appears on the
display, and what is still unproven. It is written against the installed state
on boot `REDACTED-LIVE-BOOT`.

The short version: the unit keeps its EU `260128` firmware, but it now boots an
AU-configured `AppSetup`, reads the official AU map and AppNavi payload from
the previously inactive `/navi` slot, and starts `AppNavi` with country 12 so
it opens `DATA/NATION/AUS` instead of the European nation tree. The operator
subsequently saw Australian map content render and respond on the live unit.

Three things were deliberately left alone: the MICOM, the modem/APN and the
BlueLink telematics configuration. Those are separate region dimensions and do
not follow from the map change. See "What this does not change" below.

## The four region dimensions

Gen5W "region" is not one setting. Four independent state machines each carry
their own country value, and moving one does not move the others:

| Dimension | Where it lives | What it controls | Changed here |
| --- | --- | --- | --- |
| Application presentation region | `AppSetup` startup `-cv:` argument and its region model field | Settings/Home language resources, unit of measure, regional presentation | Yes, AU candidate installed as a read-only bind |
| Navigation content region | `AppNavi` `-cv:` argument and its MICOM-derived fallback | Which `DATA/NATION/<tree>` map, search and skin assets are opened | Yes, AU binary in `/navi` plus a country-12 launch argument |
| Telematics region | MOF/BlueLink country state from `/sys/module/micom/parameters/country` | Backend hostnames, `mofgen2` config tree, APN selection | No |
| MICOM / regulatory state | MICOM shared boot data and module parameters | Boot-time country, regulatory domain, CAN-facing identity | No |

The evidence that separated these is recorded in
[the AU live checkpoint](au-region-live-20261202.md) and in
[the AppNavi country-12 package](../work/appnavi-au-country12-20261202/README.md).
The practical consequence: a working AU map is not evidence of AU telematics,
and the missing AU APN was never allowed to block the navigation work.

## Where country 12 comes from

The stock `esinit` country table maps `5` to EU and `12` to AU. That mapping is
the anchor for every application-level change below. Confirmed consumers:

- EU `260128` `AppSetup` (SHA-256 `5221ed11…00b3`) parses `-cv` at file offset
  `0x2d6e76` and stores the startup region at `0x2d6f01`. It has a separate
  `NotifyRegionChanged(int)` handler, so the startup argument is the entry
  point rather than the whole story.
- EU `260128` `AppNavi` (SHA-256 `62d6e0b3…fa1a3`) parses `-cv:` and also
  independently reads MICOM shared boot data. On a stock EU unit both paths
  agree on 5.
- The retained MOF country-to-configuration mapping resolves logical country
  `12` to the `/AUS` configuration path, which is why country 12 is the right
  navigation-side value and not just a cosmetic label.

Because `AppNavi` has a second, MICOM-derived region input, passing `-cv:12`
to `AppNavi` does not by itself persist across a boot where MICOM still says
5. The live handover was built as a bounded per-launch action for exactly that
reason; boot-time persistence is an open item.

## The source material: official AU 260319 assets

Nothing in this conversion was fabricated. The map and navigation payload come
from the retained official AU package for the 2021–22 IONIQ 5,
`NE_E.AUS.S5W_L.001.001.260319`, model code `1227`, map
`AUS.19.41.47.011.611.0`.

The manifest header is
`+|22389|NE_E.AUS.S5W_L.001.001.260319|HM|2021_22_IONIQ_5_AU|1227|1`; all 35
payloads (9,514,828,145 bytes) matched their declared size and signed CRC-32.
Manifest SHA-256 is `a961b564…3e3f99`. Acquisition provenance, the full
inventory and the "CRC is integrity, not entitlement" caveat are recorded in
[the AU navigation preparation evidence](../evidence/au-navigation-preparation.md).

Two payloads matter here:

| Artifact | Bytes | SHA-256 |
| --- | ---: | --- |
| AU map ZIP | 2,176,363,209 | `f5414e71d4e81a4b6cd85d1d41eda5edcc0833e0743e7b1a29178bc93d576c1c` |
| Decrypted AU AppNavi tar | — | produces the binary pinned below |

The vendor and map bytes never enter Git. The repository stores only the
normalized inventories in
[`work/appnavi-au-slot-transaction-20261202/inventory`](../work/appnavi-au-slot-transaction-20261202/inventory/SOURCE.md).

### Rebuild the omitted assets from stock firmware

The repository deliberately omits unmodified Hyundai archives and extracted
vendor files. They are reproducible from the official packages with the tools
already in this repository. Keep generated files outside the Git checkout: the
AU AppNavi and map inputs require about 2.7 GB before extraction and more than
4 GB when materialized for the navigation slot.

The commands below assume the repository root is the current directory and the
official AU package is in the default Navigation Updater download location:

```sh
REPO=$PWD
PKG="$HOME/Downloads/NaU/2021_22_IONIQ_5_AU"
OUT="${TMPDIR:-/tmp}/gen5w-au-260319"
mkdir -p "$OUT"

sha256_file() {
  python3 -c 'import hashlib,sys; f=open(sys.argv[1], "rb"); h=hashlib.sha256(); [h.update(b) for b in iter(lambda: f.read(1048576), b"")]; print(h.hexdigest())' "$1"
}

test -f "$PKG/2021_22_IONIQ_5_AU.ver"
test -f "$PKG/HU/images/navi_au/S5W_MAP_ALL_AUS_19_41_47_011_611_0.zip"
test -f "$PKG/HU/images/navi_au/appnavi.tar"
test -f "$PKG/HU/images/mango-rootfs.tar.gz"
test -f "$PKG/HU/images/mango-rwdata.tar.gz"
```

First verify every file against the signed-CRC and size records in the package
manifest. This is read-only; `--all` includes the large map archive:

```sh
python3 "$REPO/tools/uk_fw/ver_manifest.py" verify \
  "$PKG/2021_22_IONIQ_5_AU.ver" \
  --root "$PKG" --all --json "$OUT/au-package-verification.json"
```

The manifest must report all 35 payloads verified. Its SHA-256 is
`a961b564ed4074c6a9bb4624f59c4aa48c73d4986ac20300d9b3a7163b3e3f99`.
The two navigation inputs must then match:

| Stock package input | Bytes | SHA-256 |
| --- | ---: | --- |
| `HU/images/navi_au/S5W_MAP_ALL_AUS_19_41_47_011_611_0.zip` | 2,176,363,209 | `f5414e71d4e81a4b6cd85d1d41eda5edcc0833e0743e7b1a29178bc93d576c1c` |
| `HU/images/navi_au/appnavi.tar` (encrypted TE2 envelope) | 513,398,820 | `440f32546cc991bb767bb2b5ef6e01ea010eebfdf41af39b22b264889cc68e69` |

`gen5w_decrypt.py` contains the validated native TE2 envelope parser and AES
key. It does not need `DecryptToPIPE`, a unit-derived key file or a head unit.
Inspect the envelope, decrypt it and record a machine-readable receipt:

```sh
ENC_APPNAVI="$PKG/HU/images/navi_au/appnavi.tar"
DEC_APPNAVI="$OUT/decrypted-appnavi.tar"

python3 "$REPO/tools/uk_fw/gen5w_decrypt.py" inspect \
  "$ENC_APPNAVI" --json "$OUT/appnavi-inspect.json"
python3 "$REPO/tools/uk_fw/gen5w_decrypt.py" decrypt \
  "$ENC_APPNAVI" "$DEC_APPNAVI" --json "$OUT/appnavi-decrypt.json"

test "$(wc -c < "$DEC_APPNAVI" | tr -d ' ')" = 513382400
ACTUAL=$(sha256_file "$DEC_APPNAVI")
test "$ACTUAL" = 86ecf09dca5f2367c3bfed66b0d0ac756f215ed91ca6e584c890ce0f95ce96b7

tar -tf "$DEC_APPNAVI" > "$OUT/appnavi-members.txt"
tar -xOf "$DEC_APPNAVI" Bin/AppNavi > "$OUT/AppNavi"
ACTUAL=$(sha256_file "$OUT/AppNavi")
test "$ACTUAL" = c3f604730b398f6b338684094d88e9842dda11d66662b253d00fe4fe046ff3c4
```

`gen5w_decrypt.py verify` is the compatibility check for a *directory* of
outputs produced by the historical external decryptor. It is not the
single-envelope integrity check. For native TE2 extraction, the `inspect`
metadata-integrity result, exact output size and SHA-256 checks above are the
authoritative checks.

The map ZIP is already plaintext. Validate its CRCs and inventory it before
use. The slot transaction consumes the ZIP directly, so full extraction on the
Mac is optional:

```sh
MAP="$PKG/HU/images/navi_au/S5W_MAP_ALL_AUS_19_41_47_011_611_0.zip"
unzip -t "$MAP"
unzip -Z1 "$MAP" > "$OUT/map-members.txt"

# Optional: materialize the stock map tree for inspection.
mkdir -p "$OUT/map"
unzip -q "$MAP" -d "$OUT/map"

# Optional: materialize the AppNavi tree for inspection.
mkdir -p "$OUT/appnavi"
tar -xf "$DEC_APPNAVI" -C "$OUT/appnavi"
```

Generate the repository's normalized inspection report without extracting the
archives into the checkout:

```sh
python3 "$REPO/tools/uk_fw/ioniq5_au_navigation.py" \
  --package "$PKG" --appnavi "$DEC_APPNAVI" \
  > "$OUT/au-navigation-inspection.json"
```

The encrypted `mango-rootfs.tar.gz` and `mango-rwdata.tar.gz` use the same TE2
format despite their filename suffixes. Decrypt them before using `tar`:

```sh
for NAME in mango-rootfs.tar.gz mango-rwdata.tar.gz; do
  python3 "$REPO/tools/uk_fw/gen5w_decrypt.py" inspect \
    "$PKG/HU/images/$NAME" --json "$OUT/$NAME.inspect.json"
  python3 "$REPO/tools/uk_fw/gen5w_decrypt.py" decrypt \
    "$PKG/HU/images/$NAME" "$OUT/decrypted-$NAME" \
    --json "$OUT/$NAME.decrypt.json"
  tar -tzf "$OUT/decrypted-$NAME" > "$OUT/$NAME.members.txt"
done
```

Known decrypted identities are:

| Generated output | Bytes | SHA-256 |
| --- | ---: | --- |
| `decrypted-mango-rootfs.tar.gz` | 879,064,679 | `18cdb5635dbefeb258f84b110cf100cc3bc828754b3f81620d090b0995fa7d10` |
| `decrypted-mango-rwdata.tar.gz` | 16,597,296 | `141665af4a410420c6f951963d53b58f719ccd59e7c6ea02f0b4c9562c7e95a8` |

The installed AppSetup candidate is rebuilt from the pinned **EU 260128 stock
AppSetup**, not from the AU rootfs AppSetup. Extract `/app/bin/AppSetup` from a
decrypted matching EU rootfs (or from the preserved stock image), verify the
input, and then run the bounded candidate builder:

```sh
EU_ROOTFS=/path/to/decrypted-eu-260128-mango-rootfs.tar.gz
mkdir -p "$OUT/eu-stock"
tar -xOzf "$EU_ROOTFS" ./app/bin/AppSetup > "$OUT/eu-stock/AppSetup"

ACTUAL=$(sha256_file "$OUT/eu-stock/AppSetup")
test "$ACTUAL" = 5221ed11a7945eee448c39f8c0a6b52ee2e3130ff8df5fb8b0a9d1c2343200b3

python3 "$REPO/tools/uk_fw/owner_region/appsetup_candidate.py" \
  "$OUT/eu-stock/AppSetup" "$OUT/AppSetup-AU-country12"

ACTUAL=$(sha256_file "$OUT/AppSetup-AU-country12")
test "$ACTUAL" = e54af1104d34b9d530567e730525494cc5b021147e8ab5949a4a09c6e9bc646e
```

For installation, pass the verified stock archives directly to the slot
transaction; it performs exact-member and per-file checks while materializing
the inactive slot:

```sh
STATE=/path/on/writable-recovery-media/au-slot-state
sudo work/appnavi-au-slot-transaction-20261202/bin/au-slot-tx.sh \
  --state "$STATE" prepare --map-zip "$MAP" --appnavi-tar "$DEC_APPNAVI"
sudo work/appnavi-au-slot-transaction-20261202/bin/au-slot-tx.sh \
  --state "$STATE" verify
```

Those last commands are intended for an already rooted, wired-recoverable
Gen5W unit. They are not part of merely extracting the stock package, and they
do not activate the AU slot.

### The two AppNavi revisions, reconciled

Two different AppNavi artifacts appear in this project's history and they must
not be confused:

- `504e7bdd20a6f7c89d3821f089762bf3f2e10e98c80611d646cb8bf522fa90cf` is the
  **EU stock binary with a patched country getter**. It rewrites the six-byte
  entry of `CAppManagerComm::getCountryVariant(int,char**)` at file offset
  `0x2beb570` to `mov eax,12; ret`. It was implemented and locally tested, and
  it was never installed, labelled, launched or paired with AU maps.
- `c3f604730b398f6b338684094d88e9842dda11d66662b253d00fe4fe046ff3c4` is the
  **official AU AppNavi binary** decrypted from the AU 260319 package. This is
  the one installed in `/navi` and the one running live.

The live route uses the official binary and passes it country 12 at launch.
That keeps the vendor code path intact and moves the region decision into the
argument the binary already parses, instead of altering an internal getter.

## Step 1: the AU AppSetup presentation bind

The presentation-region change is a single-file substitution performed by a
read-only bind mount, not by editing `/app`.

`/app/bin/AppSetup` is bind-mounted over from a hash-pinned AU candidate, and
the bind is remounted read-only. The vendor inode under `/app` is untouched,
so the underlying firmware remains stock and the binding can be dropped at any
time.

| Item | SHA-256 |
| --- | --- |
| Stock EU AppSetup | `5221ed11a7945eee448c39f8c0a6b52ee2e3130ff8df5fb8b0a9d1c2343200b3` |
| AU startup-region candidate | `e54af1104d34b9d530567e730525494cc5b021147e8ab5949a4a09c6e9bc646e` |
| Critical-argument hash at install | `2c1bf833a5132ac23f96dcc5443a5dedff997b8dce7d3a4fed93a11c5af52f90` |

Live state on boot `REDACTED-LIVE-BOOT`: AppSetup PID 5776 runs the AU candidate
through exactly one read-only bind, and maps 16 `en_AU`/`en-au` translation
resources. `/dev/root` remains read-only.

One subtlety that has misled verification before: the bind exists in **PID 1's
mount namespace**. An ordinary SSH session has a private namespace and still
sees the stock file. Inspect the live binding with
`nsenter -t 1 -m -- cat /proc/1/root/app/bin/AppSetup`, never with a plain
`sha256sum /app/bin/AppSetup` from SSH.

The AppSetup deployment bundle, its exact-pins table and the per-boot
persistence transaction are documented in
[the AU presentation-region bundle](../work/owner-region-au-live-20261202/README.md).

## Step 2: the AU navigation payload in the inactive slot

Gen5W has two navigation slots:

| Slot | Partition | Role |
| --- | --- | --- |
| `/navi` | `mmcblk0p14` | Inactive; receives the AU payload |
| `/navi2` | `mmcblk0p15` | Active stock EU slot; always preserved |

`prepare` never touches `/navi2`. It mounts only `/navi` read-write, snapshots
the entire inactive slot first, then installs the pinned AU map and AppNavi
inventory.

The physical preparation on the earlier boot `REDACTED-PREPARATION-BOOT` recorded
181,179 inactive-slot paths before mutation, admitted 4,271,680,096 bytes of
required payload against 4,343,230,464 available bytes, and needed no stock
file pruning. Both slots returned to read-only.

Every installed file is written through a hidden same-filesystem temporary
file, given the ownership, mode and SMACK metadata of its stock analog, and
then verified by path, size and hash. Where the target already carries the
exact stock label, the label write is skipped: BusyBox `setfattr` can return
`EPERM` on a no-op write (transaction 1.0.6).

Verification evidence:

| Item | SHA-256 |
| --- | --- |
| Installed inventory | `1aa27432b5b426f6ad20e289dd4f4fd0041c4e7d48876d79b148d9d0a2ea6a23` |
| Inactive preimage manifest | `9c6843d83319208221d6111e67c916dcc59c7c32e7889d7b81367bc6230894e4` |
| Pointer preimage | `aaa07e84486666083939c04554cab49dc672df6a1d5c4d10a0d29ecbd407201b` |
| Installed AU AppNavi | `c3f604730b398f6b338684094d88e9842dda11d66662b253d00fe4fe046ff3c4` |
| Untouched stock `/navi2` AppNavi | `62d6e0b3119b99b3fe322ec3bbe03366e9f71ed40dc18b0323d2a9da0e7fa1a3` |

The independent read-only verifier returned `VERIFIED: full payload inventory
and hashes match`. No activation happened in that step; `/navi2` kept running.

## Step 3: the pointer transaction

Slot selection is one file: `/update/activeNaviPath`.

- Stock value: `/navi2/Bin/AppNavi` (18 bytes, no trailing newline)
- AU value: `/navi/Bin/AppNavi` (17 bytes)
- Stock metadata: inode 12, mode `0644`, uid/gid `0/0`, `security.SMACK64=App::upgrade`

The first activation attempt failed before changing the pointer because a
newly created temporary inode could not receive the stock `App::upgrade`
label. The fix was to keep the **existing labelled inode** and overwrite its
contents in place. That preserves the SMACK label, ownership and mode without a
relabel, and it was verified stable before and after the write.

Activation therefore:

1. repeats the full verification, including the untouched `/navi2` hash;
2. checks the pointer still matches the exact captured preimage;
3. writes the 17-byte AU value in place, syncing;
4. re-reads the inode, metadata and bytes;
5. restores the exact 18-byte stock preimage if any step fails.

After activation, without a reboot, `/navi2/Bin/AppNavi` continues running:
the pointer only selects the slot used at the next restart.

## Step 4: the live country-12 handover

The AU map is on the slot, but the AU AppNavi still needs country 12 before it
reads `DATA/NATION/AUS`. Its own `-cv:` parser supplies that, and the string is
constructed by `AppLauncher`.

`AppLauncher` builds `-cv:%1` from a country byte at file offset `0x34567`:

```text
41 0f b6 5d 42    movzbl 0x42(%r13),%ebx     ; stock: country 5
bb 0c 00 00 00    movl   $12,%ebx            ; handover: country 12
```

Replacing that five-byte sequence feeds 12 into the existing `-cv:%1` format
call without disturbing flags or neighbouring instructions. The helper applies
that patch **in the mapped image of the running AppLauncher only**:

1. verifies boot ID, `/update/activeNaviPath`, all three hashes (AU AppNavi,
   stock AppNavi, AppLauncher), read-only mounts of `/navi` and `/navi2`, one
   launcher-owned country-5 process, and the exact five-byte runtime preimage
   `410fb65d42`;
2. stops the launcher, checks the preimage again, writes `bb0c000000`, reads it
   back, and continues the launcher;
3. sends exactly one AppNavi launch request through the stock AppLauncher
   D-Bus interface (`com.lge.avn.applauncher`, request id 30) pointing at
   `/navi/Bin/AppNavi`;
4. restores `410fb65d42` immediately after the request, so the on-disk
   AppLauncher is never modified and the runtime patch never outlives the
   handover;
5. requires the new process to be a launcher child, to carry exactly one
   `-cv:12` and no `-cv:5`, to hold `/navi/DATA/NATION/AUS/...` open, and to
   expose a stable AppNavi D-Bus owner across three consecutive probes.

Live result on boot `REDACTED-LIVE-BOOT`:

- AppNavi PID 13522, executable `/navi/Bin/AppNavi`, exactly one `-cv:12`;
- Australian map, search and skin files held open under `/navi/DATA/NATION/AUS/`;
- runtime bytes back to `410fb65d42`;
- AU, stock and AppLauncher hashes unchanged;
- receipt `REDACTED-PRIVATE-LIVE-RECEIPT` exited 0 with `LIVE_OK`.

The first attempt is part of the record too. It launched the process but its
D-Bus endpoint was not yet available, so it was rejected and the recovery path
relaunched the same AU binary unpatched on country 5. Before retrying, the
coordinator verified one healthy country-5 process, five healthy bus probes and
the exact original launcher bytes. Version 1.1.2 added bounded tolerance for a
transient registration delay while still requiring three consecutive successes.

## What you see on screen, and why

With the AU AppNavi running at country 12, the application opens the `AUS`
nation tree, which is where the 260319 map pack installed its map, search index
and skin data. That is the direct cause of the Australian map rendering. The
AU AppSetup bind supplies the matching `en_AU` presentation resources.

Location reporting was set separately: the recorded `LocationManager` state is
Sydney `151.200658,-33.883484`. Treat that as a configured position report, not
a proven GNSS fix or map-matched route. Whether a real fix, speed-sign
conversion and route guidance behave correctly in Australia is a separate
qualification described below.

## Evidence levels

Keep these distinct when reading this page or the history:

| Level | What it covers |
| --- | --- |
| Implemented and locally tested | Slot transaction, controller, SSH wrapper, reconnect helper and live handover pass their focused harnesses (27/27 transaction, 17/17 controller, 4/4 wrapper, 7/7 reconnect, live-handover success/refusal/recovery cases) |
| Installed | AU map and AppNavi in `/navi`; AU AppSetup bind; 0.7.3 persistence unit; pointer on `/navi/Bin/AppNavi`; handover helper 1.1.2 |
| Live verified (process and filesystem) | PID 13522 running one `-cv:12`, AUS assets open, hashes and pointers stable, root and both slots read-only, wired recovery active |
| Operator observed | Australian map content displayed and usable on the unit after the handover |
| Not yet qualified | Cold-boot reproduction of the country-12 handover, route calculation, long-session stability, telematics |

## Recovery and rollback

Every step is reversible without a reflash:

- **Pointer rollback** restores the exact 18-byte stock preimage of
  `/update/activeNaviPath`, returning the unit to `/navi2` at the next restart.
  It is a pointer operation, not a payload restore.
- **`/navi2` is never modified.** It remains the stock bootable fallback and is
  hash-checked before every prepare, verify and activate.
- **`recover-reclone --confirm`** rebuilds a damaged `/navi` from `/navi2`, but
  only while the pointer is still stock.
- **The AppSetup bind can be dropped** and the stock `/app/bin/AppSetup` inode is
  immediately visible again.
- **Wired UID-0 recovery is the outer net.** `ioniq-owner-ethernet`,
  `ioniq-owner-auth` and `ioniq-owner-web` stay active, and the 0.7.3 readiness
  helper refuses to apply the AU bind until all three are up and
  `10.42.0.1:22` is actually listening (60-second bound, fail closed).

The Radxa controller enforces the same shape from outside the unit: dry-run by
default, one explicit activation, at most one rollback attempt, every command
through a pinned-key, strict-known-hosts SSH wrapper, and atomic mode-0700
receipts outside Git. Exit codes are `0` pass, `2` preflight refusal, `3`
activation failed with the pointer stock, `4` activation failed and rolled
back, `5` `RECOVERY_REQUIRED`.

## Reproducing the check without changing anything

These are read-only. Run them as UID 0 on the unit.

```sh
# Slot selection and payload presence
cat /update/activeNaviPath; echo
sha256sum /navi/Bin/AppNavi /navi2/Bin/AppNavi
grep -E ' (/|/navi|/navi2|/update) ' /proc/mounts

# The running navigation process and its country argument
pidof AppNavi | tr ' ' '\n' | while read -r p; do
  readlink "/proc/$p/exe"
  tr '\0' '\n' < "/proc/$p/cmdline" | grep -x -e '-cv:12'
  grep -F '/navi/DATA/NATION/AUS/' "/proc/$p/maps" >/dev/null && echo AUS-open
done

# AppSetup bind as PID 1 sees it
nsenter -t 1 -m -- sha256sum /app/bin/AppSetup

# Never a plain hash from SSH: it shows the stock file by namespace design.
```

Expected: pointer `/navi/Bin/AppNavi`; AU AppNavi
`c3f60473…ff3c4`; stock AppNavi `62d6e0b3…fa1a3`; `/navi`, `/navi2` and `/`
read-only; one `-cv:12`; `AUS-open`; AppSetup `e54af110…c646e`.

## What this does not change

- **MICOM, EEPROM and the boot country parameter** are untouched. `AppNavi`'s
  MICOM-derived fallback therefore still says 5 after a restart, which is why
  the country-12 handover is currently a per-launch action.
- **Modem, APN and eSIM provisioning** are untouched. No APC/APN value was
  guessed; the authentic AU APN and `AUS/mofgen2.conf` remain unresolved.
- **MOF and BlueLink** are untouched. AU backend hostname resolution and TCP
  443 reachability were observed separately, but no authenticated AU telematics
  path is claimed.
- **Firmware** remains EU `260128`. This is a content and presentation
  conversion on top of it, not a cross-flash to AU 260319 firmware.
- **Map licensing and entitlement** were not evaluated beyond using a locally
  retained official package for an owned bench unit.

## Remaining qualification

1. Reproduce the country-12 handover after a cold boot, or integrate it into a
   boot-time owner hook that preserves the 0.7.3 recovery ordering.
2. Confirm Settings/Home report Australia natively, not only that AppSetup maps
   `en_AU` resources.
3. Exercise route calculation, address search in Australia, GPS matching and a
   long session; the operator-observed map render is not yet a navigation
   qualification.
4. Keep telematics work separate: AU APN, `AUS/mofgen2.conf`, MOF country
   propagation and BlueLink authentication each need their own evidence.

## Source layout

| Path | Contents |
| --- | --- |
| [`work/appnavi-au-slot-transaction-20261202/README.md`](../work/appnavi-au-slot-transaction-20261202/README.md) | Slot transaction, controller, wrapper, reconnect helper, live handover |
| [`work/appnavi-au-slot-transaction-20261202/bin/au-slot-tx.sh`](../work/appnavi-au-slot-transaction-20261202/bin/au-slot-tx.sh) | `prepare`/`verify`/`activate`/`rollback`/`recover-reclone` |
| [`work/appnavi-au-slot-transaction-20261202/bin/au-appnavi-live-handover.sh`](../work/appnavi-au-slot-transaction-20261202/bin/au-appnavi-live-handover.sh) | Bounded country-12 launch with runtime-byte restore |
| [`work/appnavi-au-slot-transaction-20261202/inventory/`](../work/appnavi-au-slot-transaction-20261202/inventory/SOURCE.md) | Normalized AU map and AppNavi inventories, metadata only |
| [`work/owner-region-au-live-20261202/README.md`](../work/owner-region-au-live-20261202/README.md) | AppSetup AU bind, persistence unit, exact pins |
| [`work/appnavi-au-country12-20261202/README.md`](../work/appnavi-au-country12-20261202/README.md) | Country-12 findings, AppLauncher offset, the uninstalled EU-binary candidate |
| [`evidence/au-navigation-preparation.md`](../evidence/au-navigation-preparation.md) | Official AU 260319 package inventory and acquisition provenance |
| [`docs/au-region-live-20261202.md`](au-region-live-20261202.md) | Earlier AppSetup live checkpoint and modem/APN no-op |

Exact artifact digests:

| Artifact | SHA-256 |
| --- | --- |
| Slot transaction `au-slot-tx.sh` (1.2.0) | `21e9b4b2d17a254e86282f437ec19a3753e3c2bb2817027c83ddf40bf3ec62ed` |
| Radxa controller `au-slot-ctl.sh` | `da4dcda103bc40409cda50ea1d871e8e487cb21e81eb4c7e51d7f5173ec9fbee` |
| Reconnect helper `au-slot-stage-dryrun-radxa.sh` (1.1.4) | `ff855d2351eb5d1ff8caec3288f8448e6b886d5231dcd94b70cddb1fad1ab390` |
| Live handover helper (1.1.2) | `ccf21531f443aed820208ca58f7259a9d66c70b3c8ce14c709ea47654f6132b9` |
| AppLauncher stock | `d00efd1363dcaef2c3c5b3c5aefc01d0eea99dce84d60647ab036ce65113e2e0` |

## Attribution and excluded material

The AU map and AppNavi content originate from Hyundai's official AU
Navigation Updater package and remain the property of their owners; this page
documents a local bench conversion, not redistribution. Vendor binaries, map
archives, decrypted payloads, credentials, raw captures, VIN/device identities
and private receipts are intentionally absent from this repository and from
this document.
