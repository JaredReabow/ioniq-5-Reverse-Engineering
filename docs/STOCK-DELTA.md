# Gen5W bench-unit changes from stock

Status: observed on a privately owned EU 260128 Standard Gen5W bench unit in
December 2026. This is a sanitized component inventory. It does not publish
operator credentials, network identifiers, raw device images, vendor payloads
or private recovery manifests. The privately retained repository holds the
exact install receipts, pins, preimages and rollback procedures.

## Connect stock door queue route — 2026-12-13

The Connect 0.76.27 agent is installed as a writable-data-only release.
Its live Lock adapter now discovers the stock MOFManager process and its
existing receive queue dynamically, validates queue attributes, and sends
one stock-family `/rc/door/off` request. It does not create a queue or
retry an ambiguous send. The immutable Home/Connect page generation,
stock navigation binary, root filesystem and SSH configuration were not
changed by this agent update.

One live Lock request returned local queue acceptance on a same-boot
test. The stock status was already locked before and after it, so this
is not physical latch validation. Earlier Unlock/Lock queue trials
produced received CAN-status changes, but a camera lock indicator stayed
lit in a reported unlocked window. Mechanical movement remains open.
No fan-speed command was qualified. A 16-check same-boot stack test
passed after the update; cold-boot persistence of this combined release
is still untested.

A later controlled stock Unlock to Connect Lock pair gave matching
visible and software transitions: fresh stock lock status went
true → false → true while the camera's orange lock indicator went
lit → off → lit. This qualifies the visible indicator response through
the new Connect Lock route. The camera did not show the mechanical latch,
so physical latch movement remains a separate open check.

The installed 0.76.27 fan adapter returns `FAN_LIVE_UNSUPPORTED` without
dispatching a vehicle command. The Climate page currently renders a fan
level, but that is only a status/display baseline. No live fan-step
actuation is qualified.

## Attended CAN-path result — 2026-12-13

An owner-attended parked-vehicle test distinguished D-Bus delivery from
physical action. Two direct fan records returned from the MICOM D-Bus method
but did not change the displayed level from 4. Two exact stock-family Lock
HIGH/release pairs, sent from fresh reported unlocked states, also returned
from D-Bus but neither moved the locks nor changed fresh stock status. The
owner's normal lock control subsequently changed the reported state to
locked; the normal fan-up control changed displayed level 7→8. A bounded
20-second passive monitor saw no methods or signals on the filtered MICOM
CAN D-Bus interface during that fan press.

Costantino et al. describe Gen5W_L applications using D-Bus, `TmsRemoteApp`
constructing 11-byte CAN records, and `com.lge.car.micom.can.SetCANMicomRecv`
as a path to the multimedia CAN network. Their example unit is an IONIQ
Electric, so its frame examples do not qualify IONIQ 5 commands. The
attended results show that a D-Bus method return does not prove downstream
MICOM, gateway, or actuator acceptance. A genuine stock remote transaction
or the actual local HVAC panel route remains to be captured before the
Connect vehicle controls can be called physically working.

Source: https://d-nb.info/1336067063/34, section 11.1.

## How to read this inventory

“Boot verified” means the component worked after a distinct controlled boot.
“Installed” means files or a service were present, without a fresh feature
test. “Recorded earlier” means an older receipt exists but this audit did not
requalify it. A stock-versus-current **byte comparison of the full root image
has not been completed**. The device's firmware version text still identifies
the EU 260128 build; unchanged text does not prove unchanged binaries.

| Area | Stock baseline or prior state | Current project change | Evidence level |
| --- | --- | --- | --- |
| Root slot | Earlier physical preimage used the other A/B root slot, read-only. | A later firmware update selected the alternate root slot, also read-only. File-level lineage remains unproved. | Live mount and dated preimage; exact image delta unknown. |
| Navigation | EU AppNavi in the previously active navigation slot. | Official Australian navigation files were prepared on the inactive slot, with the stock slot retained. The active navigation pointer now selects the AU slot, and a boot timer performs a bounded country-12 handover. | Boot verified: one AU AppNavi process and open Australian map assets. |
| SCOURGE foundation | No SCOURGE post-Stage-1 state in the stock baseline. | SCOURGE 1.1.9 records six project stages: Battery, Wi-Fi, Tweaks, button gate, AppLauncher gate and DMClient gate. Versioned preimages and repair receipts are retained privately. | Boot verified six-stage completion; individual controls require separate checks. |
| Battery | Vendor HomeScreen and battery behaviour. | Battery daemon plus a scoped repair of its page, tile, switch, icons and a combined HomeScreen menu after the firmware flash. | Listener, file markers, one relaunched HomeScreen process and read-only root verified; the owner completed both preboot and postboot visual passes. Heater behaviour remains separately unqualified. |
| Tweaks | Vendor HomeScreen without SCOURGE Tweaks/Reboot pages. | Tweaks daemon, configuration and display payload. The daemon survived the later flash. A scoped repair restored the missing display files and relaunched HomeScreen; Tweaks layout is 1.3.0. | After controlled reboot, the owner opened the tile from the app grid with one safe tap, confirmed the lower layout and status were legible, and returned through Close/Home. |
| Wi-Fi | Vendor Wi-Fi components. | An independent station, DHCP process and reconnect observer own the radio. The earlier SCOURGE Wi-Fi daemon remains installed but is disabled so only one supplicant owns the interface. Display 1.0.6 is a bounded adapter-only source over the station; it exposes status and safe reconnect without changing radio ownership. | Association, address, DNS and public reachability boot verified. Adapter health, live status and connected-state no-op reconnect passed. The owner completed preboot and postboot visual passes. |
| Local recovery SSH | Stock system did not supply the project's recovery services. | Project-owned wired link and key-only root SSH, with a separate alternate listener and narrow firewall admission. The alternate boot unit depends on the primary auth service, its port-22 listener and the USB interface being ready during one short startup window; it is not independent reboot recovery. | Both listeners have authenticated as root after an earlier distinct boot and again on the current boot. Their shared boot prerequisites remain a recovery limit. |
| Remote command relay | No project Global SSH service in the stock baseline. | An enrolled Node client with a service-local working-directory correction. A private static recovery copy preserves its installed files and service metadata. | Global SSH is active; remote command execution returned root after the same boot and after the display repairs. Enrolled identity state is separate from the static copy. |
| AU Settings/Home region | EU presentation remains the known baseline. | A separate AU region-presentation package has been recovered but was not qualified as installed by the navigation result. | Open; do not infer AU Settings/Home from AU maps. |
| Connected services | Vendor oFono and MOF components. | Earlier Wi-Fi uplink, eligibility and egress experiments have private receipts and rollback data. | Services were active; end-to-end Hyundai service access was not requalified. |
| Connect UI agent | No equivalent project agent in stock. | Project agent 0.76.26-r1 is installed with a loopback-only controls listener and an M1 relay. The immutable `20261213-r5` Connect page 0.76.25, tile and icon are mounted through the reversible Home QML overlay. A boot-restore service and version-pinned agent launcher use writable project data while root remains read-only. The prior r4 generation and previous agent release are retained for rollback. | The corrected r5 page and restored Home were captured from the physical compositor before the agent-only upgrade; AppNavi kept its PID, root remained read-only, and both wired SSH routes still authenticated. Read-only checker 1.4.8 passed all 16 software checks after the upgrade. The stock lock-state reader published a fresh `locked` value through the relay. Door Lock and charge-port actions have installed dispatch paths, but no reported actuator transition is confirmed. Cabin-fan live dispatch is disabled. Distinct-boot restoration after r5 and post-upgrade physical interaction are unverified. |

The root and both navigation slots were read-only at the end of the observed
boot. The root remains read-only (RO). Project services retain their state on
writable data partitions; a
separate offline backup retains the AU source image. The active navigation
slot, radio ownership and recovery listeners were verified without removing
the stock navigation slot or the primary recovery connection.
After a later controlled reboot, the restored Wi-Fi display adapter, Tweaks,
one HomeScreen process, AU country-12 navigation, station Wi-Fi, both wired
root SSH listeners and the remote command relay returned. Root remained
read-only. The owner later completed a visual pass of the Wi-Fi page; the
post-final reboot remains open as described below.
On that boot, a later display-only transaction restored the missing Battery
surface and changed the Wi-Fi page to show only implemented controls. A scoped
HomeScreen relaunch succeeded; the radio, read-only root, AU country-12
navigation and both wired and remote recovery paths remained healthy. The owner
completed a final preboot visual pass of Battery, Wi-Fi, Tweaks and Home. The
later controlled reboot restored those surfaces and services; postboot visual
acceptance passed for Battery, Wi-Fi and Tweaks. The
private repository records recovery snapshots and
rollback documentation, plus complete HomeScreen/AppNavi and static
remote-client recovery copies; raw archives remain outside this public tree.
After the next controlled reboot, the SCOURGE bootstrap, Home, AU country-12
navigation, Wi-Fi station, owner root SSH and Global SSH Connect Node relay
all returned. The primary and backup owner SSH listeners were active on their
standard and alternate ports (22 and 2222). Root remained read-only. The owner
visually passed the Battery and Wi-Fi pages after reboot, with the displayed
key masked. The Tweaks page was then opened from the app grid with one safe tap;
its lower layout and status were legible, and Close/Home returned normally.
This completes postboot visual verification of the SCOURGE display controls.
The earlier navigation issue that delayed this check is retained as history.
The existing working Global SSH service was
left in place without reinstalling it, and a legacy package was left untouched.
The aggregate receipt for the older USB/MOF gate remains open. A full offline
eMMC clone is pending external media and a rescue environment.

## Reproduction and evidence limits

The private runbooks identify the exact OEM AU package members, hashes,
transaction state, installer versions, service units and rollback preimages.
Those inputs are deliberately absent here. A fresh installation must use
its own authorized OEM package and independently verify all prerequisites;
the public repository is not a firmware image or a one-command installer.
The component-level replay status, including what is proven live, what is
automated and host-tested, and what remains gated, is in
[`REPLAY-AUTOMATION-STATUS.md`](REPLAY-AUTOMATION-STATUS.md).
The private source now includes bounded POSIX-shell phases for alternate SSH,
Wi-Fi station package preparation and AU navigation. A truly stock unit still
needs a qualified primary owner-SSH installation and externally supplied
packages and identity; the source does not claim a full stock bootstrap.

The current inventory is complete for the **known intentional project
components above**. It is not an exhaustive attribution of every vendor data
file or every root-image byte. In particular, active-root provenance, a full
recursive data-partition comparison, AU Settings/Home presentation, a
separate-device Wi-Fi SSH login and long-duration connection behaviour remain
open. Later firmware flashes can replace display QML while leaving stage
receipts and daemons in place; display presence must be checked separately.
The restored Wi-Fi page uses the adapter-only Display 1.0.6 source over the
existing station. Radio off, disconnect, CarPlay AP and SSH configuration
actions are refused by this bounded adapter to preserve recovery access.
The Connect boot service was installed and started live on the observed boot
only. Its read-only generation mount, normal Home capture and surviving AU
AppNavi process were checked on that boot; restoration after a cold boot is
still unqualified. Boot-generation mounts require a generation-specific
identity check before cleanup, followed by reverse unmount of only the mounts
created for that boot generation. The older mutable-overlay rollback cannot
remove these mounts. The private read-only state checker 1.2.1 now verifies
the current-boot generation receipt, PID 1 mount ownership, pinned launcher
and loopback-only controls listener. Its 49 fixture tests passed, and the
exact revision passed all 15 checks on the observed head-unit boot in 2.6
seconds without changing the unit. This is a service and filesystem check;
physical Connect page/controls, live actuation and distinct-boot restoration
remain unqualified.

A later bounded read-only check on the same boot reached a public IP over
Wi-Fi and resolved a public hostname. AppNavi still ran in country 12 and
held Australian map and search files open. These files are open descriptors,
so a process memory-map search is not a valid rejection test for this build.
The proven remote screenshot tool captures the current compositor frame but
does not navigate to the Connect page. No remote input method has been
qualified on the physical unit. The first Connect cold-boot test remains open
until someone can observe the display and assist with recovery if required.

A separate guarded Connect boot-generation disable helper 1.3.1 was added
to the private recovery tooling. Its 58 fake-root tests passed. The script
was staged on the unit's writable data partition and its read-only plan
proved both current QML mounts belong to the recorded immutable generation.
The plan wrote nothing. The disable action was not run, and the installed
boot service, read-only root and running Home/AppNavi processes were left in
place. This adds a qualified recovery preflight; it does not qualify a cold
boot or the physical Connect page.

A read-only remote-input audit found no virtual touch device or loaded Weston
test-input plugin on this unit. Home exports front-panel key methods over
D-Bus, but their mapping to Connect was not verified and no key was sent.
The live patched Home QML contains the Connect tile; a stock QML fixture used
for patching is only its preimage. The screenshot path can capture the page
after someone opens it, but it cannot navigate there. Physical Connect
verification therefore remains open.

One bounded Home-key D-Bus trial returned a method reply but did not change
the visible idle dashboard into the menu grid. Pre- and post-captures were
retained privately. Home and AppNavi stayed running, root remained read-only,
and no other key or vehicle command was sent. This does not establish a
remote navigation path to the Connect tile.

The current Connect 0.76.18 process has a loopback control listener and the
mounted 0.76.17 page contains a live door branch. The capability catalogue
marks door lock/unlock as installed for live use, while the other 30 actions
remain disabled for live use. Stock-derived door status currently reports an
unknown state, and no vehicle transition has been confirmed. Status telemetry
and simulation therefore must not be presented as proof of live control.

Connect's live door precondition requests fresh stock TMS status separately
from the passive SCOURGE battery snapshot. The TMS request and response are
D-Bus signals; current read-only inspection found no already published,
timestamped lock Boolean. The passive `door_known=false` does not by itself
prove that an on-demand live request will fail. A status-only probe exists in
source but was not installed on the unit during this audit.

One guarded status-only TMS signal produced a new completed telematics
publication with a lock Boolean. It also showed active ignition fields, so
the live door-control interlocks would not permit an action in that state.
No vehicle-control command was sent. The agent's full mailbox match and any
physical lock transition remain unverified.

The Connect provenance endpoint returned no HTTP bytes although its agent
stayed running and the capability endpoint responded. A source audit found
that missing named Qt shared memory can make that route scan millions of SysV
IDs. The named mailbox file is absent on this boot. This is a plausible
resource hazard, not a confirmed diagnosis of the compiled binary; further
live endpoint probes were stopped pending a bounded lookup implementation.

A host-only bounded DLT parser was added to the private integration tooling.
Its real stock archive produced a completed marker sequence but only a
partial status: the capped builder record omitted an ignition field. The
tool returns a distinct nonzero code and `complete:false`, so that result
cannot qualify a live vehicle action. The archive itself remains private.

On a later physical check, the owner opened Connect, Wi-Fi and Battery after
cycling car power. Before that cycle the tiles animated without opening;
Tweaks did open. Wi-Fi opens but has no tap beep. Connect rendered with agent
and relay online. Map and Home both appeared normally, and a compositor
capture showed the standard Home dashboard. The head-unit boot identity did
not change, so this is physical current-boot evidence, not a cold-boot test.

Four owner-initiated door-control attempts were recorded as failed with
`DOOR_PRECONDITION_UNAVAILABLE`. The owner saw no lock change from Connect
and manually operated the doors separately. The current live adapter requires
complete recent stock door and ignition status before it sends a command;
that requirement prevented a functional vehicle-control test. The owner has
subsequently requested on-demand controls without those gates. No revised
adapter or live vehicle transition was qualified in this check. The combined
device acceptance script still passed all 15 checks afterward, with root
read-only and both SSH listeners reachable. Screen images and the command
journal are retained in private recovery storage.

The later Connect 0.76.20 agent adds bounded SysV status lookup, on-demand
Lock, and relative climate fan-up/down commands. Its live allowlist omits
Unlock. The version-pinned safe launcher was installed while preserving the
older release and rollback receipt; Connect returned online status and its
local capabilities endpoint listed the three actions. One fan-up, one
fan-down, and one Lock request completed in its durable journal. A fresh
stock TMS status read after Lock reported the doors locked. The journal proves
MICOM dispatch, while neither a physical lock transition nor cabin fan-speed
change was independently observed. No Unlock request was sent.

The mounted Connect page is still the earlier 0.76.17 generation. The new
controls need a complete immutable HomeScreen generation switch before they
can be used from the display. A 0.76.20-aware current-state checker passed
all 15 checks on this boot: read-only root, SCOURGE, Wi-Fi, Home, country-12
AppNavi, both SSH listeners, Global SSH, Connect status, UI mounts, and
launcher pins. This does not establish distinct-boot restoration or physical
fan response. Detailed commands, hashes, receipts, and recovery copies are
kept in the private repository and private transfer storage.

A later display trial mounted the new Connect page in an immutable r2
generation. Home reloaded into a black compositor frame because two invalid
Qt 5.4 separators had been reintroduced between animation child objects.
The guarded transaction restored the exact r1 generation and original boot
helper; Home was visibly normal again and all 15 checks passed. The corrected
page is versioned 0.76.21 and has a regression test for that syntax. A new
r3 generation was derived directly from r1, preserving r2 as failed-trial
evidence. After the r3 switch and Home reload, a fresh compositor capture
showed the normal dashboard. The r3-aware checker passed all 15 live checks,
including read-only root, Wi-Fi, SCOURGE, country-12 AppNavi, both SSH
listeners, Global SSH, Connect 0.76.20 agent and the r3 UI mounts. The owner
was away, so the Connect page's physical buttons and cabin fan response
remain unobserved. A distinct-boot restoration check remains open.

A later temporary, single-file QML trial attempted to open Connect remotely
while the owner was away. Two compositor captures remained on the normal
Home dashboard. The trial mount was removed and Home was reloaded to the
same r3 file; a fresh screenshot showed Home and the combined 15-check
acceptance passed again. This trial did not verify the Connect page or
physical button behavior.

A follow-up bounded trial selected the Advanced Home app grid through a
temporary one-file QML mount; two compositor captures showed the grid stayed
visible. A second temporary trial selected the next grid page and opened the
installed Connect page. Two captures showed Connect running with relay
online, vehicle status loaded, and the Lock row marked as a live journaled
control. No vehicle command was submitted by either trial. Both temporary
mounts were removed; the exact r3 Home file was restored and the normal
dashboard captured. The combined 15-check result passed again, including
AppNavi, Wi-Fi, SCOURGE, Global SSH, both SSH listeners, Connect and the
read-only root. On-screen button presses, physical fan response and a
distinct-boot restoration check remain open. Candidate files, receipts and
exact hashes are in the private recovery record.

The first controlled distinct boot restored the corrected Home generation,
country-12 AppNavi, Wi-Fi, SCOURGE, Global SSH and both wired SSH listeners.
The Connect agent's enabled service was skipped during startup. An initial
mount-timing hypothesis was later disproven by a second boot. The
M1 relay was still running. Starting only the Connect agent service after
boot restored its online state and all 15 combined checks passed. The
post-boot Home compositor capture was normal. Automatic Connect startup
required a service-ordering repair and another distinct-boot test.

A first repair added `RequiresMountsFor=/rw_data` to the Connect unit and
preserved a byte-for-byte backup. A second distinct boot still skipped the
agent. The boot log identified the actual cycle: Connect waited for the
battery daemon, the battery daemon waited for `multi-user.target`, and
Connect's enabled unit was itself ordered before that target. Systemd
deleted Connect's start job to break the cycle. A manual start restored
Connect online status; the other components and normal Home screen remained
available.

The corrected unit retains the `/rw_data` mount dependency and removes only
the unnecessary battery-daemon ordering edge. Its SHA-256 is
`3c786c110221a6732b542dc26d3bbbe05e136a6cadbb924e750a103fb63086d4`.
The transaction saved the prior unit and receipt separately, restored root
read-only, and left the running agent and both SSH routes untouched. A third
distinct boot started Connect automatically at about 2.9 seconds, with
`ConditionResult=yes` and the M1 relay online. The existing bounded AU
navigation handover briefly showed country 5 and then established country
12 without intervention. The full 15-check acceptance passed after handover:
Wi-Fi, SCOURGE, Home, AU AppNavi, root RO, SSH 22/2222, Global SSH and
Connect. A fresh compositor screenshot showed the normal Home dashboard.
The private receipt records exact commands, hashes, backup paths and captures.
Touch input for the Connect controls and physical fan response still need
an in-vehicle observation; no Unlock request was sent during the repair.
The two focused boot-order modules ran 22 tests (21 passed, one skipped
because its source archive was not mounted). In the broader repository
harness, the new Connect checks passed; nine older checks failed or timed out.
The Connect UI boot-restoration module passed all 58 tests when run alone;
its 60.163-second duration exceeded the broader harness's 60-second limit.

A bounded passive MICOM CAN observer was added to the private tooling and
qualified on the head unit with a 20-second idle capture. The observer has a
read-only plan, a strict signal filter, a size cap, and cleanup on timeout.
Its private receipt contained no matching fan signal at idle, and no vehicle
command was sent. This verifies the capture procedure, not fan actuation;
the fan response and current-page touchscreen controls remain open.

A narrow stock status probe was then built and independently reviewed. It
requests one fresh TMS publication, cross-checks the stock shared-memory
mailbox, and prints only the lock Boolean and freshness metadata. Two reads
before a bounded fan test and one afterward all returned fresh, complete
`doorLock=true`. One relative fan-up and one fan-down request returned
`state=completed` and `command_dispatched=true`; a simultaneous 20-second
passive capture saw no matching signal on the selected MICOM CAN member.
The full head-unit acceptance still passed afterward. These results prove
command dispatch and the locked state after the attempt, while cabin fan
movement and current-page touchscreen operation remain unverified.

A later bounded interface-wide signal capture was run once at idle and once
around another Fan Up/Down pair. Both 20-second windows captured zero MICOM
interface signals, while the two requests again reported live dispatch.
A fresh stock read before and after the pair reported locked. The filter
does not observe the MICOM method call itself, and no stock fan-level getter
is available, so the cabin response remains unverified. The private raw
receipts were hash-checked and backed up off the unit before temporary files
were removed. A source audit found three visible Connect actions with live
dispatch paths and 30 still using simulation-only responses.

## Gen5W stock-control evidence

- **Charge flap:** the shipped SCOURGE charge-port path uses an 11-byte
  `0x04a2` MICOM frame through system D-Bus `SetCANMicomRecv`, with the action
  at array index 6. The later 0.76.22 live requests completed and advanced the
  daemon's send counter, but physical flap position was not observed. The
  final Close was reported as `door_source=command`: the daemon was tracking
  the commanded target, not a sensor result. Repeating Close after that target
  was already commanded closed did not advance the MICOM counter.
  `door_source=can` would denote a fresh charge-flap CAN `0x3AA` reading;
  no such sample was captured for these transitions.
- **Cabin doors:** an offline trace of the exact live stock `TmsRemoteApp`
  established a state-gated 3GEN producer. It selects among `0x0078`,
  `0x003D`, and `0x04a2` record families using a live state enum, then holds
  HIGH for 300 ms before releasing. The `0x04a2` branch uses action index 9;
  charge flap uses index 6 on that same ID. Direct 200/300 ms tests sent only
  the `0x04a2` branch and produced no fresh reported unlock transition. A
  completed command or successful D-Bus send is dispatch evidence, not sensor-confirmed
  actuation.
  A later passive 20-second system-bus capture of
  `com.lge.car.micom.can` recorded no interface signals while the parked
  unit idled. It sent no vehicle command, and the live state enum was still
  not observed.
  A follow-up trace of the exact MICOM receiver found an executable-name
  allowlist reached through the D-Bus sender PID and `/proc/<pid>/exe`.
  `CANService` and `TmsRemoteApp` are listed; generic `dbus-send` is not.
  The Connect door adapter uses the latter, whereas the direct test used a
  `CANService` copy. The exact per-method linkage of this receiver guard
  remains unproven. A release-only 0x04A2 frame through each executable
  returned the same D-Bus method reply and exit 0, without a lock/unlock
  pulse or vehicle transition. Thus a generic-sender block at
  `SetCANMicomRecv` has not been demonstrated. A subsequent fresh stock
  status still reported locked.
  The installed `CANService` copy is byte-identical to stock `dbus-send`
  (SHA-256 `a7f3eb2b5cde36105b00b4237a5a138824c24c201bea2ab2fedc86a54d1fbebb`);
  the executable basename differs. Offline stock analysis found
  `RemoteDoorLockUnlockService` state at singleton offset `0x9bc`, a getter
  at `0x147ed0`, and its runtime setter at `0x147df0`. The prior direct
  test used only the 0x04A2 frame family; stock selection among 0x0078,
  0x003D and 0x04A2 depends on this internal state. A
  `notifyTmsState(appid, data)` signal exists, but its mapping to this state
  has not been established. The stock `doorLock` Boolean is a derived lock
  state, not the internal operation-state enum.
  A further offline stock trace identified the `/g2/rdo/door/on` and
  `/g2/rdo/door/off` dispatcher URIs with clients 0x259 and 0x25a. It also
  confirmed that stock chooses a MICOM record family from that operation
  state and holds a Lock pulse for 300 ms; the installed Connect adapter
  uses only the 0x04A2 family and a 200 ms hold. Connect source 0.76.24
  corrected the URI in its **unsent** MOF candidate and passed the host Go,
  vet and UI tests. The head unit still runs 0.76.23-r1. No complete stock
  request or vehicle transition was captured, so this source correction
  does not qualify live door operation.
  A follow-up offline trace found that stock MOFManager builds its door
  request from an incoming MQTT message. Its 0x430-byte queue frame has type
  0x11, the URI-selected client, sequence zero and status 0xc8; its JSON uses
  `PID`, lowercase `tid` and `uri`. The unsent 0.76.24 candidate still uses
  different fields and is not byte-compatible with this producer. Optional
  properties, receiver gates and physical actuation remain unresolved.
- **Front fan:** the 0.76.20 and 0.76.22 actions completed live dispatch
  without a measured fan-level change; bounded captures saw no matching MICOM
  signal and no stock fan-level getter was identified. The historical
  0.76.20/0.76.22 adapter sent a 10-byte array plus two `int32` arguments
  (`ayii`) to `SetCANMicomRecv`, but that method is declared `(ay)`. The
  0.76.23-r1 live fan adapter refuses the action before any sender call.
  No proven stock front-fan payload bytes have been established, so none are
  presented here.
  The exact `micommanager_userspace` XML and dispatch expose
  `/Ihu com.lge.car.micom.ihu.SetHWFanControl(ay)`, but that method is
  grouped with head-unit LCD, microphone, camera and Bluetooth hardware
  controls. It may operate the head-unit cooling fan rather than cabin HVAC;
  its caller payload and physical effect remain unverified.
  The stock `TmsRemoteApp` instead carries the cabin blower's absolute
  `airCtrl` level in a full `/evc/startFATC` remote-climate request (0x430-byte
  MOF inline frame, discriminator `0x11`, destination `0x26b`). It sends a
  TMU11 `03 9B 08` climate signal and observes feedback at CAN `0x56A`
  `CF_Fatc_FrontBlrStep`. Full payload and a fan-only ignition-on route remain
  unrecovered; this request was not sent during qualification.
  Stock `TmsRemoteApp` decodes `CF_Fatc_FrontBlrStep` from CAN `0x56A`
  data byte 3's high nibble. A follow-up offline trace confirmed the parser
  stores `body.airCtrl` but did not recover its downstream vehicle encoding
  or prove that `NotifyCANTPRECVMsg(ay)` carries the 0x56A feedback frame.
  A passive capture during a manual stock fan change would test that
  readback path. On the qualified boot, read-only inspection
  found `can0`, `can1`, and `can2` all `DOWN/STOPPED`; no live `0x56A`
  transition was captured, and no interface was brought up for this test.

The local source daemon is the x86-64 `micommanager_userspace` ELF, SHA-256
`e5f040ffc41cc980d49ab4dd607f1ba763e1b57ee7b6d612289b8907bd6d7949`.
Its D-Bus XML declares `SetCANMicomRecv(ay)` and
`SetCANFixedMicomRecv(ayiii)`. These signatures identify the transport
interface; they do not establish that any control payload was accepted by
MICOM or physically actuated the named subsystem.
The same `SetCANMicomRecv(ay)` signature was confirmed read-only through the
live target's D-Bus Introspect reply on 2026-12-13. A separate
[Connect control-path audit](https://github.com/JaredReabow/gen5w-connect/blob/codex/connect-control-source-audit-20261213/docs/CONTROL_PATH_AUDIT_20261213.md)
traces the local HTTP, journal, adapter and sender boundaries; it found no
post-dispatch door-state check and no live fan I/O.

The later Connect agent 0.76.23-r1 was installed with a version-pinned
service-only transaction. Its capability response marks both cabin-fan
actions `live_available=false`, and a direct live fan request returned HTTP
400 before dispatch. Charge-port and cabin Lock still advertise installed
dispatch paths, with physical transitions unverified. Home, AU AppNavi,
WiFi, Global SSH and wired SSH remained running after the agent restart;
the read-only root and immutable r4 UI pointer were unchanged.

A later reboot preflight authenticated the current wired ports 22 and 2222,
confirmed Global SSH root execution, root read-only, and passed the 1.4.6
current-state checker 16/16. An offline review found port 2222's boot unit
requires the primary port and USB interface to be ready during its single
20-second window; it has no automatic retry. The 0.76.23-r1 archive also
contains an older service unit with a battery-daemon ordering cycle, but its
service-only installer did not install that member. The live unit retains the
corrected boot-order hash. The archive builder now refuses the stale member
by default and requires an explicit flag for byte-identical historical
reproduction. The installed archive and rollback receipt were not changed.
The post-0.76.23 distinct reboot was held for attended recovery rather than
counting two working listeners as independent recovery routes.
A source-only alternate SSH v1.1.5 candidate removes the primary-auth boot
dependency by using the already installed alternate script's own account
namespace. It waits for the USB address, ext4 writable data mount and owner
firewall chains, checks the pinned Dropbear binary and host key, and refuses
a listener owned by another service. An independent review found that the
first candidate's stop hook could remove firewall rules used by the current
backup listener. Version 1.1.3 removes that hook and keeps the two narrow
shared TCP/2222 rules. Version 1.1.4 also accepts the installed absolute
enablement-link target, which a read-only 1.1.3 plan had correctly refused.
Its reversible installer changes the next-boot unit
files and enablement links without starting or stopping either listener. It
also restores saved preimages from a pending receipt after partial publish.
A guarded runner limits the PID 1 root RW window and verifies RO restoration
after install or rollback; SIGKILL and power loss still require attended
recovery. A replay audit found that version 1.1.4 could pass its plan without
checking three inputs needed by the next boot. It was not installed. Version
1.1.5 validates the pinned fallback script, M1 public key and station BusyBox
before install; rollback remains available if those inputs later disappear.
Forty-four fake-root module tests and five deterministic four-member USTAR+gzip
packager tests passed. The 1.1.5 archive was transferred into writable-data
staging with all four target hashes matching its source pins. Its read-only
plan checked the three live dependencies and returned `PLAN=READY`, with no
root remount, live service action or change to the current listener. It has
not been installed or tested across a head-unit boot, so the current port-2222
recovery limit and attended-reboot requirement remain unchanged.
On a later read-only check of the same boot, Global SSH Connect and both
wired SSH ports returned UID 0, `wlan0` was associated with `Juicy Interwebs`,
one internet ping succeeded, and HomeScreen, country-12 AppNavi and the
Connect agent were running with root still read-only. This was a process and
network check, not a new screen capture or post-reboot qualification.
The M1's broader private-repository suite ran on the prior 1.1.2 baseline:
2,927 tests with 5 failures,
36 errors and 196 skips. Visible blockers were unrelated toolchain, Python
3.9, missing firmware-fixture and prior pin/overlay issues; the broad suite
is therefore not recorded as passing.

The two stock telematics binaries needed for further cabin-door analysis
were then copied read-only from `/app/bin` to private M1 recovery storage;
their extracted hashes matched the head unit. Global SSH Connect briefly
returned relay HTTP 521 for the initial file listing, while the existing
wired SSH route worked. Global SSH Connect later reported online and again
completed a root command. Neither route was reconfigured.

A read-only check on the same boot confirmed the complete Wi-Fi lease
and route contract: `Juicy Interwebs`, WPA completed, a bound IPv4 `/24`
lease, completed key negotiation, the leased gateway as default route, and
the gateway plus `1.1.1.1` as resolvers. A single external ping and DNS
lookup succeeded. AU AppNavi remained at country 12 with 20 open Australian
map descriptors. Battery, Tweaks, Wi-Fi station/DHCP/events, and Global SSH
services were active; the backup SSH unit had succeeded and both wired SSH
listeners remained open. The SCOURGE six-stage service had completed
successfully in this boot. Its early-boot log uses a 1970 wall-clock time,
so the service's monotonic timestamps were used for boot attribution.

The future SCOURGE staging script now enforces the documented 15-minute
receipt age at its entry point and refuses a 901-second-old receipt before
writes; 33 focused tests pass. This source-only update did not change the
working head unit. The installed Connect 0.76.23-r1 capability response marks
relative fan up/down unavailable for live dispatch. Door Lock and charge-port
actions have installed dispatch paths, but physical transitions remain
unverified; other controls remain simulation-only. A prior version's
three-action catalogue is retained only as history, not current capability.

After staging the alternate SSH 1.1.4 source, the existing read-only
current-state checker 1.4.6 passed all 16 software checks on the same boot.
It found SCOURGE complete, Wi-Fi associated with an IP, one HomeScreen,
country-12 AppNavi, both wired listeners, Global SSH running, and the pinned
Connect agent, UI generation, mount ownership, listener and capability
catalogue. The check did not authenticate the wired listeners, display the
Connect page, actuate a vehicle control, or qualify a distinct boot.

A later one-shot visual trial on the same boot temporarily mounted an exact
QML candidate to open Connect, captured its 1920×720 page with agent running,
relay online and version 0.76.23, then removed that file mount and reloaded
the normal Home dashboard. AU AppNavi retained the same PID throughout.
Both wired ports still authenticated as root, root remained read-only, and
the current-state checker again passed 16/16 after restoration. No vehicle
command was sent in this trial. A fresh stock lock-status request reported
`doorLock=true`, so no lock command could demonstrate a transition from that
baseline. The current r4 page still has a misleading banner that mentions
live fan controls; source version 0.76.25 derives the banner from actual
capability flags, but that source change is not installed. A new immutable
generation is required; r4 remains pinned and untouched.

The corrected Connect page was subsequently installed as immutable generation
`20261213-r5`, derived from r4 with only `HomeScreen/ConnectPage.qml` changed.
The boot helper was repinned to the new page and HomeScreen tree. A new
restoration receipt was produced on the current boot, and HomeScreen was
reloaded. Two normal Home dashboard captures and an opened Connect-page
capture were inspected at 1920×720. The Connect banner now lists Lock doors,
Open charge port and Close charge port as installed live dispatch paths and
does not claim live fan control. The page reports agent 0.76.23 running and
relay online. The temporary page-opening QML bind was removed, Home was
reloaded again, AppNavi kept the same country-12 PID, root was read-only,
Wi-Fi remained associated, and both wired SSH ports and Global SSH returned
UID 0. The r4 generation and recovery bundle remain available. This is a
same-boot visual and service verification; cold-boot restoration, physical
button presses after this page update and vehicle hardware actuation remain
open.

Read-only review of retained stock binaries found an absolute climate-start
setting and a blower-level readback, but no verified relative fan-step
producer. The installed Connect fan adapter therefore remains simulation
only. The stock door unlock builder chooses among three frame families using
a live state value that has not been observed on this vehicle. Two earlier
direct attempts using one family returned from D-Bus without a change in
fresh lock status. The installed Connect UI still omits Unlock. These
controls require a passive stock-command capture and fresh vehicle-state
readback before a live implementation can be qualified.

A versioned read-only current-state checker was updated for r5 and passed 62
local fixture tests. Its exact transferred bytes then passed all 16 checks on
the running head unit: SCOURGE, Wi-Fi association and address, one HomeScreen,
country-12 AppNavi, both wired SSH listeners, Global SSH, the installed
Connect agent, immutable r5 mount ownership, restoration receipt and local
capability response. This is same-boot software acceptance. The alternate
SSH v1.1.5 boot package remains staged and plan-ready; the working v1.0.0
listener was left installed until an attended reboot can qualify its
replacement.

A bounded passive capture tool was extended to observe CAN interface method
calls and signals together for 20 seconds, with fixed output limits and
private checksummed receipts. Its 11 focused tests passed, and a read-only
plan on the head unit verified the required utilities and exact filters. No
monitor run or vehicle fan action occurred in this update. A captured call
will need matching fresh blower-level readback before it can support a live
fan-control implementation.

A later read-only query of the live battery daemon reported the charge-port
sensor as unknown (`door_known:false`, `door_state_name:"unknown"`). The
installed Connect charge-port paths can therefore be described as daemon
dispatch paths, not verified physical movement. A bounded source review
identified a fresh stock `doorLock` publication as the independent readback
for a future lock transition; the current Connect status feed does not yet
populate live lock or charge-port state. No vehicle-control command was sent
during this check. HomeScreen and country-12 AppNavi remained running, the
root stayed read only, and memory availability remained above 2 GB.

The Connect agent was later upgraded, on the same boot, to 0.76.26 through
an agent-only, reversible service transaction. The new source adds a bounded
read-only stock door-lock status adapter: an untimed mailbox value requires
recent timestamped corroboration, and failure leaves the state unknown.
The exact prior agent remains available for rollback. The service restarted
successfully and reported the new version and relay online; HomeScreen and
country-12 AppNavi kept their PIDs, Wi-Fi remained associated, root remained
read only, and both wired SSH ports still authenticated root. No UI files or
vehicle-control routes changed. A pinned read-only checker then passed all
16 same-boot software checks, including the exact agent receipt and r5 UI
mount. A physical lock transition, charge-door
movement, fan control and cold-boot restoration remain unqualified.

The new read-only lock-state path subsequently reached the M1 relay with a
fresh report stating `lock_state:"locked"`. This qualifies status publication
through the agent and relay, while a before/after physical lock transition
remains untested. The head unit's own runtime-status file contains agent and
relay health only; it does not carry the lock field.

A passive, receive-only SocketCAN probe for candidate blower frame `0x56A`
was built with a 20-second cap and a private, bounded output file. Its first
head-unit run received `network is down` from each of the three synthetic
CAN interfaces and produced zero frames. The interfaces were observed down;
none was brought up. This result cannot establish whether the frame is
forwarded, nor whether any fan command works. AppNavi and Home remained
running and root remained read only. The driver link-up behavior needs review
before another passive capture.

An offline review recovered the matching stock kernel and found that the
synthetic CAN interface's open/stop callbacks use generic local CAN state;
the SocketCAN transmit callback is a no-op. A single `can0` link-up attempt
without configured bitrate returned `Invalid argument` and left it DOWN.
No bitrate was set and no second capture or vehicle command ran. Home,
AppNavi, Connect and read-only root remained healthy. The blower readback
candidate therefore remains unqualified.

The head unit's Wi-Fi station also passed a bounded same-boot Internet
reachability check: its route selected the wireless interface, one public-IP
ICMP probe returned, DNS resolved a public hostname, and one outbound TCP
443 connection succeeded. No network setting changed. This is a short
connectivity result, not a long-duration or post-reboot qualification.

A small read-only stock door-state probe was then built and run once on the
same boot. It read the running vendor process's state selector without
pausing or writing to the process and reported enum 34, selecting the
`0x04A2` command family. The probe's static source, fixture tests and
version are retained privately; its target run exited successfully. The
project's earlier direct pulses in that family had returned transport
success but no fresh reported door-lock change. The new selector evidence
does not turn those attempts into verified actuation. The project therefore
left the live Unlock action unqualified and sent no new door command. The
vendor process, AppNavi and Home kept their PIDs, and root stayed read only.

An offline review of the retained vendor applications then found that the
earlier direct door pulse bypassed the stock remote-door service, its request
queue, status gate and response handling. A successful D-Bus send therefore
did not establish that the vehicle controller accepted the request. The queue
record layout was recovered, but no genuine door-specific request body was
available to verify its JSON. No further door command was sent. Live door
actuation remains unqualified pending an observed stock transaction and fresh
before/after status.

Further offline review found no exported stock door D-Bus shortcut: the
vendor remote app exposes only SMS-specific methods, while its door service
is entered from the request queue. For cabin fan speed, the only named fan
D-Bus method is grouped with head-unit board hardware and has no confirmed
cabin payload. The callable Home key method has no recovered fan-step code,
and the only candidate blower readback frame could not be received in the
initial passive run because all three synthetic CAN sockets returned
`network is down`. No fan or door command was sent in this review; both
physical controls remain unqualified.

A bounded search of retained small recovery files, project text evidence and
earlier D-Bus/DLT receipts found no genuine stock remote-door request body.
Large raw images were excluded. The available records therefore cannot
reconstruct the exact door JSON or prove a controller accepted it. The next
meaningful qualification requires one genuine stock request and fresh
before/after lock status; no live request was generated for this search.

The private replay tooling now has an explicit, opt-in Wi-Fi station
activation transaction. It records the stock and project radio owners'
systemd state, hands control to the project station in order, waits for the
intended association, then starts DHCP. Failure restores the recorded unit
state, and a failed read-only-root restoration reports recovery required.
Its fake-root tests passed. The current head unit was already connected, so
this new command was **not** run there; the historical manual handover remains
the live-qualified procedure. The station installer still does not start Wi-Fi
implicitly.

A read-only live introspection of the stock app manager's factory fan node
found one integer factory-enable method and no declared fan-level output or
property. The app-manager root listed six child nodes and no direct fan-level
interface. No method was invoked beyond introspection, and Home, AppNavi and
read-only root stayed unchanged. This does not qualify cabin blower control.

A bounded, source-only stock door-request capture design was added to the
private replay repository. It remains disabled for live attachment. The
target's strace 4.13 renders a complete 1072-byte synthetic `mq_timedsend`
buffer with `-y`, but prints only the numeric file descriptor and no path;
`-yy` hung on the synthetic Go fixture and was killed at a short bound. A
separate unique POSIX queue creation returned `EACCES` as root. The stock
MOFManager descriptor to its remote-control queue was identified read-only
under `/proc`, so a future passive trace can validate that descriptor before
matching a numeric argument. None of these tests attached to a stock process,
sent a vehicle command, or established door actuation. Home, AppNavi and the
read-only root mount remained stable.

After the synthetic probes and cleanup, the same-boot read-only 1.4.8
acceptance check passed all 16 software checks covering SCOURGE, Wi-Fi,
Home, country-12 AppNavi, both SSH listeners, Global SSH and the pinned
Connect agent/UI. This confirms the installed software state on that boot;
physical door and cabin fan actuation remains unverified.

Further offline MOFManager review places the remote-control queue write
inside its MQTT receive callback. Read-only live thread metadata showed
several indistinguishable network workers, so a single sender thread cannot
be selected from the retained evidence. Passive stock attachment stays
disabled until the sending thread and the target tracer are qualified; no
vehicle command was sent in this review.

The hash-matched stock ClimateWidget plugin and Home executable were copied
read-only for offline analysis. The plugin decodes climate record byte 2 as
front blower level 0–8 and binds it to the stock wind-step display. The
plugin emits only a status-refresh request. Home contains an internal
`setCanFrontBlowerUpDown(int)` sender with type `0x34`, ID `0x10`, and
direction values 1 or 2, but this build has no recovered caller or exposed
entry point for it. This establishes an independent display readback and a
candidate internal payload, not a usable or physically verified fan control.

A single bounded four-second status-refresh probe sent `AskClimateAWStatus`
successfully but observed no `com.lge.car.micom.can` read request. Its filtered
log contained only the monitor startup event; Home, AppNavi and read-only
root passed the postcheck. This does not establish whether Home received the
signal. It gives no fan actuation or level transition evidence. The private
source probe was revised to remove its temporary FIFO on every exit and
passed 16 fake-root tests. The target script was removed; the private
receipt was retained for recovery. The local repository's full suite had
52 passes, 3 informational results and 9 failures outside this probe.

Further offline work traced the refresh signal to a 500 ms Home timer and a
one-shot latch. The signal restarts the timer but does not arm that latch;
the timer can therefore return without requesting CAN data. The live latch
value and Home's receipt of the signal were not observed. The exact stock
front-blower command was recovered as two 11-byte variants of
`com.lge.car.micom.can.SetCANMicomRecv(ay)`. A bounded tool defaulted to dry
run, then sent one value-1 and one value-2 call. Both received D-Bus method
returns and passed Home, AppNavi, root and SSH postchecks. Neither capture
yielded an independent blower-level signal. These are method-level successes,
not verified fan movement or a known direction. The 16-point live software
acceptance check passed again after the pair.

The separate stock door path was traced from the MQTT receive callback
through its queue frame into a remote session and later BCM lock/unlock
worker. The upstream `properties` object is copied from MQTT and no local
door D-Bus method is exposed, so a direct stock Lock call remains unqualified.
No new door command was sent in this review. A private privacy-gate correction
replaced four operator-specific Mac path examples; that targeted gate now
passes, while eight other full-suite failures remain.

A hash-matched copy of the running stock CANService was also examined
offline. It exposes no climate D-Bus interface or obvious fan notification
emitter. Home has a `QCANControllerListener` path toward `can0`, but the fan
field is not mapped. A read-only live check found `can0` DOWN/STOPPED, so a
receive-only capture there would currently yield no independent level.
No interface was configured. Physical fan verification remains open.

A one-frame compositor capture after the fan-frame pair showed a normal
1920×720 idle Home dashboard rather than a blank display. The matching
private screenshot is retained on the M1 and the temporary head-unit copy
was removed. This verifies display survival only; the frame contains no fan
level or Connect page.

The retained `signalClimate` lead was checked against the bounded stock
program set and memory-stick files. Home subscribes to that session-bus
member, but no retained emitter or payload schema was found. It cannot yet
serve as independent fan-level readback.

Stock Lock and Unlock HIGH/release records and their 300 ms hold were
reconstructed offline. For the previously observed selector `0x22`, the
recovered Unlock pair exactly matches a retained 300 ms direct test that
left fresh stock door status locked. Repeating that direct pair would not
test a new input. A genuine upstream stock remote request, including its
unrecovered MQTT `properties` body, remains the evidence-changing route.
No new door command was sent during this review.

Three private Mac-side Wi-Fi replay gates were repaired without touching
the head unit: two harness deadlines were raised after their direct test
suites passed, and the DHCP installer suite's Python syntax and three
missing hash-pinned historical fixtures were restored from backups. Their
registered suites then passed. The full repository suite has not been rerun
since these focused repairs.

At the final read-only check on 2026-12-13, the current-state checker again
passed all 16 installed software checks. `wlan0` was associated with `Juicy
Interwebs` at -39 dBm, routed external IPv4 traffic through that interface,
received one external ping reply, and resolved DNS. The temporary checker
copy was removed. These are point-in-time Wi-Fi and software observations;
fan, door and charge-port physical transitions remain unverified.

In an attended Lock trial, the owner manually unlocked the vehicle and a
fresh stock status probe reported `doorLock:false`. The recovered selector
`0x22` HIGH and release records were sent twice through the stock MICOM
D-Bus method, once initially and once at the owner's request. Both calls
returned, but status remained unlocked and the owner observed no movement.
The owner then locked the vehicle normally. A later camera view showed the
lock indicator lit, matching a fresh `doorLock:true` stock report. The
vehicle conditions during the two failed direct trials (door closure, key
position and vehicle power) have not been established, so a distinct
exterior-state trial may still be informative.

The owner subsequently recalled that the car was on without a key during
those Lock trials, while describing the doors as locked. That retrospective
description conflicts with the contemporaneous fresh `doorLock:false`
readback; both observations are retained. A further requested Unlock pair
from a fresh locked baseline returned twice at D-Bus, but fresh status and
the camera indicator remained locked. No Lock pulse was needed.

Three bounded offline traces of the stock binaries narrowed the failure
boundary. The MQTT callback is the sole recovered producer of the MOF
remote-control queue; its root request carries `uri`, `PID`, `tid` and an
opaque `properties` body, while the downstream remote app dispatches
`Driver`, `TID`, `uri` and `body`. No genuine door-specific body is retained,
and the official producer is unavailable for a passive capture. No stock
local D-Bus or socket door command was found. The live MICOM service owns
the UART to the controller, but `SetCANMicomRecv(ay)` returns before any
controller acknowledgement. The two successful D-Bus returns therefore do
not prove BCM reception or door actuation. No guessed MOF message was
deployed or sent. These traces are documented in detail in the private
repository; the four DLT slices from the failed trial remain private.

An isolated offline review of the stock Home binary found that its apparent
`setCanFrontBlowerUpDown(int)` sender has no direct call site or dedicated
metaobject entry. A later review found an indirect generic Qt metacall
dispatcher path, so the earlier "unreachable" conclusion was wrong.
The two reconstructed `0x34/0x10` records are byte-exact but still have no
demonstrated vehicle effect. Other named stock interfaces concern head-unit
cooling, factory enable, or remote climate start rather than an ordinary
front-blower step. The candidate `0x56A` front-blower readback is unavailable
on the current boot because the CAN netdevs are down without a configured
bitrate. The next useful observation is a passive capture across a genuine
fan-button press once the receive-only CAN route has a qualified link setup
and restoration procedure.

A second isolated trace checked the stock remote-climate start path. Its
`/evc/startFATC` body includes an integer `airCtrl`, but the traced branch
caches that value and builds two zero-initialized `SetCCANMicomRecv(ay)`
records for the broader climate-start operation. Later disassembly showed
that another request-block field can populate those records, so their
transmitted bytes are not necessarily all-zero. Neither inspected emitter
encodes the requested blower level. This path cannot be treated as a
standalone, verified fan-speed command; no live remote-climate request
was sent.

An offline kernel review bounded the passive SocketCAN capture route.
`can0` through `can2` are synthetic MICOM bridge netdevs. Their `ndo_open`
requires configured bit timing, and a previous live `ip link set can0 up`
returned `EINVAL` with no bitrate set. The retained evidence does not pin
whether this bridge exposes bit-timing constants or a default bitrate, nor
an exact way to return a configured interface to its prior unconfigured
state. No bitrate was guessed and no live interface change was made in this
review. The next bounded decision is an offline trace of the driver's CAN
registration and restoration behavior.

An offline review of the stock remote-door queue dispatcher found a
specific gate for the separate VM test. The dispatcher reads `uri` from
the queue record's JSON body at offset `+0x48`; the URI in the record
header alone does not select a door handler. A VM candidate with the URI
only in its header could therefore be consumed without any MICOM call.
The exact VM input bytes were unavailable on this Mac, so this remains a
conditional explanation, not a verified VM or vehicle transition. The
next test is to inspect that candidate's JSON and rerun once in the VM
with `uri` in the body if it was absent. No live door command was sent.

The retained stock kernel was then recovered offline from the ext2 backup
and matched its pinned 16,398,376-byte ELF SHA-256. Decompilation of
`micom_spi_probe` showed that its three synthetic CAN netdevs have no
`bittiming_const`, `do_set_bittiming` or default bitrate. `open_candev`
rejects their zero bitrate. This confirms that the previously observed
`can0` link-up `EINVAL` is structural on this build; an `ip` bitrate command
cannot make it a passive receiver. The private repository now contains a
read-only, hash-pinned extractor and nine passing tests. The head unit and
Radxa were not used for recovery or decompilation.

At a further read-only check on 2026-12-13, the pinned 1.4.8 software
acceptance script again passed all 16 installed checks. `wlan0` remained
the external route; one bound IPv4 ping received a reply and DNS resolved.
Home and country-12 AppNavi were running, root was read-only, and both wired
SSH listeners remained present. This was no physical screen or actuator
test; no vehicle command, reboot, remount or SSH change was made.

## Door request queue and stock ignition gate, 2026-12-13

The earlier note about a JSON `uri` gate described only part of the
request frame. Subsequent static and live tracing found that type `0x11`
is the MQTT response route, while type `0x0b` is the stock door request
route. The request also needs status `0xc8` and a top-level `uri` in its
NUL-terminated JSON body. A local process could reopen the existing
MOFManager queue descriptor even though `mq_open` by name returned EACCES;
this did not change a security policy, stock binary, or root mount.

One live type-`0x0b` Lock request reached the stock
`RemoteDoorLockUnlockCommand` handler. The handler rejected it with
`Door Lock failure due to normal start` and NACK status 514; fresh stock
door status remained locked. The same bounded trace reported `ACC=1` and
`IGN=1`. The deciding value is an internal normal-start flag, with no
exported local setter. No lock or fan hardware actuation has been proved.
Later byte-level review corrected the ignition interpretation: the deciding
field is a one-way boot latch, so switching ignition off does not clear it
within the process lifetime. The recognized `/rc/door/off` alias bypasses
this one URI-specific refusal without a memory patch. The head unit was
left running with root read-only and Home/AppNavi intact.

An independent fan readback trace found that the stock Home consumes its
blower level from the synthetic SocketCAN interface. The recovered kernel
driver has no valid bitrate setup path, so that interface cannot be used
for passive capture on this build. The ordinary remote-climate start path
does not encode an absolute blower level in its traced outbound records.
An external passive CAN capture is the next evidence-changing fan step.

## Stock door aliases and camera discrepancy, 2026-12-13

The `0x0b` stock queue accepted `/rc/door/on` (client `0x259`) and
`/rc/door/off` (client `0x25a`). A bounded trace observed `TmsRemoteApp`
dispatch to `RemoteDoorLockUnlockCommand` and a stock `SetCANMicomRecv`
`0x04A2` pulse. Three bounded Unlock/Lock trials produced fresh TMS
`doorLock:true -> false -> true` status sequences. The third trial kept a
15-second observation window; during its fresh `doorLock:false` interval,
the MacBook Air camera still showed the orange lock indicator lit. Thus the
queue and stock-to-CAN command path is established, but physical lock
actuation is **not verified**. The indicator/status discrepancy remains open.
The final fresh status was `doorLock:true`; root stayed read-only and
AppNavi/Home remained running. Detailed transaction IDs, hashes, and
timings are retained in the private live receipt.

Offline tracing of the stock status builder found `doorLock` is computed
from four CAN receive-cache fields decoded from `0x315` and `0x318`; it is
not a direct echo from the door command handler. Publication freshness does
not prove those cache fields were freshly received. Raw synchronized CAN
feedback or direct latch observation is still needed to resolve the
camera/status conflict.

A later bounded trace captured the stock `0x315` and `0x318` receive
decoder logs across one `/rc` Unlock/Lock pair. Their door unlock fields
changed `0 -> 1 -> 0`, and the stock `doorLock` JSON changed
`true -> false -> true` in the same order. This establishes a received CAN
status transition rather than a static cached value or direct command echo.
The upstream CAN source and mechanical latch movement remain unverified;
the earlier camera indicator discrepancy remains open. The final fresh
status was locked and no stock software or SSH path was changed.

The local faceplate key 316 only opens the Climate UI. The sole recovered
front-blower command builder is reachable via Home's generic
`setCANValueControl(action=0x23,value)` Qt dispatcher. It emits the same
two frames that returned from D-Bus without changing the attended fan display.
The stock remote-climate `airCtrl` value is cached but is not encoded as an absolute
fan level in the traced outbound records. No **remotely commanded**
physical fan-speed transition has been verified.

## Integrated stack same-boot check, 2026-12-13

The pinned 16-point read-only checker passed on boot
`f20fbeb7-eb47-452a-b8cb-2fc1ef61296e`: SCOURGE 1.1.9 reported 6/6
stages, Wi-Fi was associated with `Juicy Interwebs` and reached the
Internet, both existing wired SSH listeners and Global SSH were active,
Connect 0.76.26 reported its relay online, and one country-12 AppNavi and
one Home process remained running. AppNavi held AUS map files open. Root
remained read-only. A current 1920×720 compositor screenshot showed the
Climate page rendering fan level 1 and both temperatures at 22.5°C; no fan
command was sent. This check does not establish a later cold boot, physical
tile taps, map guidance, or cabin/door hardware actuation. The private
receipt records the exact checker and screenshot hashes.

## Subsequent Connect and fan evidence, 2026-12-13

Connect agent 0.76.27-r1 replaced its direct door pulse with one stock
MOFManager door queue request. A bounded Unlock test changed fresh stock
`doorLock` from true to false while the MacBook Air camera's orange locked
indicator went dark. One Connect Lock request returned queue acceptance;
fresh stock `doorLock` returned true and the camera indicator lit. The
vehicle was left reporting locked. The mechanical latch was outside the
camera frame, so this qualifies the visible indicator and received status
transition, not direct observation of latch movement. The combined stack
passed the pinned 16-point same-boot checker after installation. A new
cold boot remains unverified, and the backup SSH boot unit is still the
older one-shot version; the stronger unit is staged but not installed.

Read-only tracing of the stock Home QML found a separate front-blower
slider path: the buttons use the already-tested
`setCANValueControl(E_SETTING_FAN_FRONT_UPDOWN, direction)`, while slider
release calls `addTempSettings(E_SETTING_FAN_FRONT_DRAG, blowerDisp)` for
levels 2 through 9. The latter stores a setting pair, but its path to a
concrete outbound MICOM/CAN record has not been recovered. The button
records already returned from D-Bus without a displayed level change.
No new fan command was sent. A synchronized passive capture of one stock
fan-up and fan-down transition, with displayed levels and external CAN
status, is needed before replaying a candidate.

## Owner-confirmed physical door actuation, 2026-12-13

An owner-attended trial at the parked, powered-on car established physical
door movement. Two wired root SSH routes authenticated before testing; the
head-unit root remained read-only and Home plus country-12 AppNavi were
running. A pinned sender placed one `/rc/door/on` Unlock request into the
existing MOFManager queue. Fresh stock `doorLock` changed from true to
false, and the owner confirmed the physical locks unlocked. The installed
Connect 0.76.27 local endpoint then placed one `/rc/door/off` Lock request
through its stock queue adapter. Fresh stock `doorLock` returned true, and
the owner confirmed the physical locks locked. The final observed state
was locked; no camera was used in this trial.

The successful Lock POST used staged BusyBox `wget`; an earlier `curl`
attempt exited before sending because `curl` is absent from this head unit.
The private live receipt retains the exact one-time request IDs, sender
hashes, frame hash, command lines, timestamps and responses. The queue
record uses stock type `0x0b` and status `0xc8`; local Connect completion
means dispatch, while physical effect was established independently by
the owner's observation. This trial qualifies this door pair on the
current boot, not fan actuation, unattended control, or cold-boot recovery.

The trial also exposed a manual-control regression. While the car remained
on, its interior Lock button still actuated audibly, but interior Unlock
did nothing. Fresh stock status still reported locked. The owner turned
the car off, used the physical key, turned it on again, and confirmed the
interior Unlock button worked again. No further remote door command was
sent. The physical remote transitions are proven for this trial, but
normal-control coexistence is not; the door feature is not operationally
qualified until this lifecycle issue is traced and corrected.

The Connect app shows `Lock doors` in its `Doors` category, as the owner
confirmed. It does not show Unlock because both the local capability
response and QML page filter it, while the live allowlist and door adapter
also reject it. The stock Unlock in the attended test came from a separate
pinned sender. A QML-only change would not make Unlock work. The owner
reported that the visible Connect Lock button actuates but again leaves
interior Unlock unresponsive until off/key/on. Static review suggests a
vehicle body-control or alarm lifecycle state; no such state was captured,
so the cause remains a hypothesis. A passive comparison of body/alarm and
per-door status frames across a failed interior press and the recovery is
the next evidence-changing test.

## Attended combined cold boot and charge flap, 2026-12-13

After a guarded upgrade of the backup SSH boot service to v1.1.5, one
owner-attended head-unit reboot changed the boot ID. Root SSH on both
ports 22 and 2222 authenticated again; the new backup service reported
success and root remained read-only. The pinned combined-stack checker
1.4.9 passed all 16 checks for SCOURGE, Wi-Fi, Home, Australian AppNavi,
both wired SSH routes, Global SSH, and Connect 0.76.27. On the new boot,
Wi-Fi reached the Internet through `wlan0` and DNS resolved. The owner
confirmed Home, Connect, Map, WiFi, Battery and Tweaks opened normally.
While parked, the owner selected a nearby Australian destination and
confirmed Map calculated a route and displayed guidance. No driven route
was tested.

The private repository retains the exact boot IDs, checker hash, commands
and service result in `POSTBOOT_ACCEPTED_20261213.md`.

The owner also reported using the Connect page to physically open and
close the charge flap; it ended closed. We did not repeat the commands.
The daemon's read-only status was idle and allowed further charge-door
requests, but its `door_known:false` sensor field cannot independently
confirm flap position. The owner's observation establishes physical
movement, while exact earlier request IDs and timestamps are unavailable.
This result does not resolve the interior Unlock regression after Connect
Lock or establish cabin fan actuation.

Connect 0.76.27 exposes 33 on-device catalogue actions, but source review
found live dispatch adapters for only `door.lock`, `charge.port.open`, and
`charge.port.close`. The 34th shared-catalogue action, `door.unlock`, is
filtered out. Visible fan controls return `FAN_LIVE_UNSUPPORTED` without
dispatch. The remaining climate, charge, window, power, lights, heating,
defrost and preconditioning actions are simulations. A simulated completion
must not be reported as vehicle actuation. The local capability wording
that implies fan is live is a source defect to correct.

An owner-attended, receive-only comma capture later identified a separate
factory fan button pulse on CAN source 5 at ID `0x49F` and matching
fan-level feedback at ID `0x384` across two physical sequences. Full
payloads, UTC times and raw-log hashes are in
`docs/COMMA-FAN-PASSIVE-20261213.md`. This does not provide a qualified
head-unit transmit route or change the current non-dispatching fan adapter.
