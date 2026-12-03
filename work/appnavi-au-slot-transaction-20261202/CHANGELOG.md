# Changelog

## 1.2.0 - 2026-12-03

- Added the bounded AU-to-AU AppNavi live handover helper. It admits the exact
  boot, AU/stock/AppLauncher hashes, read-only navigation mounts, active AU
  pointer, one launcher-owned country-5 process and the stock runtime-byte
  preimage before requesting country 12 through AppLauncher.
- Removed target `awk -v` use after confirming the vendor BusyBox incompatibility,
  and made post-launch D-Bus qualification tolerate bounded registration delay
  while still requiring three consecutive healthy probes.
- Added honest success, transient-bus, patch-write, launch-failure rollback,
  wrong-byte, wrong-hash and wrong-mapping tests. Assertions now fail loudly
  instead of allowing `&&` chains to print a false PASS.
- Installed helper 1.1.2 on the physical unit with SHA-256
  `ccf21531f443aed820208ca58f7259a9d66c70b3c8ce14c709ea47654f6132b9`.
  Live receipt `REDACTED-PRIVATE-LIVE-RECEIPT` reports exit 0 and `LIVE_OK`.
  AppNavi was verified as `/navi/Bin/AppNavi -cv:12`, opened AUS map/search/skin
  assets, and AppLauncher bytes returned exactly to `410fb65d42`.

## 1.1.4 - 2026-12-03

- Corrected the Radxa reconnect helper's stock AppNavi SHA-256 to the exact
  qualified value already pinned by the transaction and controller.
- Made the historical-transaction staging regression self-contained instead
  of depending on a particular `HEAD^` repository layout, and asserted the
  exact stock hash passed to the controller.

## 1.1.3 - 2026-12-03

- Added a bounded Radxa reconnect helper that pins target boot and transaction
  hashes, preserves the historical script, atomically stages the final script,
  and stops after the controller dry-run.
- Added seven focused cases proving timeout, boot/hash refusal, backup/staging,
  already-final reuse, dry-run failure recording, and absence of apply/rollback.

## 1.1.2 - 2026-12-03

- Changed activation and rollback to write the existing active-navigation
  pointer inode in place, preserving its stock `App::upgrade` SMACK label.
- Added exact pre-write metadata admission and post-write inode, metadata and
  byte verification. A partial write restores the captured preimage before the
  command fails.
- Pinned controller 1.1.2 to transaction SHA
  `21e9b4b2d17a254e86282f437ec19a3753e3c2bb2817027c83ddf40bf3ec62ed`.

## 1.1.1 - 2026-12-03

- Added `bin/au-slot-target-run-ssh.sh` for fixed-target `root@10.42.0.1`
  execution of one POSIX snippet through `/bin/sh -s` on stdin.
- Added dedicated `AU_TARGET_KNOWN_HOSTS` and `AU_TARGET_IDENTITY`
  requirements with symlink, regular-file, emptiness and permission checks.
- Required public-key-only, strict-host-key, noninteractive SSH with no TTY,
  no agent or proxy, one connection attempt and bounded connect/server-alive
  options.
- Preserved remote stdout, stderr and exit status unchanged and removed all
  password, local-shell and alternate-host fallback paths.
- Added exact-argv and malformed-configuration stub tests for the wrapper.
- Bumped the controller to `1.1.1`. Prepared transaction versions `1.0.6` and
  `1.1.1` are admitted; `1.1.0` and arbitrary versions are refused before
  verify or activation. The exact transaction SHA pin remains mandatory.

## 1.1.0 - 2026-12-03

- Added `bin/au-slot-ctl.sh`, a POSIX/BusyBox-compatible Radxa activation gate
  whose default is a read-only verifier dry-run.
- Required an authenticated target wrapper and kept all boot, hash, mount and
  transaction checks on the head unit.
- Pinned target boot ID, transaction script SHA, prepared state hashes, stock
  and AU AppNavi hashes, pointer preimage and mount modes.
- Added atomic mode-0700 run receipts outside Git with target stdout, stderr,
  rc, pre/post evidence and the final result.
- Added one explicit activation attempt and at most one rollback attempt after
  the pointer is observed on `/navi`; no restart, reboot or service action.
- Required the prepared transaction receipt to remain exactly version 1.0.6;
  the controller's own 1.1.0 version does not broaden accepted target state.
- Added 17 focused controller tests. The existing transaction harness remains
  the source of payload and pointer-operation qualification.

## 1.0.6 - 2026-12-03

- Made SMACK metadata application a no-op when `getfattr` is available and the
  current `security.SMACK64` value exactly matches the desired stock label,
  avoiding a spurious EPERM from writing an already-correct label.
- Kept desired `-` behavior unchanged. Differing labels still require a
  successful `setfattr`, followed by an exact label reread; either failure stops
  prepare and uses the existing temporary cleanup and read-only remount path.
- Required the inactive `/navi` slot to be mounted read-only before source
  verification, snapshot creation or any remount, matching the active `/navi2`
  admission gate.
- Checked every snapshot row append. A failed write now removes partial
  snapshot files and stops before remount or manifest publication. Version
  1.0.6 has no resume support and always takes a fresh snapshot.
- Added same-label EPERM and differing-label EPERM fake-root regressions. The
  snapshot-row-write and inactive-read-write regressions bring the focused
  harness to 27 passing tests.

## 1.0.5 - 2026-12-02

- Reduced the inactive-slot snapshot from five external command launches per
  regular file on stock Linux to two: one combined `stat` and one cached
  `sha256sum`. Removed the per-file `awk`, repeated `command -v`, probe `stat`
  and separate `wc` calls without changing manifest fields or ordering.
- Made a failed `find`, `sort`, metadata read, hash, temporary rename or signal
  during snapshot fail closed. Partial snapshot files are removed, and prepare
  stops before any remount or slot mutation.
- Added byte-for-byte manifest equivalence, injected hash-failure and
  SIGTERM-during-scan coverage. The focused harness now passes 23 tests.
- Confirmed against BusyBox 1.23.2 that `stat -c` supports `%a`, `%u`, `%g` and
  `%s`, and that `sha256sum` accepts a file argument and stdin.

## 1.0.4 - 2026-12-02

- Made the optional ZIP CRC preflight compatible with the stock BusyBox 1.23.2
  applet, which has no `-t` option.
- Kept the exact AU map ZIP SHA-256, exact member inventory and installed-file
  verification mandatory when `-t` is unavailable; `unzip -p` is deliberately
  not treated as an integrity check.
- Added a target-style regression stub that rejects any `-t` invocation and
  verifies the compatible fixed-SHA path is selected and disclosed.

## 1.0.3 - 2026-12-02

- Accepted the captured stock `/update` read-write mount while retaining the
  active `/navi2` read-only gate, and preserved the original `/update` mount
  mode across activation and rollback.
- Removed all dynamic `awk -v` use from the target script for the vendor
  BusyBox implementation that aborts on `-v` assignments.
- Added a fail-closed BusyBox `unzip -l` member-list fallback when Info-ZIP
  `-Z1` is unavailable, including full member names containing spaces.
- Expanded the focused harness from 11 to 20 tests for these target boundaries,
  including malformed-listing, failure-restoration, active-slot mount and
  greater-than-2-GiB arithmetic cases.

## 1.0.2 - 2026-12-02

- Replaced `awk` interval regular expressions in inventory hash validation with
  explicit hexadecimal checks plus exact lengths, preserving the same 8- and
  64-character contracts on Debian `mawk` and other POSIX awk variants.

## 1.0.1 - 2026-12-02

- Documented that the Radxa update-media service is a USB block-image replayer,
  not an arbitrary archive transport.
- Added the encrypted, Radxa-key-wrapped, hash-pinned chunk transport boundary.
- Recorded Quick Tunnel QUIC interruption, unsafe plaintext exposure and
  rate-limit handling without adding OEM payloads or credentials.

## 1.0.0 - 2026-12-02

- Initial Australian AppNavi A/B slot transaction tool.
- Added offline inventories, operator documentation and fake-root test harness.

## 1.0.6 live qualification - 2026-12-03

- Qualified physical `prepare` against the complete retained Australian map and
  AppNavi inputs: 181,179-path preimage, 595 journal rows, no prune entries,
  exact receipt hashes, stock active pointer preserved and both slots read-only.
- Qualified the separate read-only verifier with exit status zero. This does not
  qualify activation, AppNavi restart, reboot or visible Australian navigation.
