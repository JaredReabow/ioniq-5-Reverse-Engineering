# Gen5W replay operator status - 2026-12-14

This is a public-safe summary of the privately owned Gen5W bench unit. It
separates a stack that currently works from a repeatable installation path.
It is not an installer, recovery recipe or claim that one command can restore
the unit.

## How to read the evidence

The terms below are not interchangeable:

- **Source only**: code or documentation exists, but the change is not on the
  head unit.
- **Installed**: the files and versioned receipts are present. This does not
  by itself prove that the service loaded the new files.
- **Live-loaded**: the running process reports the installed version and the
  expected service state.
- **Cold-boot verified**: the same state returned after a controlled reboot
  and passed bounded read-only checks.
- **Physically verified**: an owner observed the result on the head-unit
  display or on the vehicle. A command receipt alone does not establish a
  physical effect.
- **Host-tested**: an automated test, usually against a fake root, passed on
  the host. It does not prove that the transaction ran on a fresh head unit.

## Working live stack

The latest bounded acceptance passed all 16 read-only checks after a
controlled reboot and again after a signed Connect dispatch pair. The current
unit has:

- an active read-only root filesystem;
- SCOURGE 1.1.9 with all six stages reported and its bootstrap service
  enabled;
- an associated Wi-Fi station with a lease and a checked Internet path;
- authenticated primary and backup wired root routes, plus the enrolled
  remote administration service;
- one HomeScreen process and one Australian-region AppNavi process with its
  map assets open;
- installed Connect agent 0.76.32-r1 and a matching managed relay;
- a Global SSH owner preflight that automatically preserved a provably stale
  marker on a later boot and restored authenticated access; and
- file-level backups and rollback receipts for the installed components.

The owner previously verified Home, map route guidance, Connect, Wi-Fi,
Battery and Tweaks on the physical display. A later compositor capture also
showed a normal Home frame. The current boot's map route was not repeated by
an observer.

Connect source 0.76.34 contains a later presentation fix, but it is source
only. The head unit and relay remain on 0.76.32. A signed request pair reached
the head unit journal with terminal completion, which proves dispatch through
the signed relay and local adapter. It does not prove a measured blower change
on this build; the physical relative-fan result belongs to an earlier build.

Stock BlueLink connectivity is a separate path. Ordinary Wi-Fi Internet
access works, while an authenticated OEM cloud session, live traffic delivery,
online voice and vehicle-off remote start are not established. Static URI
inventory and a clone's local controls are not substitutes for an end-to-end
OEM transaction.

## Repeatability matrix

| Phase | Live state | Host-tested repeat path | Remaining qualification |
| --- | --- | --- | --- |
| Role and capacity baseline | Read-only root, active services, free-space and process checks pass. | Bounded read-only checker with fixture tests. | A clean-stock replay must establish the same baseline and record exact preimages. |
| Recovery access | Primary and backup wired routes and the enrolled remote service work. | Backup SSH install, status and rollback, plus the owner-marker preflight and a fake-root restore core, have tests. | Clean-stock primary enrollment, the same-unit remote-client restore and its target-side installer are not qualified. |
| SCOURGE | Version 1.1.9 has completed a controlled cold boot with all six stages. | Target-side staging with preimages and rollback passed 20 fake-root tests. | The complete bootstrap has not been replayed from clean stock. The installed helper/archive lineage is not proof of the fresh-replay package pin. |
| Wi-Fi station | Association, address, DNS and Internet reachability work after boot. | The stock-but-rooted wrapper pins all ten copied files; its targeted, combined and owner suites pass, with one expected skip in the combined suite. | Credential creation and radio activation remain manual and private. The wrapper has not run on a fresh head unit. |
| Australian navigation | The Australian slot is selected, AppNavi runs at country 12, and both root and navigation storage return read-only. | The strict slot transaction has a zero-prune guard and fake-root coverage. | No live strict replay is recorded, and the earlier live install predates the guard. The next run needs measured peak-space headroom. |
| Home and display modules | Tweaks, Battery and the combined menu have live use; HomeScreen is running. | Plan, apply and rollback modules have tests and prior live use. | HomeScreen reload is manual. Older Wi-Fi display snapshots do not satisfy the newer rollback contract. |
| Connect agent | 0.76.32-r1 returned after a controlled reboot; the relay is online. | Two amd64 builds were byte-identical, and the version-owned transaction passed 16 fake-root tests. | There is no complete clean-stock replay, and the current build has no newly measured physical blower result. |
| Remote client restore | The existing enrolled client and recovery preflight work on the unit. | A read-only exact-delta planner, fake-root apply/rollback core and plan-only target shell passed 44 module tests. | The real-root apply is rejected. Target capacity accounting, crash recovery, a live installer and an actual restore remain open. |
| Whole-device restore | No whole-device job has been run. | No qualified offline clone exists. | A fresh stock-to-current replay and byte-identical whole-device restoration have not been performed. |

## Safe replay sequence

The order below is a qualification plan for a sacrificial unit, not a command
sequence for the current owner unit:

1. Capture a read-only identity and capacity baseline: root and writable
   mounts, installed component receipts, loaded versions, active processes,
   recovery routes and free space.
2. Prove both wired recovery routes before changing the system. Verify the
   constrained remote route as well if it is already enrolled; otherwise
   qualify it after its separate install phase. The target must return to a
   read-only root after every tested step.
3. Re-run the exact package transaction and rollback on the host. Confirm that
   it pins the intended release and refuses the installed unit where designed.
4. Recalculate free and peak space for this unit and the selected transaction.
   Record a hash-verified backup outside the nearly full writable partition.
5. Run the target-side read-only preflight. Stop on a version, ownership,
   mount, pin, authentication or capacity mismatch.
6. Apply one phase at a time, retaining its preimage and rollback receipt.
   Complete the phase's service, version, recovery and read-only-root checks
   before starting the next phase.
7. Preserve the stock Australian regional data. A nonempty regional deletion
   plan or positive capacity shortfall is a stop condition.
8. Finish with a controlled reboot, the bounded 16-check acceptance and an
   attended physical check of the applications needed for acceptance.

Vehicle controls are outside that qualification sequence. A logged command
does not replace observation of the requested physical state.

## Verification boundaries

An installed file is not live-loaded state, and a loaded process is not a
cold-boot result. A fake-root pass is not a head-unit pass. A successful
documentation or privacy harness is not hardware validation.

The current acceptance check covers mounted read-only state, SCOURGE,
association and Internet reachability, Home and Australian AppNavi processes,
both recovery listeners, Connect receipts and the existing remote service. It
does not establish a new enrollment, every application view, a fresh map
route, a signed climate effect or a complete clean-stock replay.

The Global SSH reboot produced an observed additional boot ID before the later
boot completed. Automatic recovery was verified on that later boot, but the
extra boot remains unexplained and prevents calling the event a single clean
reboot.

## Storage and restore limits

The writable data partition was only about 16 MiB free during the Connect
0.76.32 baseline, with roughly 2 GiB of available memory. Later read-only
capacity checks measured roughly 65 MB free on root and 23 MB on writable
state. These are different observations at different times; every replay must
measure its own mounts again.

The Connect package was staged in temporary memory after hash-verified copies
of old transfer directories were backed up off the unit. Temporary staging
does not make a permanent installation fit. A package transaction must budget
its archive, extracted peak and rollback preimages together.

There is not enough space for a full static remote-client copy plus complete
local preimages. A restore must use an exact delta with crash recovery and
must leave both recovery routes available. The current public status does not
contain a qualified target-side installer for that case.

The retained backups are file-level. They can help recover individual damaged
files when the unit still boots, but they cannot reconstruct eMMC boot areas,
partition metadata or replay-protected storage. There is no retained full
partition image and no qualified byte-identical device restore.

A later read-only media check found a mounted 256 GB USB stick with about
154 GB free, enough by nominal byte count for one 127.3 GB eMMC user-area
image. The stick already contains earlier file-level backup directories.
No image was made: the head unit is running from that eMMC, and its writable
partitions cannot form a byte-consistent whole-device image while live.
An independently verified offline reader or rescue environment is still
needed before a full clone can be qualified.

## Receipts

- [Running-unit and repeat-install status](REPLAY-STATUS-20261214.md)
- [Bounded live stack check](HEADUNIT-STACK-LIVE-CHECK-20261214.md)
- [Connect 0.76.32 installation boundary](CONNECT-07632-LIVE-RECEIPT-20261214.md)
- [Connect signed dispatch boundary](CONNECT-07632-SIGNED-CLIMATE-DISPATCH-20261214.md)
- [Global SSH owner-recovery receipt](GSC-OWNER-PREFLIGHT-LIVE-RECEIPT-20261214.md)
- [Historical phase audit](REPLAY-AUTOMATION-STATUS.md)
- [Stock and clone boundary](STOCK-BLUELINK-PATHWAY-20261214.md)
