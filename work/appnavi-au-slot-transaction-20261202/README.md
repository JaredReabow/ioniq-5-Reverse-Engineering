# Gen5W AU AppNavi slot transaction

Version 1.2.0. Activation updates the existing pointer inode in place so
its stock `App::upgrade` SMACK label is retained. Every invocation prints the
version before doing anything else.

This tool prepares the inactive Australian navigation payload in `/navi`, then
offers a separately named, atomic pointer transition to that slot. It is built
for the exact Gen5W layout:

| Item | Value |
| --- | --- |
| Pointer | `/update/activeNaviPath` |
| Stock pointer value | `/navi2/Bin/AppNavi` |
| Active stock slot | `/navi2` (mmcblk0p15) |
| Inactive slot | `/navi` (mmcblk0p14) |
| Stock AppNavi SHA256 | `62d6e0b3119b99b3fe322ec3bbe03366e9f71ed40dc18b0323d2a9da0e7fa1a3` |
| AU AppNavi SHA256 | `c3f604730b398f6b338684094d88e9842dda11d66662b253d00fe4fe046ff3c4` |
| AU map ZIP SHA256 | `f5414e71d4e81a4b6cd85d1d41eda5edcc0833e0743e7b1a29178bc93d576c1c` |

The normalized inventories in `inventory/` came from the confirmed AU files in
`ioniq research/work/AU-preparation-20261114/`. They contain metadata only. No
vendor or map bytes are stored here.

## Commands

Run as root on the unit. `/rw_data` is known to be full, so choose an external
writable state location with enough room for manifests and pointer copies:

```sh
STATE=/path/on/writable-usb/au-slot-state
./bin/au-slot-tx.sh --state "$STATE" prepare \
  --map-zip /path/to/au-map.zip \
  --appnavi-tar /path/to/decrypted-appnavi.tar

./bin/au-slot-tx.sh --state "$STATE" verify
./bin/au-slot-tx.sh --state "$STATE" activate
./bin/au-slot-tx.sh --state "$STATE" rollback
./bin/au-slot-tx.sh --state "$STATE" recover-reclone --confirm
```

No command restarts AppNavi, reboots the unit, or controls the vehicle.

## Live Australian country handover

After AU pointer activation, `bin/au-appnavi-live-handover.sh` performs one
bounded live relaunch through the stock AppLauncher. It pins the current boot,
all three executable hashes, the active AU pointer, read-only navigation mounts,
the launcher-owned country-5 process, the AppLauncher executable mapping and
the exact five-byte runtime preimage. It restores those bytes immediately after
the launch request and requires country 12, stable D-Bus ownership and an open
Australian data path before reporting `LIVE_OK`.

The helper does not reboot, flash or operate vehicle controls. A failed launch
restores the runtime bytes and requests one unpatched AU country-5 relaunch.
The physical 2026-12-03 receipt is retained on the Radxa at
`/var/lib/ioniq-au-slot/REDACTED-PRIVATE-LIVE-RECEIPT`.

## Radxa controller

`bin/au-slot-ctl.sh` is the Radxa-side activation gate. Its default action is a
dry-run. It sends every target boot, hash, mount, verify, activate and rollback
operation through one caller-supplied authenticated wrapper:

```sh
STATE=/path/on/writable-usb/au-slot-state
TX=/target/path/to/au-slot-tx.sh
TARGET_RUN=/usr/local/bin/au-slot-target-run-ssh.sh
BOOT_ID='<verified target boot ID>'

export AU_TARGET_KNOWN_HOSTS=/etc/ioniq-au/known_hosts
export AU_TARGET_IDENTITY=/etc/ioniq-au/id_ed25519

./bin/au-slot-ctl.sh \
  --state "$STATE" \
  --tx "$TX" \
  --target-run "$TARGET_RUN" \
  --expect-boot-id "$BOOT_ID" \
  --expect-tx-sha 21e9b4b2d17a254e86282f437ec19a3753e3c2bb2817027c83ddf40bf3ec62ed \
  --stock-appnavi-sha 62d6e0b3119b99b3fe322ec3bbe03366e9f71ed40dc18b0323d2a9da0e7fa1a3 \
  --au-appnavi-sha c3f604730b398f6b338684094d88e9842dda11d66662b253d00fe4fe046ff3c4
```

Add `--apply` only for the one explicit activation attempt. Add `--rollback`
only for an explicit recovery attempt:

```sh
./bin/au-slot-ctl.sh ... --apply
./bin/au-slot-ctl.sh ... --rollback
```

`bin/au-slot-target-run-ssh.sh` is the supplied wrapper. It accepts exactly one
POSIX shell snippet argument, sends that snippet on stdin, and runs
`/bin/sh -s` as the fixed target `root@10.42.0.1`. It passes remote stdout,
stderr and exit status back unchanged. The Radxa-local `/proc` namespace is
never used for target boot or mount checks.

The wrapper requires two caller-supplied paths:

- `AU_TARGET_KNOWN_HOSTS`: a dedicated nonempty known_hosts file for
  `10.42.0.1`. It must be a regular readable file, not a symlink, and must not
  be group- or world-writable.
- `AU_TARGET_IDENTITY`: a dedicated nonempty private key, a regular readable
  file rather than a symlink, with mode `0400` or `0600`.

Both files must stay outside Git. The wrapper uses `BatchMode=yes`,
`IdentitiesOnly=yes`, strict host-key checking against only the supplied
known_hosts file, public-key authentication only, no TTY, one connection
attempt, a 10-second connect timeout, and bounded server-alive checks. It
disables agent, control-socket, proxy and DNS host-key paths. There is no
password, local-shell, or alternate-host fallback.

The controller pins the target boot ID, transaction SHA, prepared transaction
metadata, AppNavi hashes, pointer preimage, read-only navigation mounts and the
captured `/update` mode. It accepts exactly prepared transaction version
`1.0.6` for the existing live state or `1.1.3` for a fresh bundle. Superseded
`1.1.2` and every arbitrary version are refused before verify or activation.

`bin/au-slot-stage-dryrun-radxa.sh` is the bounded reconnect helper. It waits
for the exact boot, admits only the historical or final transaction hash,
preserves the historical script before atomic staging, and runs controller
dry-run. It contains no activation or rollback mode.
The exact transaction SHA gate remains mandatory. A dry-run also runs the
existing read-only verifier.
The verifier refreshes `expected.paths` and `installed.paths` in the state
directory, but does not change a slot or the pointer.

An `--apply` invocation makes one activation attempt. It performs no second
activation. If activation or the postcheck fails and the pointer is observed
on `/navi`, the controller makes one rollback attempt using the exact captured
preimage. If the pointer remains stock, no rollback is run. If recovery is
unsafe or fails, the receipt records `RECOVERY_REQUIRED` and prints:

```sh
TX --state STATE rollback
```

Receipts are written atomically under `/var/lib/ioniq-au-slot/runs` by default,
with mode `0700`. Each completed receipt directory contains the target command
stdout, stderr, rc, the pinned inputs, pre/post pointer and AppNavi hashes,
mount modes, and the final result. Set `--runs` to another durable directory
outside Git if required.

Controller exit status:

- `0`: dry-run, activation, or explicit rollback passed.
- `2`: preflight or dry-run verifier refused; no activation was run.
- `3`: activation failed with the pointer still stock.
- `4`: activation failed and the AU pointer was rolled back.
- `5`: recovery was unsafe or failed and requires operator action.

The transaction consumes ordinary archive paths; it does not define their
transport. The existing Radxa `ioniq-update-media.service` is a validated USB
block-image replayer rather than a general file share and cannot present these
two archives directly. Keep OEM archives out of Git and do not expose plaintext
through an account-less tunnel. The qualified preparation shape is encrypted,
individually hash-pinned chunks, with the content key wrapped to a private key
that remains on the Radxa. Reassemble or stream-decrypt only after every chunk
and the complete ciphertext match their pinned hashes, then require the fixed
source hashes above before `prepare`.

`prepare` verifies the stock pointer, both stock AppNavi hashes and the
read-only mounts of both navigation slots before doing work. It verifies the
complete source archive lists and every AppNavi member hash, then takes a fresh
metadata snapshot of the inactive slot and records the exact pointer bytes.
There is no resume path; every prepare starts a new snapshot. Every snapshot
row write is checked, and a failed append is cleaned up before any remount. It
remounts only `/navi` read-write. If space is short, it may remove only
recognized three-letter regional directories other than AUS under
`DATA/NATION` and `Bin/Config/PRM6`; the shared `ISR` config is retained. It
reserves 64 MiB of free-space margin beyond calculated payload growth, then
installs each file through a hidden same-filesystem temporary file, applies
ownership, mode and available SMACK metadata from stock analogs, verifies the
full installed path set and hashes, and remounts `/navi` read-only. A failure
leaves `/update/activeNaviPath` unchanged and records `FAILED` in the state
directory.

`verify` is read-only. It checks the transaction manifest, the untouched navi2
stock hash, an allowed pointer value, and every installed path, size, hash and
recorded stock metadata value.

`activate` repeats the full verification, checks that the current pointer still
matches the exact captured preimage, and ensures `/update` is read-write before
writing a same-directory temporary pointer with the captured ownership, mode and
SMACK metadata, syncing, and renaming it over `activeNaviPath`. The stock captured
`/update` mount is already read-write and remains read-write. If a target variant
started read-only, the transaction remounts it only for the pointer operation and
restores it read-only. With no reboot, `/navi2/Bin/AppNavi` continues running until
the next restart; the pointer only selects the slot used after restart.

`rollback` restores the captured pointer file byte for byte. It is a pointer
operation, not a payload restore. Pruned regional data and overwritten inactive
files are not reconstructed by rollback.

`recover-reclone` is the explicit recovery path for an interrupted or damaged
inactive slot. It requires `--confirm`, requires the pointer to remain on stock,
verifies `/navi2/Bin/AppNavi` against the recorded untouched stock hash, clears
only `/navi`, and copies the stock tree from `/navi2`. It is not called by
prepare, activate or rollback.

## Requirements

The shell code is POSIX `/bin/sh` and avoids bash arrays, `[[`, GNU-only shell
syntax and `local`. Runtime utilities are BusyBox/standard commands plus:

- `sha256sum` (preferred) or `shasum -a 256`
- `tar` with `-tf` and `-xOf`
- `unzip` with `-l` and `-p`; Info-ZIP `-Z1` and `-t` are used when available,
  while stock BusyBox `-l` is parsed fail-closed and the fixed archive SHA plus
  exact member verification provide the integrity gate when `-t` is absent
- `df`, `du`, `stat`, `find`, `sort`, `awk`, `sed`
- `getfattr` and `setfattr` when the stock filesystem exposes SMACK labels

The controller also needs an executable `--target-run` wrapper. It must not
read target state from Radxa-local paths, and it must propagate target stdout,
stderr and rc.

When neither SMACK utility is present, the manifest records `-`; it does not
invent a label. When a stock label is available, installation skips `setfattr`
if the current label already matches exactly. A differing label must be set and
read back exactly, or prepare fails and the inactive slot returns read-only.

## Safety boundaries

- Default invocation prints help and is read-only.
- `prepare` never remounts, writes, removes or renames anything in `/navi2`.
- `prepare` never remounts or writes `/update`.
- Outside `--no-remount` tests, `prepare` requires both navigation slots to be
  mounted read-only before source verification, snapshotting or remount.
- Only `activate` and `rollback` touch the pointer.
- Pointer operations preserve the original `/update` read-write/read-only mode.
- Every pointer write uses a temporary file in `/update` and atomic rename.
- A foreign pointer, foreign active hash, foreign inactive hash at prepare time,
  stale transaction state or changed prepared pointer is refused.
- The state directory must be outside `/navi`, `/navi2` and `/update`.
- The source inventories must match exactly; an extra or missing archive member
  fails before slot changes.
- No command issues a restart or reboot.

The pointer preimage and inactive metadata snapshot are in the state directory.
The inactive snapshot records path, type, mode, owner, group, size, SHA256 and
available SMACK metadata. It is not a byte backup of the old inactive region.

## Local testing

```sh
./tests/run.sh
./tests/controller.sh
./tests/target-runner.sh
dash -n bin/au-slot-tx.sh
dash -n bin/au-slot-ctl.sh
dash -n bin/au-slot-target-run-ssh.sh
sh -n bin/au-slot-tx.sh
sh -n bin/au-slot-ctl.sh
sh -n bin/au-slot-target-run-ssh.sh
```

The harness creates small throwaway archives under the system temporary
directory. It does not use the vendor map ZIP, decrypted AppNavi tar or vehicle.
