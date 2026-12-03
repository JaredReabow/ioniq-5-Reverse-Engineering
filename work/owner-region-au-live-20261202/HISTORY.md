# History

## 2026-12-03 - recovery-listener readiness gate

On boot `REDACTED-LIVE-BOOT`, the AU oneshot ran before
the wired SSH listener was actually ready and refused with
`detail=wired-recovery`, even though systemd ordering named the three recovery
units. Version 0.7.3 adds a bounded, hash-pinned readiness helper that checks
both the units and listener before invoking the unchanged AU transaction.

The current boot was recovered without reboot: the country-12 AppSetup process
and PID1 read-only bind both match `e54af110...`, AU translation resources are
mapped, AppNavi remains the AU binary with `-cv:12`, wired recovery remains
active, root remains read-only, and SCOURGE verifies 6/6. Cold-boot
persistence still requires a future authorized reboot qualification.

## 2026-12-02 - live AU pre-AppSetup service installation

The target PID1 namespace has no Python interpreter, so the Python target-root
installer was replaced at the live boundary by a hash-pinned POSIX-shell
installer. Five isolated fake-root tests passed, including injected partial
failure rollback and exact preimage restoration.

The corrected unit SHA-256
`c298929c710a19647caff08cad79b62160e66be12c8e588f7e3ef9ee777648cc`
was installed and enabled on boot `REDACTED-PREPARATION-BOOT`.
Its first manual start correctly refused because the coordinator had not yet
returned PID1 root to read-only. After that state was reconciled, root was
read-only and the bounded retry completed with `state=already-au`. The unit is
`active (exited)`, the exact country-12 candidate remains one read-only bind,
and owner Ethernet, auth and web recovery remain active. No reboot occurred,
so pre-AppSetup ordering and persistence after a cold boot remain unverified.

## 2026-12-02 - dedicated AU pre-AppSetup service

Live timing showed the stock `ApplicationLauncher.service` begins near 21
seconds while `initial-root-failsafe.service` begins near 109 seconds. Patching
the looping USB loader would therefore be late and would couple independent
recovery behavior to region persistence.

Add a dedicated `Type=oneshot` unit ordered after the owner Ethernet, auth and
web recovery services and before `ApplicationLauncher.service`. It verifies
the exact loader-hook SHA-256 before invoking the no-reload boot transaction.
The target-root installer accepts only an absent or exact owned unit, records
private state on `/rw_data`, installs the exact enablement link atomically and
restores the recorded preimage. The existing USB loader remains unchanged.

## 2026-12-02 - source-only reboot persistence transaction

Add a separate per-boot transaction around the existing 0.7.1 deployer and
reload helper. The transaction pins both helper hashes and the exact country-12
AppSetup candidate, stages a new generation for the current boot ID, returns
idempotently when the exact candidate already has one read-only bind, migrates
an owned prior `557239b6...` candidate, and rolls back only its own mount.

The live initial-root loader is unchanged. It currently has no plugin hook and
its service is ordered after `multi-user.target` without a
`Before=ApplicationLauncher.service` edge, so invoking the transaction from
its polling loop would not guarantee the AU bind exists before AppSetup. The
new hash-pinned loader-hook boundary and 44 focused synthetic checks are
source-only; restart persistence and pre-AppSetup ordering remain unqualified.
No device, modem, radio, rootfs or vehicle control was touched.

## 2026-12-02 - live country-12 AppSetup activation

Installed generation `gen-20261201T175519Z-24955` on boot
`REDACTED-PREPARATION-BOOT`. The explicit detach reconciliation,
launch-record capture, read-only bind apply and AppSetup-only reload completed.
One AppSetup process now executes the exact country-12 candidate
`e54af1104d34b9d530567e730525494cc5b021147e8ab5949a4a09c6e9bc646e`
with the preserved critical-argument hash. Root remains read-only, wired root
SSH remains listening and connected, and the modem remains powered and online
false. This verifies live installation and process identity; a native region
getter or visible AU presentation observation is still required to verify the
product-visible region.

The bounded follow-up checked the eight newest post-reload DLT files for the
AppSetup `currentRegion:` model-field dump; none contained the line. Candidate
execution remains the strongest live evidence, while visible/native region
consumption remains open.

The official AU modem payload was also decrypted and all inner integrity
checks passed. Read-only UBI extraction completed for `NON-HLOS.ubi`,
`mdm9607-sysfs.ubi` and `persist.ubi`. The QMI configuration files contained
no APN value, profile ID or profile path. No APN or modem write was made; an
authentic AU `mofgen2.conf` or MOFManager default/template entry remains the
named external prerequisite.

## 2026-12-02 - capture after `/` exe reconcile

Fix capture exiting silently before recording the running PID. The process
discovery helper now returns success on no match, and an EXIT guard publishes
a final failed receipt. When the reconciled process exe resolves through `/`,
capture accepts the predecessor hash only from matching primary and detach
receipts; reload requires that same recorded hash. No device was contacted.

## 2026-12-02 - reconcile lazy-detach exe boundary

Complete the 0.7.0 reconcile path for a successful lazy detach whose survivor
resolves through `/`. Revalidate the detach and primary receipts, zero target
mounts, stock visibility, one unchanged APPID-60 process, hash, cmdline and
executable boundary, then mark the generation disabled without a second
unmount. Repair the negative-path fixture and make process discovery return a
refusal rather than exiting silently. No device was contacted.

## 2026-12-02 - busy-bind migration detach

The normal disable path failed closed because PID 27428 kept
`/app/bin/AppSetup` busy. Add the explicit `--detach-busy` option to the
deployer. It admits lazy unmount only after validating the exact owned mount,
receipt, manifest, journal, APPID-60 process, predecessor hash and command
line. Post-detach checks require stock visibility and an unchanged live
process. A separate detach receipt records success or the exact refusal.
No device was contacted.

## 2026-12-02 - pre-apply AppSetup snapshot capture

Close the missing launch-record blocker without changing the AppSetup binary.
Add `--capture` to the reload helper so a staged generation can record the
still-running current AppSetup after the old bind is disabled and before the
new bind is applied. The record is created atomically without overwrite and
binds APPID 60, PID, exact command line, boot identity and an admitted
stock/current/new executable hash. No device was contacted.

## 2026-12-02 - startup-region parser candidate

Extend the AppSetup research postimage with the fixed-length startup parser
override at `0x2d6efc`. The new candidate retains both late notification
handler edits, preserves the running `-cv:5` argv, and binds to digest
`e54af1104d34b9d530567e730525494cc5b021147e8ab5949a4a09c6e9bc646e`.
Admit the current live handler-only postimage and the new postimage in the
deploy and reload models. Reload may move from a stock or either candidate
predecessor to the hash recorded in the new generation manifest, while stock
remains the disable/restore target. No device was contacted.

## 2026-12-02 - bounded Settings reload

Add a POSIX helper that reads the existing generation launch record, validates
the visible candidate and mount gates, then uses AppLauncher terminate/launch
only for AppSetup. It verifies one new candidate process with APPID 60 and the
same critical arguments. Failures stop and leave coordinator recovery.

## 2026-12-02 - shell deployer

The live unit has no python3, while its AppSetup stock hash and size passed.
Add a POSIX `/bin/sh` deployer that accepts a prebuilt exact candidate, stages
versioned stock/candidate backups under `/rw_data`, and binds with read-only
remount after checking PID1 namespace, root read-only, wired recovery and
foreign mounts. Add a synthetic shell harness. No device was touched.

## 2026-12-02

Build the AU presentation-region deployment bundle from the retained stock
AppSetup, `appsetup_candidate.py`, the owner-region profile and the AU
country-12 evidence. Pin the AppSetup postimage digest and keep the
AppLauncher constructor candidate gated. Use `/rw_data` staging and temporary
bind mounts so `/app` is preserved. No device, reboot or vehicle was touched.
