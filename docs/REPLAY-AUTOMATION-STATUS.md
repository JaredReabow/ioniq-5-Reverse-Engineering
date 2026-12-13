# Replay and automation status: Gen5W bench unit

Status: historical sanitized public summary, 2026-12-12. For the later
live stack and replay status, read [the 2026-12-14 update](REPLAY-STATUS-20261214.md).
This page describes the
privately owned EU 260128 Standard Gen5W bench unit reported in
[`STOCK-DELTA.md`](STOCK-DELTA.md). Detailed runbooks, install receipts,
artifact pins and rollback material remain in the private repository.

## What this page answers

- Which functions currently work on the live unit.
- Which steps have automated tooling and host tests, and which remain manual.
- What the Australian zero-prune guard enforces, and what has not yet been
  exercised on hardware.
- Which recovery connections must stay available during a replay.
- What prevents a complete replay or an offline restoration today.

This is a status and repeatability record. It is not a stock recovery
procedure, a firmware image or a one-command installer.

## Evidence boundary

**Proven live** means observed on this unit across controlled cold boots,
including a final boot with the SCOURGE bootstrap complete, one Australian
navigation process at country 12, the station connected, both wired SSH
listeners active, and the enrolled remote client returning root.

**Automated and host-tested** means a checked-in installer or checker has
automated tests, usually against a fake root. It does not mean the complete
path has been replayed on hardware.

No fresh-stock-to-current end-to-end replay has been performed. No byte-level
stock-to-current root comparison exists, and no full eMMC image is retained.

A read-only audit found that the working live SCOURGE bootstrap uses an older
helper and archive. The fresh-replay staging tool pins a clean repack of the
same bundle. Its archive pin must not be inferred from the installed helper's
status line, and the fresh staging tool refuses the already installed unit.
Moving the live unit to the newer helper would require a separate migration;
no such migration has been performed.

## Live-proven functions

| Function | Current live result | Replay limit |
| --- | --- | --- |
| Unit baseline | EU 260128 Standard Gen5W firmware identity with an active read-only root. | The starting assumption for replay. Provenance of the active root slot is not proved by an image diff. |
| SCOURGE | Version 1.1.9 installed with six stages, an enabled bootstrap service and complete status after controlled boot. | The installed unit is qualified. A complete replay from a clean stock-but-rooted state has not been repeated. |
| Primary wired SSH | Key-only root login on port 22. | Depends on a pre-existing owner-authentication service. There is no qualified installer for a unit that lacks it. |
| Backup wired SSH | An independent listener on port 2222 that is active and enabled after boot and leaves port 22 in place. | The installed listener and its fallback are live. The stock-bootstrap install path has host tests but no recorded live deployment. |
| Wi-Fi station | One supplicant and one DHCP owner. Association, address, DNS and public reachability were verified, and the station services returned after boot. | The package installer and rollback are tested. Credential creation and the radio activation sequence remain manual and private. |
| Australian navigation | The navigation pointer selects the Australian slot. One AppNavi process runs at country 12 with Australian map assets open, the persistence timer is enabled and the stock slot is retained. Both root and navigation storage are read-only after boot. | The payload transaction and persistence units are pinned. A fresh no-prune replay from the stock slot has not been repeated. |
| Home display controls | SCOURGE Tweaks, Wi-Fi controls, Battery and the combined advanced menu are installed. One HomeScreen process was verified, and the owner completed visual checks before and after the controlled reboot. | Display plan, apply and rollback modules are tested and were used live. The Wi-Fi page has snapshot recovery only, and the HomeScreen reload remains a manual step. |
| Remote command relay | The enrolled Node Global SSH client is online, and a remote command returned UID 0 after the controlled boot and after the display repairs. | Service, process and read-only status checks exist. Enrollment and restore from the static recovery copy are not automated or rehearsed. |

## Automation status

| Step | Existing mechanism | Status |
| --- | --- | --- |
| SSH link classification | Host health checker | Host tested and usable |
| Full-state input and phase planning | Host-only manifest planner | Pinned inputs and ordered phases have fixture tests; output is explicitly test-only and runs no install |
| Backup SSH install, status and rollback | Stock-bootstrap subcommand and installed unit | Fake-root tested; installed unit live; clean-stock deployment not replayed |
| Fresh primary SSH install | Verified offline input package, inspection-only audit and isolated host modules | Host-tested fake-root network-config merge/rollback and pinned firewall preflight/guarded rollback now exist. They are not wired into a live installer; target apply, stock provenance and independent access remain open |
| SCOURGE bootstrap staging | Pinned target-side staging transaction with preimages and rollback | Twenty fake-root tests passed; live clean-stock replay not repeated |
| Wired recovery receipt | Host receipt producer | Pinned and host tested; requires privately supplied package and key material |
| Station install, status and rollback | Station package installer | Module tested; activation is manual; credentials remain private input |
| Australian payload prepare, verify and activate | Strict slot transaction plus bootstrap wrapper | Both strict paths are fake-root tested; live strict replay is gated on peak space |
| Australian persistence install, status and rollback | Persistence installer | Fake-root tested; live install has a private receipt |
| Tweaks, Battery and layout display modules | Plan, apply and rollback scripts | Tested and used live |
| Wi-Fi display controls | Plan and install script | Earlier version tested and used live; new manifest-backed status and rollback passed 26 host tests, but only work for new snapshots |
| HomeScreen reload | Application launcher workflow | Manual coordinator step |
| Remote client verification | Service, process, status reader and remote command | Read-only checks exist; remote command is live proven |
| Remote client recovery preflight | Host-only archive and identity planner | The retained archive passed a selected-runtime rehearsal with synthetic identity; two exact relative runtime aliases are planned; live free space is measured but required preimage, staging and identity capacity remains unresolved; no restore or enrollment |
| Remote client enrollment and static restore | No qualified installer | Blocked on live restore and private identity qualification |
| Aggregate postboot acceptance | Postboot acceptance launcher | Not installed or run for this profile; the older USB/MOF gate input is absent |
| Current-state postboot check | Bounded read-only checker | Seven fixture tests passed and the current boot passed live through the existing remote command path; checks state without replacing the historical aggregate gate |

## Australian (AU) zero-prune guard

The strict Australian transaction is required for forward replay. Before
remounting or changing the navigation slot, it refuses a nonempty regional
deletion plan. The stock-bootstrap wrapper selects this strict transaction and
passes the strict flag during prepare; direct transaction use must pass the
same flag.

The live installation predates the strict guard. It used an older transaction
copy, recorded an empty prune plan and reported positive space. It is therefore
live evidence for the payload and persistence path, not evidence that the
strict guard fired on hardware. During that run a temporary extraction briefly
exhausted the tool's 64 MiB reserve, so a reported zero shortfall alone does
not prove enough peak headroom.

A positive shortfall is a stop condition. Add capacity or additional external
space; do not clear it by deleting regional data. The EUR regional container
required by the stock initial launch must also remain: removing it caused a
recorded first-boot failure, and recovery relied on the retained stock slot.
The guard's diagnostic state is written outside the navigation target on the
external state volume.

The strict guard has host and fake-root tests. A live strict-mode replay with
adequate peak-space headroom remains open.

## Preservation of ports 22 and 2222

- Install or repair backup SSH on port 2222 before radio, navigation or display
  work. The installer requires the primary owner-authenticated route on port
  22 to be healthy, preserves it and starts only the backup unit.
- Accept the backup installation only when it reports active and enabled with
  a healthy primary port. Keep its private preimages if it asks for recovery.
- After each radio, navigation or display step, and after every controlled
  reboot, both ports must accept the owner key and return root.
- If port 22 starts rejecting, use port 2222, verify the installed helper
  version and repair the primary route. Restarting the primary authentication
  service is not a recovery action.
- A truly stock unit that lacks the primary route has no qualified project
  path to port 22 yet. The backup listener is not a substitute for installing
  the primary route.

## Remaining blockers

- Connect agent 0.76.18 is installed and live-loaded on the physical head unit
  under a launcher that disables its local live-control listener. It now
  reports successful status delivery to a managed relay on the M1. The
  launcher reapplies two narrow owner USB firewall rules on service start.
  Cold-boot persistence, Connect UI and vehicle-control behavior remain open.
  The private handoff record holds exact artifact, rollback and target receipts.
- No fresh-stock-to-current end-to-end replay.
- A verified non-secret primary SSH input package and inspection-only target
  audit exist, but no qualified installer or rollback exists for a unit without
  owner authentication. A read-only check of the pre-flash image found that
  its network configuration was already modified, so exact stock bytes and
  reversible firewall handling remain unproven.
- Isolated host tests now cover a reversible network-config merge and a
  guarded owner-firewall rollback contract. Their target integration and
  disposable-unit qualification remain open; the installer still refuses
  mutation.
- A read-only survey found a similarly named rootfs image on the firmware
  staging device. A pinned streaming member check identified it as a modified
  staged output, not the original stock input. The exact stock network file
  is still required.
- Clean-stock backup SSH and Wi-Fi station phases need a sacrificial live
  qualification.
- The strict Australian guard needs a live replay with adequate peak-space
  headroom.
- The country-5 launch check and HomeScreen reload are coordinator actions,
  not standalone packaged commands.
- The working live Wi-Fi display backups predate the new rollback manifest.
  They are deliberately refused by the new command; live qualification of
  that command remains open.
- Remote client enrollment and static restore have not been replayed.
- A read-only live capacity probe found insufficient free space for full
  static remote-client restore and full-tree local preimages. A narrower
  transaction needs exact parity, preimage and reserve accounting before use.
- The aggregate postboot acceptance receipt is absent because of the older
  USB/MOF gate.
- The offline eMMC clone is a feasibility plan only.
- The exact root-image delta, active-root provenance and Australian
  Settings/Home presentation remain open.

## Offline restoration limit

The retained recovery set is file-level, not a block image. It is not atomic
across filesystems, omits the inactive navigation slot, and cannot restore the
partition table, eMMC boot areas or RPMB. It can recover damaged files when the
device still boots and the wired route is available. It cannot rebuild the
unit from scratch or prove an exact partition-level restore.

An offline eMMC clone remains pending external media and a qualified rescue
environment.

## Test evidence

Live evidence comes from controlled boots and postboot checks of the services,
processes, ports, navigation slot and display files. The private repository
retains the boot records, receipts and snapshots.

Host evidence comes from the installer test harness: fake-root tests cover
backup SSH installation, the strict Australian transaction and wrapper,
Australian persistence, and the display modules. A host link checker validates
documentation references.

A separate current-state checker passed live on the working unit. It confirmed
read-only root, SCOURGE completion, Wi-Fi association and address, one Home
and Australian navigation process, both wired SSH listeners, and the running
remote-client service. It does not test a new enrollment, SSH authentication,
the physical display or the historical USB/MOF aggregate gate.

A later review of seven retained postboot screenshots found that Home and the
advanced grid render, while Battery, Wi-Fi and Tweaks have specific clipped
text or a missing icon glyph. There is no retained postboot AppNavi/Map or
Reboot-page screenshot. The saved views and owner navigation checks do not
establish that every app or every control was tested.

Two newer host-only planners cover the full-state input/phase order and the
remote client's selected-runtime archive recovery. Their current focused
suites passed 35 tests in total. The archive planner inspected the retained
backup with a synthetic identity fixture and plans two exact relative runtime
aliases; its output is marked rehearsal-only and reports three unmeasured
capacity gates for preimages, root payload and identity. A separate SCOURGE
bootstrap staging transaction passed 20 fake-root tests. Neither planner
executes an installation, supplies a real enrolled identity, or
qualifies a restored client on the unit.

A subsequent read-only capacity check measured the live root and writable
state filesystems. Full static remote-client restoration and full-tree local
preimages exceed available space. No restore was attempted.

A new host-tested TE2 reader can stream one selected rootfs member and report
its metadata without staging the decrypted archive. Its first read-only use
confirmed that the available staged firmware image contains modified network
configuration. It does not qualify the stock installer.

The public tree is also checked by its own documentation and privacy harness.
Those checks reject live secrets and private key containers, and they report
identifiers without printing matched values. They do not replace a live replay
of the gated steps.

Not yet covered by any live test: a clean-stock replay, a strict Australian
replay, remote client restore, and the offline clone.

## Sanitization boundary

This page intentionally omits the access point name and passphrase, root keys,
device identifiers and runtime state, private absolute paths, OEM package
contents, artifact and recovery hashes, and implementation details that could
assist an intrusion. Evidence is summarized at component level.
