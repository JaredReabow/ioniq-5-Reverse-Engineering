# Edge cases and live decisions

- The stock kernel forbids relabelling a new pointer inode to `App::upgrade`.
  Version 1.1.2 therefore never replaces that inode. If another actor replaces
  or relabels it before activation, metadata admission refuses the write.

## Live decisions still required

- Country 12 is currently a qualified live handover, not a boot-persistent
  policy. A head-unit reboot is expected to start the AU binary with the stock
  country-5 argument until a separately tested startup integration is added.

- The default state location is `/rw_data/appnavi-au-slot-transaction`, but live
  evidence says `/rw_data` is full. Select and confirm a writable external state
  path with room for hashes, snapshots and pointer copies before the first live
  prepare.
- Confirm that `unzip` supports `-l` and `-p`. Stock BusyBox 1.23.2 is accepted
  without `-t`; the fixed map ZIP SHA and exact member verification remain
  mandatory, and `unzip -p` is not treated as an integrity test.
- Confirm whether `/navi` and `/navi2` expose SMACK through `getfattr` and
  `setfattr`. If unavailable, SMACK is recorded as `-`; ownership and mode are
  still enforced.
- Confirm the physical unit uses the v1.0.6 same-label no-op path. Live
  qualification has not verified that a pre-labelled destination avoids the
  vendor EPERM behavior.
- Confirm the inactive stock regional directory names. Pruning is deliberately
  restricted to three-uppercase-letter directories other than AUS. An unusual
  stock name causes an insufficient-space failure; it is not deleted.
- Confirm free space after pruning and state placement on the physical unit.
  The local harness uses fake `df` values and tiny archives.

## Deliberate limits

- The controller's `--target-run` wrapper receives one POSIX shell snippet and
  must execute it as root on the head unit. Radxa-local `/proc` boot and mount
  data is never accepted as target evidence.
- The supplied SSH wrapper has no host override. Its private key must be a
  regular file with mode `0400` or `0600`, and its dedicated known_hosts file
  must be regular, nonempty and not group- or world-writable. Symlinks are
  rejected. Both files must remain outside Git.
- Controller `1.1.1` admits prepared transaction versions `1.0.6` and `1.1.1`
  only. Version `1.1.0` and arbitrary version strings are refused before the
  verifier or activation. The exact pinned transaction script SHA remains a
  separate mandatory gate.
- The SSH wrapper uses `-F /dev/null`, public-key-only authentication, strict
  host-key checking against only `AU_TARGET_KNOWN_HOSTS`, no agent or proxy,
  no TTY, one connection attempt, and bounded connect/server-alive values.
  Any SSH failure is propagated; there is no password or local-shell fallback.
- A controller dry-run runs the existing verifier to validate the complete
  installed inventory. That verifier refreshes `expected.paths` and
  `installed.paths` in the state directory; it does not modify a slot or the
  pointer.
- Controller receipts are atomically renamed from `.pending.$$` only after the
  command, rc and postchecks are complete. A hard-killed process may leave a
  pending directory rather than a completed receipt.
- The controller attempts exactly one activation. It attempts rollback only
  after observing the pointer on `/navi`; a foreign pointer requires manual
  recovery. No activation is retried automatically.
- Controller rollback uses the original pre-activation `/update` mode as the
  acceptance baseline. If `/update` remains changed after rollback, the pointer
  may be restored but the result remains a recovery failure.
- Snapshot cost on the stock unit is dominated by one `stat` and one
  `sha256sum` launch per regular file, plus `getfattr` where available. Paths
  are still processed one at a time so a failure or signal has an exact
  fail-fast point and cannot mix metadata between files.
- Every snapshot row append is checked. A write failure, including simulated
  ENOSPC, removes temporary snapshot files and stops before remount or manifest
  publication. There is no resume support; each prepare takes a fresh snapshot.
- Inactive `/navi` must be mounted read-only before source verification,
  snapshot creation, state creation or remount. `--no-remount` fake-root tests
  retain their fixture bypass.
- Batching `stat` or `sha256sum` across many `find` results was not adopted.
  It would depend on BusyBox `find -exec ... +` and target-specific multi-file
  output escaping, while a single child failure or interruption would make the
  completed prefix harder to recover. The exact current output format and
  fail-closed boundary were retained.
- BusyBox 1.23.2 synthetic runs exceeded 120 seconds for 500 paths and 210
  seconds for 5,000 paths under the local container. Those are timeout
  observations, not completed target timings; the container's process launch
  overhead is not a substitute for head-unit measurement.
- Rollback restores the pointer only. It does not rebuild removed regional data
  or restore overwritten inactive files.
- An interrupted prepare may leave some new inactive payload files behind after
  cleaning its hidden temp directory. The active slot and pointer remain
  unchanged. Use `recover-reclone --confirm` when inactive state is no longer
  stock.
- Activation does not restart or reboot. The running stock process on navi2
  continues until the unit restarts.
- The state snapshot is metadata and hashes, not a byte-for-byte inactive-slot
  backup.
- Inventory and snapshot lines are tab-separated. Paths containing tabs or
  newlines are rejected or unsupported; confirmed AU and stock paths use neither.
- Source verification reads the decrypted AppNavi tar once per inventory file
  before installation. This is intentional and can take time on the unit.
- The map inventory carries ZIP CRC fields, but installed activation checks use
  exact extracted sizes and SHA256 values recorded during prepare. The fixed map
  ZIP SHA establishes source integrity on stock BusyBox; Info-ZIP `unzip -t` is
  an additional preflight only when the implementation advertises it.
- No paid CI is configured or needed for this focused local harness.

## SMACK metadata application

- A desired label of `-` retains the prior behavior: no SMACK write and no
  label requirement.
- When `getfattr` is available and the current `security.SMACK64` exactly
  equals the desired stock label, installation performs no `setfattr` call. An
  EPERM from an unnecessary write is therefore avoided.
- A differing label requires `setfattr` to succeed and an exact `getfattr`
  readback to match. Failure removes transaction temporary state and restores
  the inactive slot read-only through the existing cleanup path.
- An unavailable `getfattr` while a non-`-` label is requested fails closed
  because the resulting exact label cannot be verified.
- Resume support is deliberately absent and not planned for v1.0.6. Prepare
  always takes a fresh snapshot.

## Payload transport

- `ioniq-update-media.service` presents a hash-bound read-only USB block image
  from a complete serve plan. It is not a general file share, so the AU map ZIP
  and decrypted AppNavi tar require a separate transfer path.
- Do not expose proprietary plaintext archives through an account-less public
  tunnel. If a temporary tunnel is unavoidable, serve ciphertext only and wrap
  its one-time content key to a private key retained on the Radxa.
- A single multi-gigabyte Quick Tunnel stream proved unreliable when the QUIC
  connection repeatedly lost activity. Retrying `curl -C - -o FILE` also
  reduced the partial file to zero when the resumed response was unsuitable.
  Use independently hash-pinned chunks so a reconnect loses at most one chunk.
- Verify every chunk, the concatenated ciphertext and the decrypted source
  hashes before the transaction sees either archive. Transport success is not
  source admission and does not authorize `prepare` or `activate`.
- A Quick Tunnel provisioning request can return HTTP 429. Do not hammer the
  endpoint; keep the source artifacts local and retry only after a cooldown or
  use an authenticated private route.
