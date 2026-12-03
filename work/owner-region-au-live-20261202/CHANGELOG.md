# Changelog

## 0.7.3 — 2026-12-03

- Add a hash-pinned, 60-second POSIX readiness gate before the existing AU
  loader hook. It requires all three owner recovery units and the actual
  `10.42.0.1:22` listener, fixing the observed boot-time race where unit
  ordering alone was insufficient.
- Add focused delayed-listener success and precise timeout-refusal tests.
- Preserve the existing country-12 candidate, rollback path, read-only bind,
  loader-hook pin and no-reboot behavior.

## 0.7.2 — 2026-12-02

- Add a dedicated `Type=oneshot` AU service ordered after all three wired
  recovery units and before `ApplicationLauncher.service`.
- Hash-pin the existing loader hook before executing it; the pre-launch path
  never uses `--reload-appsetup`. Escape systemd `%` specifiers so the target
  systemd 225 passes literal `printf` format tokens to the shell.
- Add an offline target-root install/restore transaction with atomic writes,
  exact unit admission, versioned preimage state and foreign-unit refusal.
- Add focused ordering, install, idempotence, rollback, drift and symlink
  tests. The existing USB failsafe loader remains byte-for-byte unchanged.
- Add a target-compatible POSIX-shell installer because the live PID1
  namespace has no Python interpreter. Its five focused fake-root tests cover
  install/idempotence, exact preimage restore, foreign-state refusal,
  symlink/receipt drift and rollback after injected link-creation failure.
- Install and enable the exact corrected unit on boot
  `REDACTED-PREPARATION-BOOT`. After returning PID1 root to
  read-only, the unit completes `state=already-au`, remains `active (exited)`,
  preserves the exact read-only country-12 bind and leaves all three wired
  recovery services active. Cold-reboot persistence remains unqualified.

## 0.7.1 source persistence follow-up — 2026-12-02

- Add `region_au_persist.sh`, a separately invocable per-boot transaction
  that pins the exact 0.7.1 deploy/reload helpers and country-12 candidate.
- Reuse the existing deploy API for one read-only bind, stock preservation,
  prior-candidate detach and rollback; no live loader or rootfs file is edited.
- Add fresh-boot generation, repeat-call idempotence, stale boot ID,
  prior-candidate migration, APPID-60-only reload, recovery/hash refusals,
  rollback and hash-pinned hook tests.
- Document that the live initial-root loader has no pre-AppSetup hook, so
  reboot persistence remains source-tested and unqualified.

## 0.7.1 — 2026-12-02

- Fix silent capture exit after `write_receipt running` by making
  `settings_pids` return success on no match and installing an EXIT guard that
  publishes a final failed receipt/detail for unexpected nonzero exits.
- Accept a reconciled old AppSetup whose `/proc/<pid>/exe` resolves through
  `/`: capture takes the admitted predecessor hash only from matching
  primary and detach receipts, and reload requires it to equal the recorded
  predecessor hash.
- Add regression fixtures for `/` exe capture success, missing receipt
  refusal with final failure receipt, and reload with `/` exe.

## 0.7.0 — 2026-12-02

- Repair `reconcile-detach` after a lazy detach where the surviving process
  resolves through `/`: require the recorded detach state, zero mounts, stock
  visibility, one unchanged APPID-60 PID, hash, cmdline and executable
  boundary, and never issue a second unmount.
- Make `settings_pids` return success when no match is found so negative
  reconcile cases write the intended refusal receipt instead of exiting
  silently under `set -e`.
- Fix the reconcile fixture to hash the original running image and add the
  full negative reconcile coverage.
- Record version, history and documentation for the manual reconcile step.

## 0.6.0 — 2026-12-02

- Add explicit `disable --detach-busy` migration handling for an AppSetup
  process that keeps the owned bind busy.
- Require one owned read-only mount, matching receipt/generation/journal IDs,
  one APPID-60 process, an admitted stock/current/new hash, and preserved
  command line before requesting lazy unmount.
- After lazy detach require mount count zero, stock visible, the same live PID
  and hash, unchanged cmdline, APPID 60, and `TARGET` or `TARGET (deleted)`
  executable resolution.
- Write a separate explicit `detach.receipt` for success or refusal while
  preserving the primary deployment receipt until successful detach.
- Add busy-detach tests for lazy-option failure, foreign mount, duplicate PID,
  wrong hash, remaining mount, missing stock, process death and success.
- Document the exact current live migration generations.

## 0.5.0 — 2026-12-02

- Add `region_au_reload.sh --capture` to create the new generation's
  `appsetup-launch.before` after the old bind is disabled and before apply.
- Capture exactly one APPID-60 process, pin its admitted stock/current/new
  binary hash, exact `cmdline_b64`, boot identity, read-only root and wired
  listener, and create the record with no-overwrite semantics.
- Require the recorded boot identity during reload and validate the manifest
  boot identity before capture or restart.
- Document the required order: disable old, stage, capture, apply, reload.
- Add capture tests for success, wrong predecessor, duplicate/missing PID,
  malformed cmdline, boot drift and no overwrite.

## 0.4.0 — 2026-12-02

- Add the five-byte AppSetup startup parser override at `0x2d6efc` to the
  existing notification-handler candidate.
- Pin the generated postimage at size 15,043,040 and SHA-256
  `e54af1104d34b9d530567e730525494cc5b021147e8ab5949a4a09c6e9bc646e`.
- Admit the current live `557239b6...` postimage and the new postimage in the
  shell deployer while retaining the stock rollback hash.
- Make reload take its target hash from the generation manifest and accept a
  stock, current-candidate or new-candidate predecessor.
- Add exact candidate hash, patch byte and decoded instruction tests, plus
  current-to-startup deployment and reload migration coverage.

## 0.3.0 — 2026-12-02

- Add bounded OEM Settings reload helper for the existing `version=1`
  `appsetup-launch.before` record, including `cmdline_b64` decoding.
- Require read-only root, exactly one read-only AppSetup mount, the corrected
  wired listener hex `01002A0A`, visible candidate, stock running process,
  APPID 60 and `ask_binary_name=AppSetup` before any DBus mutation.
- Add mocked reload tests for launch, respawn, wrong hash, duplicates, timeout
  and all preflight gates.

## 0.2.0 — 2026-12-02

- Add a `/bin/sh` live deployer for units without Python.
- Accept a prebuilt exact candidate, back up stock and candidate atomically,
  and check stock, candidate, size, symlinks, root read-only, PID1 namespace,
  wired recovery and foreign mounts.
- Add 30 focused shell checks with a fake mount and fake `/proc`.
- Parse mount and listener state with POSIX shell reads; the live deployer
  uses no `awk`.
- Correct the wired listener hex to `01002A0A` and make rollback unmount an
  exact-candidate bind before read-only or journal completion.
- Force signal traps through EXIT rollback.
- Keep disable and restore usable without the wired-recovery listener.

## 0.1.1 — 2026-12-02

- Compare mount ownership by source inode and mount id, matching the live
  mountinfo semantics for bind mounts.
- Adopt the crash window between bind and journal write only when the mount
  source is the exact staged postimage.
- Require root and the PID1 mount namespace for activation.
- Persist fixture mount state so CLI exercises survive across commands.

## 0.1.0 — 2026-12-02

- Add hash-bound AppSetup AU stage/apply/status/disable/restore transaction.
- Pin exact stock and postimage hashes, versioned preimage and receipt.
- Gate the unqualified AppLauncher candidate.
- Add focused synthetic tests and deployment notes.
