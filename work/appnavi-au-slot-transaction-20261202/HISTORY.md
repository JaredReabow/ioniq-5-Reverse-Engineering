# History

This file is append-only.

## 2026-12-03 - 1.2.0 live Australian navigation handover

- Reconciled newer physical state before acting: controller 1.1.3 had already
  completed dry-run and same-inode AU pointer activation on boot
  `REDACTED-LIVE-BOOT`; the activation was not repeated.
- The first live country-12 attempt launched the new process but rejected its
  transiently unavailable D-Bus endpoint. Its recovery path restored country 5.
  The coordinator then verified one healthy country-5 process, five healthy bus
  probes and the exact original AppLauncher bytes before permitting a retry.
- Version 1.1.2 replaced only the post-launch liveness timing: up to 30 bounded
  probes must produce three consecutive successes. The focused harness added a
  transient-registration case and passed every success/refusal/recovery case.
- The second physical attempt exited zero. AppNavi PID 13522 ran exactly one
  `-cv:12` argument from the pinned AU binary, retained the AU pointer, exposed
  its D-Bus owner, and held open Australian map, search and skin files. The
  runtime patch was absent after launch (`410fb65d42`), and stock/AU/AppLauncher
  hashes remained unchanged. No reboot, flash or vehicle control was used.

## 2026-12-03 - 1.1.4

- Pre-live review found that the 1.1.3 reconnect helper passed a stale stock
  AppNavi digest to the controller even though the transaction and controller
  themselves carried the qualified live digest. The helper now uses the same
  exact pin, and its historical-staging test no longer depends on Git history.

## 2026-12-03 - 1.1.3

- Physical access disappeared before final staging. The reconnect path is now
  a tested script rather than an ad-hoc command: it waits boundedly, rejects a
  changed boot or foreign transaction, preserves the old script, stages the
  final hash, and runs dry-run only.

## 2026-12-03 - 1.1.2

- The first physical activation attempt failed before changing the pointer
  because a newly created temporary inode could not receive the stock
  `App::upgrade` label. The pointer remained stock and no rollback was needed.
- Version 1.1.2 keeps the already-labelled inode, writes the 17-byte AU pointer
  in place, verifies inode and metadata stability, and restores the exact
  18-byte stock preimage on any write or verification failure.

## 2026-12-03 - 1.1.1

- Added `au-slot-target-run-ssh.sh`, a fixed-target SSH wrapper for the Radxa
  controller. It accepts one POSIX snippet, passes it on stdin to
  `/bin/sh -s` at `root@10.42.0.1`, and preserves remote stdout, stderr and rc.
- Required a dedicated known_hosts file and private identity through
  `AU_TARGET_KNOWN_HOSTS` and `AU_TARGET_IDENTITY`; symlinks, non-regular or
  empty files, insecure identity modes and writable known_hosts files fail
  before SSH starts.
- Disabled password, interactive, agent, control-socket, proxy and DNS
  fallback paths; pinned one connection, bounded connect/server-alive values,
  strict host-key checking and public-key-only authentication.
- Added stub-only wrapper tests for exact argv, raw stdin, output/rc
  propagation and malformed configuration. No device or SSH connection was
  used.
- Bumped the controller to `1.1.1`. It now admits prepared transaction versions
  `1.0.6` and `1.1.1` only; `1.1.0` and arbitrary versions still fail before
  verify or activation, and the exact transaction SHA gate is unchanged.

## 2026-12-03 - 1.1.0

- Added the Radxa-side `au-slot-ctl.sh` activation gate. It is dry-run by
  default, permits one explicit activation, and records stdout, stderr and rc
  atomically in a mode-0700 receipt outside Git.
- Every target boot, hash, state, mount, verify, activate and rollback command
  is sent through a caller-supplied authenticated wrapper. Radxa-local `/proc`
  data is not used for target evidence.
- Pinned the target boot ID, transaction SHA, prepared transaction metadata,
  stock and AU AppNavi hashes, pointer preimage, both navigation mounts and the
  captured `/update` mode.
- Added one AU-only rollback attempt after activation or postcheck failure,
  with manual recovery output when the pointer is foreign or recovery is unsafe.
- Added 17 stub-only controller tests covering dry-run, exact prepared-state
  version pinning, other pin refusals, atomic receipts, one activation,
  recovery, update mount drift, foreign pointers and idempotent rollback. No
  activation, restart or reboot was performed.
- Installed the controller source on the Radxa with SHA-256
  `a0cbbf7b4bf5e8a2bd822739b14651687a442d3599c1c89a1f1212789d8c0514`.
  Its live default dry-run exited 0 with `result=DRY_RUN_OK`, including a
  verifier exit of 0. The private receipt at
  `controller-runs/20261202T154005Z.15649` has SHA-256
  `4a0a52f7e77516a66c230fd5c311a6341b934c042ffd7fdbb7e66cf12096ed4d`.
  The pointer remained stock; no activation, restart or reboot occurred.

## 2026-12-03 - 1.0.6

- The v1.0.5 metadata path called `setfattr` for every desired non-`-` label,
  including destinations that already carried the exact stock label. A
  no-op write can return EPERM even though the required metadata is present.
- Version 1.0.6 reads the current label when `getfattr` is available and skips
  the write on an exact match. A differing label must set successfully and read
  back exactly; otherwise prepare remains fail-closed.
- Desired `-` behavior and the existing `chmod`/`chown` checks are unchanged.
  Fake-root tests cover same-label success with an EPERM `setfattr`, and
  differing-label failure with temporary cleanup and read-only remount.
- Resume logic is not included in this correction; it remains the next
  separately reviewed update.

## 2026-12-03 - 1.0.6 architecture correction

- The architecture decision is no resume support. Every prepare invocation
  obtains a fresh inactive snapshot, and this correction does not add resumable
  snapshot state.
- Snapshot row appends are now checked individually rather than relying only on
  the final rename. ENOSPC or another append failure removes temporary files
  and stops prepare before remount, with no partial manifest published.
- Prepare now requires inactive `/navi` to be mounted read-only outside
  `--no-remount` test mode. This check precedes source verification, snapshot
  creation, state creation and remount.
- Added fault-injected row-write and inactive-read-write regressions. The full
  focused harness passes 27 tests.

## 2026-12-03 - 1.0.6 physical preparation qualification

- Completed a fresh 181,179-path inactive-slot snapshot and the full pinned AU
  map/AppNavi installation on physical boot
  `REDACTED-PREPARATION-BOOT`.
- Required no stock-file pruning, preserved the stock active pointer and active
  AppNavi hash, and returned both navigation slots to read-only mounts.
- The separate read-only verifier exited zero and reported the full payload
  inventory and hashes match. Activation, restart and reboot remain unperformed.

## 2026-12-02 - 1.0.5

- A real BusyBox 1.23.2 userland run showed the v1.0.4 snapshot process launch
  cost: a synthetic 500-path scan had not completed after 120 seconds, and a
  5,000-path scan had not completed after 210 seconds. Both benchmarks were
  stopped by timeout rather than reported as completed timings.
- The live transaction recovered to roughly 50-56 paths per second, so its
  healthy v1.0.4 run should continue. Version 1.0.5 is a future update and does
  not justify interrupting or replacing the running transaction.
- The isolated 1.0.5 copy combines snapshot metadata into one `stat`, caches the
  available hashing tool, removes per-path `awk`, and explicitly checks snapshot
  completion before remount. Byte ordering and manifest records are unchanged.

## 2026-12-02 - 1.0.4

- The first physical `prepare` attempt failed closed before remounting or
  changing `/navi`: stock BusyBox 1.23.2 rejects `unzip -t` as an unsupported
  option. The pointer remained on `/navi2` and both navigation slots stayed
  read-only.
- A target-only fixture proved that BusyBox `unzip -p` returns success for
  valid, deliberately corrupted and truncated ZIP files, so it is not an
  acceptable CRC-test substitute.
- Version 1.0.4 capability-detects Info-ZIP test mode. Where `-t` is absent it
  retains the mandatory exact full-archive SHA-256 pin, exact member inventory
  and installed-file verification, and reports that integrity path explicitly.

## 2026-12-02 - 1.0.3

- A retained physical mount capture showed the stock unit mounts `/update`
  read-write while `/navi` and `/navi2` remain read-only. Version 1.0.2 would
  therefore fail closed before preparation despite not writing `/update`.
- Prior vendor qualification also proved that the target BusyBox `awk` aborts
  on any `-v` assignment, and the stock BusyBox `unzip` did not have confirmed
  `-Z1` support.
- Version 1.0.3 keeps the `/navi2` read-only admission, accepts and preserves
  the stock `/update` mode, removes every target `awk -v` call, and provides a
  strict `unzip -l` inventory fallback without weakening extra-member refusal.

## 2026-12-02 - 1.0.2

- Radxa-native execution exposed that the Debian default awk rejected the
  interval expressions used for CRC and SHA-256 field validation. Valid fixture
  inventories therefore failed before any transaction mutation.
- Version 1.0.2 keeps the exact field lengths and accepted hexadecimal alphabet
  while using portable `length()` checks.

## 2026-12-02 - 1.0.1

- Confirmed by source audit that the existing Radxa update-media service cannot
  expose arbitrary AU archives; it requires a complete block image and pinned
  replacement-region plan.
- Stopped an aborted plaintext tunnel before use and replaced the transport
  design with ciphertext-only, RSA-wrapped-key delivery.
- A real ciphertext transfer exposed repeated Quick Tunnel QUIC inactivity and
  a destructive partial-file retry. Prepared 62 AppNavi and 260 map ciphertext
  chunks, each 8 MiB except the final chunk, with a complete SHA-256 manifest.
- Preserved the product boundary: transfer preparation does not perform or
  authorize inactive-slot preparation, pointer activation, restart or reboot.

## 2026-12-02 - 1.0.0

- Added the exact AU map and AppNavi normalized inventories from the confirmed
  preparation artifacts, excluding all vendor and map bytes.
- Added a POSIX shell transaction tool for the confirmed Gen5W p14/p15 layout.
- Added stock hash and pointer guards, inactive-only prepare, full source and
  installed inventory verification, metadata application and regional-only
  space pruning.
- Added explicit atomic pointer activation, exact-preimage rollback and
  confirmed stock reclone recovery.
- Added a fake-root harness covering active immutability, pointer immutability,
  foreign state, interrupted extraction, space pruning, rollback and recovery.
