# Gen5W replay status — 2026-12-14

This is a sanitized status record for the privately owned bench unit. The
private repository retains exact inputs, hashes, receipts, backups, rollback
commands and device-specific identifiers. A running installation is separate
from a repeatable installation from stock-but-rooted firmware.

The public-safe phase inventory, conservative replay order and evidence
boundaries are summarized in the
[operator status](REPLAY-OPERATOR-STATUS-20261214.md).

## Running unit

The latest bounded live acceptance passed 16 of 16 read-only checks after a
controlled reboot and again after a signed Connect fan-up/fan-down dispatch.
The root filesystem was read-only; SCOURGE 1.1.9 reported all six stages;
the Wi-Fi station had an address and internet reachability; primary and backup
wired root SSH, Node Global SSH, Connect agent 0.76.32-r1, one HomeScreen and
one Australian AppNavi process at country 12 were present. The owner had
previously confirmed Home, Map route guidance, Connect, Wi-Fi, Battery and
Tweaks on the physical display. A later captured Home frame rendered normally.
The current boot's Map route was not re-tested by an observer.

The M1 relay was upgraded to 0.76.32 without changing its private wired
address or pinned TLS identity. A signed fan-up and fan-down request each
reached the head-unit journal with a terminal `completed` result. This proves
dispatch, not a measured blower change on this build. Earlier attended
tests qualified the relative fan adapter on a prior build. The relay is not
exposed as an independent public WAN service, and vehicle-off climate start
is not implemented. See [Connect dispatch](CONNECT-07632-SIGNED-CLIMATE-DISPATCH-20261214.md).

Connect source version 0.76.34 corrects the optional web client's mixed
live/simulation labels, with full Go and focused browser tests passing.
It is source-only: the installed head-unit agent and M1 relay remain 0.76.32,
and no new vehicle command or physical effect was tested for this UI change.

The Global SSH owner preflight recovered a provably stale marker on a later
boot; the enrolled client returned root, with both wired SSH listeners still
working. An unexplained additional boot ID was observed during the controlled
reboot, so its cause remains open. See [Global SSH receipt](GSC-OWNER-PREFLIGHT-LIVE-RECEIPT-20261214.md).

## Repeat-install boundary

The stock-but-rooted Wi-Fi wrapper's file pins were refreshed against the
checked-in station package and now cover all ten copied files. Hash checks
still fail closed. The targeted suite passed 18 tests, the combined suite
passed 124 with one expected skip, and the owner Wi-Fi suites passed 56.
This is a host qualification; the wrapper was not run on a fresh head unit.

SCOURGE, Wi-Fi and Connect have host-tested package transactions, and the
Australian slot transaction has a zero-prune guard. They have not been run
end to end from a clean stock-but-rooted state. Node Global SSH has an
inventory planner and live service checks, but its same-unit restore
transaction is still under development. Available root space does not fit a
full static client copy plus full-tree preimages; any restore must calculate
an exact delta, preserve both wired SSH routes and return root to read-only.

An isolated private branch now contains a read-only exact-delta and capacity
planner plus a **fake-root-only** apply/rollback test core. The combined
Global SSH module suite passed 43 tests. The core rejects the real root;
live capacity receipts, durable crash recovery and a target-side installer
are still required before any Global SSH restore can be attempted on this
unit. The existing enrolled service remains the recovery route.

A later read-only check measured roughly 65 MB free on root and 23 MB on
writable state. The target shell did not expose `python3` or `node` through
its default PATH, so the current Python-backed planning entry point is not
directly runnable there. No restore or remount was attempted. The published
target shell supports read-only status and refuses install/rollback until
the target parser, capacity checks and crash recovery are qualified.

There is no full partition image of the unit. The retained backups are
file-level and cannot reconstruct eMMC boot areas, partition metadata or
RPMB. A byte-identical whole-device restoration is therefore not yet
qualified. The earlier [replay audit](REPLAY-AUTOMATION-STATUS.md) contains
the phase-by-phase limitations and historical evidence.
