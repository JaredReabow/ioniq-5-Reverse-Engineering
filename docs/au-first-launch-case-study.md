# Australian AppNavi first launch: one-unit case study

Recorded 2026-12-23. This is a measured owner-unit result, not a claim that
the same artifacts work on another Gen5W build. The stock vehicle controls,
stock launcher script, SSH recovery routes and the established later AU
handover were retained.

## The visible symptom and cause

The stock launcher starts `/navi/Bin/AppNavi` with `-cv:5`. A later owner AU
handover relaunches it with `-cv:12`. That order permits a brief UK map before
the Australian map. The desired change was to select country 12 on the
**first** AppNavi launch without altering the stock script or disabling the
recovery handover.

A first attempt used a one-use launcher guard. After a controlled reboot,
its persistent state was already `CLAIMED` by a different boot ID, and the
reachable boot therefore took the intended stock fallback. Read-only
evidence traced the extra boot to the stock SPI validation path:

1. `/lib/systemd/esinit` creates `/tmp/spi_validation_NOK` and removes it
   when `/sys/module/micom/parameters/spi_validation` becomes `1`.
2. `spi-validation.path` watches the marker. `/etc/spi-validation.sh` waits
   ten seconds, then requests a MICOM SPI watchdog reset if still pending.
3. The intervening boot's trace contained two `spi-validation.sh` processes
   before launcher start. The following kernel reported `Boot Reason : SPI WDT`.

These observations support a stock early reset consuming the one-use claim.
They do not prove what, if anything, was visible on the display during that
short boot.

## The implementation

An exact-hash `ApplicationLauncher.service` drop-in runs an owner-built guard
as the effective `ExecStart`. The stock unit and `/app/bin/AppLauncher.sh`
remain byte-identical. The guard checks the root-owned regular SPI marker
**before** claiming a transaction. While it persists, the guard waits up to
20 seconds without claiming or launching either wrapper. It leaves the SPI
marker and stock reset service untouched.

On a stable boot the guard durably changes an exact `ARMED` or prior-boot
`ACCEPTED` record to `CLAIMED`, then starts the trial launcher in a private
mount namespace and child cgroup. A read-only bind exposes the reviewed
trial wrapper only to that child. A narrowly scoped exec shim rewrites the
single `/navi/Bin/AppNavi` argument `-cv:5` to `-cv:12`; unrelated paths and
arguments are unchanged. The guard waits for two observations of one live
country-12 AppNavi and Home before writing `ACCEPTED` with the boot ID,
transaction and drop-in digest. A later boot can reclaim that exact accepted
transaction; a same-boot reentry launches no duplicate.

An incomplete `CLAIMED` record, wrong country, missing Home, timeout or
uncertain trial result follows the guarded stock fallback. The trial cgroup
must drain before stock starts, to avoid two launchers. Root was returned
to read-only after the additive drop-in was installed. The exact-hash
rollback removes only that drop-in and reloads the stock unit outside the
trial window. A full-disk restore image is a separate recovery project.

## Reproduction sequence for this firmware

1. Record the firmware identity, active navigation path, stock launcher
   unit/wrapper hashes, installed drop-ins, root mount state and two
   independent wired SSH listeners. Preserve the working AU handover.
2. Build the guard and shim from reviewed source in a matching systemd 225
   guest. Verify x86-64 loader, libc symbols at or below the unit's glibc
   2.24 ceiling, and SHA-256 of every release artifact.
3. Run the host unit tests and 22 guest scenarios. Those cover the SPI wait,
   timeout and malformed marker; first and later accepted boots; same-boot
   reentry; incomplete claim; wrong-country/missing-Home witness; and
   fallback drain. Stop on any hash or test mismatch.
4. Generate a fresh transaction and local five-file manifest: guard,
   shim, trial wrapper, exact `ARMED` record and rendered drop-in. Stage
   the first three as inert files; read back UID, mode, regular-file status
   and digest. Capture the stock launcher start paths again on the same boot.
5. Arm only with the reviewed helper. Verify `Type=notify`, exact drop-in,
   one reload, root read-only, both SSH routes on one boot ID and a passing
   pre-reboot launcher capture. An uncertain arm result is a stop, not a
   reason to retry blindly.
6. Reboot. If the SPI marker is pending, require `spi-gate wait` and an
   unchanged `ARMED` record through that short boot. On the stable boot,
   require `AppNavi -cv:12`, open Australian map files, the Home witness,
   `ACCEPTED`, both SSH routes and root read-only.
7. Reboot again and require `claim accepted-trial` and a new `ACCEPTED`
   record for the new boot ID. Keep the exact drop-in after success; its
   presence is what makes the first-launch selection persistent.

The 0.8.0 guard passed 22 systemd 225 guest scenarios, seven trial-unit
tests and 25 launcher pin/capture tests. On the owner unit the first
controlled reboot included a short SPI-pending boot whose state stayed
`ARMED`, followed by a stable accepted country-12 launch. A second
controlled reboot reclaimed that accepted transaction and again reached
country-12 AppNavi and Home at about 15 seconds. Twenty Australian map
descriptors were open after each stable boot; both wired SSH ports answered
on the same boot ID and root remained read-only. A Home screenshot was
captured after the first stable boot. The second screenshot showed the
stock profile confirmation, so it does not directly prove Map pixels.

## Boundaries

The observed result is repeatable **country-12 AppNavi startup** on one
unit. It does not establish compatibility with another firmware, complete
navigation behavior, map data rights or the display state after every cold
start. A later cold boot and visible Map check remain useful observations.
The exact firmware and artifact hashes are kept in the owner's private
release runbook; copying them to another unit would bypass the identity
gate. No OEM binaries, personal identifiers, credentials or screenshots
are included here.

## Later owner-unit observations (2026-12-24)

The operator disabled thirteen optional owner-installed UI, Wi-Fi and
wireless-projection boot links using an exact-target journal. The Australian
first-launch guard, later AU handover, stock vehicle services and two wired
recovery listeners remained enabled. A controlled software reboot and a
separate physical head-unit Reset both reached one country-12 AppNavi with
Australian map files open, Home running, both wired listeners reachable and
the root filesystem read-only. The optional wireless projection worker did
not restart. The operator opened Map after Reset; a screen capture showed
Australian map labels, and Home returned afterward. This extends the earlier
country-12 process observation to visible Map on that unit, without
establishing a full vehicle-off cold boot.

The systemd startup milestone was 15.577 seconds before the optional-service
profile and 12.337/12.368 seconds on the two later restarts. Those figures
measure systemd startup, not display-ready or navigation-ready time, and the
restarters were not proven power-off cold starts. The separate display clock
was one hour ahead while UTC matched an external clock; the owner corrected
the UI with its Manual time setting. No timezone/DST cause or reboot
persistence was established for that clock setting. The exact link names,
rollback journal, screenshots and timestamps remain in the private runbook.
