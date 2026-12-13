# IONIQ 5 public research status

- Done: capture `0x49F` temperature Up/Down pulses and independent
  `0x380` half-degree setpoint feedback for 17→27→22°C; see
  `docs/COMMA-TEMPERATURE-PASSIVE-20261213.md`.
- To do: qualify head-unit bus/transmit access and fresh state readback
  before adding live Connect temperature adjustment.

- Done: receive-only capture of stock Sync, Heat, A/C, Driver Only,
  Climate Off, Auto, and corrected vent-direction actions; see
  `docs/COMMA-CLIMATE-BUTTONS-PASSIVE-20261213.md`.
- To do: independently identify six vent states and the actuator-side
  bus before making the observed pulses into live Connect controls.

- Done: capture all 16 stock front-seat heat and ventilation taps as
  ordered `0x4A2` pulses. Two `0x4BF` pulses are provisional steering
  heat candidates; see `docs/COMMA-SEAT-STEERING-PASSIVE-20261213.md`.
- To do: qualify independent seat/steering state and the actual transmit
  path before exposing these as live Connect controls.

- Done: stock Climate slider changes and a 1 → 8 → 1 physical fan sweep
  confirmed passive `0x49F` direction pulses and `0x384` level feedback
  across all eight displayed levels; original comma rlogs were hashed.

- Done: trace `airCtrl` through two stock remote-climate emitters; neither
  encodes its value in the recovered MICOM records. Correct the earlier
  claim that their transmitted bytes are always all-zero.
- To do: capture a genuine climate-start MICOM argument stream with a
  known `airCtrl` if the stock producer becomes available.

- Done: capture two factory fan sequences on comma CAN source 5; ID
  `0x49F` distinguished Up/Down pulses and ID `0x384` tracked levels
  1–3. Exact frames and hashes are in `docs/COMMA-FAN-PASSIVE-20261213.md`.
- To do: prove a bounded bus-5 transmit path and a head-unit actuator
  route before reporting Connect fan control as live.

- To do: replace Connect's non-dispatching fan placeholder with a proven stock actuator and displayed-level readback.
- To do: correct Connect's live/simulation wording; only Lock and charge-port Open/Close dispatch hardware requests in 0.76.27, while 30 other visible actions do not.

- Done: deploy Connect's stock queue Lock route and verify local acceptance.
- Done: observe matching camera lock-indicator and fresh stock-status transitions in a stock Unlock to Connect Lock pair.
- Done: qualify physical Unlock and Connect Lock movement by owner observation at the parked vehicle; fresh stock status followed both transitions and ended locked.
- To do: fix the manual interior Unlock regression after the remote pair; an off/key/on cycle restored it, but routine remote-door use is not qualified.
- To do: expose Unlock in a new Connect agent and immutable UI generation after the manual-control regression is fixed; current 0.76.27/r5 filters and rejects it in four layers.
- Done: verify the combined stack after one distinct, attended cold boot; checker 1.4.9 passed 16/16 and owner checked Home, Connect, Map, WiFi, Battery and Tweaks.
- Done: owner-confirmed Australian Map route calculation and visible guidance while parked after the attended boot; no driven route was tested.
- Done: owner-confirmed Connect charge-flap Open and Close, ending closed; exact request IDs were not retained and daemon sensor position remains unknown.

- Done: route stock door requests via `/rc/door/on|off` through the existing queue and observe four fresh software `true -> false -> true` sequences.
- To do: resolve why the orange camera lock indicator remained lit during a fresh `doorLock:false` interval; verify actual latch movement or independent BCM state before calling door actuation complete.
- To do: obtain a qualified cabin blower actuator and independent fan-level readback; key 316 only opens Climate and the remote-climate `airCtrl` path is not a standalone fan command.


- Done: recover the exact stock kernel offline and confirm the synthetic
  CAN netdevs cannot be brought up with `ip` because they have no bit-timing
  configuration path.
- To do: use a different passive receive surface for the physical fan-step
  trace; the current SocketCAN interface cannot supply it.
- To do: inspect the exact VM remote-door JSON and rerun once in the VM
  with body `uri` if it was absent. Do not infer physical actuation.

- Done: bound the passive `can0` route to a synthetic MICOM netdev that
  requires bit timing before link-up; no exact restore-to-unconfigured
  procedure is proven.
- To do: trace the kernel CAN registration and restoration behavior offline
  before changing the live interface for a fan-button capture.

- Done: trace stock `/evc/startFATC` `airCtrl` offline; the recovered
  outgoing records are fixed climate-start frames, not a qualified
  standalone fan-speed command.

- Done: correct Home's front-blower sender route: it has no direct caller or
  dedicated metaobject entry, but generic Qt action `0x23` reaches it. The
  direct `0x34/0x10` pair remains physically unverified.
- To do: qualify a receive-only CAN link setup and restoration, then capture
  a genuine fan-button press with independent blower readback.

- Done: integrate three bounded offline traces of the stock remote-door
  producer, queue/dispatcher and MICOM UART path after two attended Lock
  commands returned without a reported or observed door transition.
- To do: obtain a genuine stock door request body from a legitimate producer
  if one becomes available; the official app is currently unavailable.
- To do: test a distinct confirmed-unlocked condition with the car off,
  camera and fresh status readback; the failed Lock trials occurred while
  the car was on.

- Done: Connect agent 0.76.18 reports successful status delivery to the M1
  relay. A managed Mac service and a hash-pinned head-unit launcher now
  restore the narrow relay firewall rules on service start. Both root SSH
  paths, Home, AU AppNavi and read-only system partitions passed postchecks.
- To do: qualify the combined state after a controlled reboot and test the
  Connect UI separately. No vehicle-control command was issued.

- Done: review retained postboot Home, Battery, Wi-Fi, Tweaks and advanced-grid
  screenshots; record visible defects and missing app views.
- To do: capture AppNavi/Map and Reboot-page views safely, repair clipped text
  and the missing Wi-Fi glyph in bounded display transactions, then verify
  Home still renders. Test controls separately from screenshot appearance.

- Done: run a bounded read-only current-state checker live after seven fixture
  tests; it confirms SCOURGE, Wi-Fi, navigation and SSH service state without
  changing the historical USB/MOF gate.
- Done: extend that checker to 1.2.1 for the Connect boot generation, receipt,
  PID 1 mounts, launchers and loopback listener; 49 fixture tests and all 15
  checks on the observed head-unit boot passed. Physical and cold-boot checks
  remain below.
- To do: retain a separate physical display and authenticated SSH check after
  any future boot or installation; process and listener checks cannot prove
  those outcomes.
- Done: verify a deterministic non-secret primary owner-SSH input package
  without touching the working head-unit route.
- Done: correct the offline package to avoid mandatory log writes and
  unrelated firewall allowances; add inspection-only target audit with
  fourteen host tests. It refuses installation and rollback.
- To do: build and qualify the target-side primary SSH installer and exact
  rollback, using proven stock network configuration, firewall preimages and
  independent recovery, before a truly stock rooted unit can enter replay.
- Done: read the retained pre-flash image without mounting it; its network
  configuration was already modified and cannot establish stock bytes.
- Done: host-test a streaming encrypted-rootfs member reader and distinguish
  a modified staged firmware image from the still missing stock input.
- Done: host-test an isolated reversible network-config merge and owner-only
  firewall rollback contract; leave the target installer fail-closed.
- To do: integrate and qualify those components with a pinned stock source,
  firewall apply receipt and independent recovery on a disposable unit.
- Done: make the remote-client recovery planner expose separate unmeasured
  preimage, root payload and identity capacity gates.
- Done: measure current free space without changing the running remote client;
  full static restoration with full-tree local preimages is blocked by space.
- To do: prove a bounded delta and preimage scope with reserve accounting, or
  provide a qualified external restore workspace.

- Done: distinguish the working live SCOURGE helper/archive from the clean
  fresh-replay archive without publishing private artifact hashes.
- To do: qualify any live helper migration separately; do not use the
  clean-unit staging transaction on the completed unit.
- Done: document host-tested Wi-Fi display rollback for future manifested
  snapshots and its refusal of the older live backups.
- To do: qualify the new Wi-Fi display transaction and rollback on a suitable
  test unit before relying on it for live recovery.

- Done: record the host-tested SCOURGE bootstrap staging transaction and the
  remote-client relative-alias planner in the public replay status.
- To do: qualify SCOURGE staging and remote-client static restore on a suitable
  test unit before claiming repeatable clean-stock recovery.

- Done: publish a sanitized replay and automation status in
  `docs/REPLAY-AUTOMATION-STATUS.md`, separating live-proven functions from
  host-tested installers and recording the strict Australian zero-prune guard,
  ports 22/2222 preservation and offline restoration limits.
- Done: record the final visual pass of Battery, Wi-Fi, Tweaks and Home, the
  bounded HomeScreen relaunch, and the private recovery snapshot and rollback
  documentation boundary in `docs/STOCK-DELTA.md`.
- Done: controlled reboot restored the SCOURGE bootstrap, Home, AU navigation,
  Wi-Fi station, owner root SSH and Global SSH Connect Node relay with root
  read-only. Battery and Wi-Fi passed postboot visual checks with the key
  masked.
- Done: postboot visual confirmation of Tweaks from the app grid with one safe
  tap; the lower layout and status were legible, and Close/Home returned
  normally. Battery, Wi-Fi and Tweaks display controls have all passed postboot
  visual checks. The earlier navigation issue is documented as historical.
- In progress: close the aggregate receipt for the older USB/MOF gate.
- To do: make a full offline eMMC clone after external media and a rescue
  environment are available.
- Done: publish a sanitized component inventory of the later EU Gen5W
  bench-unit changes in `docs/STOCK-DELTA.md`.
- Done: the scoped repair restored Tweaks QML and assets; daemon and
  AppHomeScreen process checks passed, and the owner confirmed the tile
  appears and opens on the physical display.
- Done: confirm the restored Wi-Fi status page and other final display surfaces
  in the owner's visual pass. The adapter and station passed live and earlier
  controlled-reboot checks; this final display revision still needs reboot
  acceptance.
- To do: compare the active root image against a verified stock image before
  claiming an exhaustive file-level stock delta.
- To do: independently qualify Australian Settings/Home presentation,
  separate-device Wi-Fi SSH, and long-duration remote connections.
- To do: qualify primary owner SSH installation from a truly stock root and
  document safe external inputs; the current private phases require an
  already active owner-auth service. Global SSH packaging also remains open.
- To do: replay the strict Australian transaction live with adequate peak-space
  headroom, and qualify the clean-stock backup SSH and Wi-Fi station phases on
  a sacrificial unit.

## Replay planner qualification — 2026-12-12

- [x] Record the host-only full-state and remote-client archive preflight planners in the public status page.
- [ ] Qualify any restore transaction, private identity import and dependency selection on a suitable test unit before claiming a one-command recovery.

## BlueLink clone — 2026-12-12

- [x] Install the verified 0.76.18 agent and bring its status relay online.
- [x] Verify the local capabilities endpoint without sending a vehicle command.
- [x] Resolve the Connect QML black-screen trial with a corrected overlay and
  normal Home capture.
- [x] Install the static boot-restore service through PID 1's mount namespace,
  promote immutable generation `20261212-r1`, roll back the mutable live
  overlay and confirm a live service start with normal Home and surviving AU
  AppNavi.
- [x] Stage the guarded boot-generation disable helper and pass its read-only
  ownership plan; keep the disable action unused while Home is healthy.
- [x] Qualify the existing Connect tile and page physically; Map and Home
  both appeared normally after a vehicle power cycle.
- [x] Install Connect 0.76.20 and journal one fan-up, fan-down and Lock
  request; fresh stock status reports locked.
- [x] Mount the corrected 0.76.21 Connect page in immutable r3 from r1;
  capture a visible Home dashboard after reload and pass all 15 state checks.
- [ ] Open the r3 Connect page and verify its buttons on the physical display;
  no operator is present for this step.
- [ ] Verify the r3 generation after a distinct controlled boot.
- [ ] Independently observe cabin fan movement and physical lock response;
  the current receipts establish command dispatch and reported locked state.
- [ ] Verify Connect and UI restoration after a controlled cold boot.
- [ ] Open the Connect tile and page on the physical display and confirm the
  controls after the boot-restore change.
- [ ] Qualify a passive stock door-request trace only after numeric queue-FD
  binding and bounded target behavior are proven; production capture is
  currently disabled. Obtain one genuine official request and verify fresh
  before/after stock lock status before claiming actuation.
- [x] Decode the stock climate widget's front blower display readback from
  record byte 2 (levels 0–8) using verified live binaries.
- [ ] Find a callable fan-step route and verify it against independent
  before/after climate status; generic Qt action `0x23` reaches Home's
  internal sender, but its two frames did not change the attended display.
- [ ] Recover a confirmed cabin blower level API and independent readback;
  the stock factory fan-enable node does not establish cabin control.
- [x] Reconstruct the stock 11-byte fan command variants and qualify one
  method-level value-1/value-2 pair with passing software postchecks.
- [ ] Independently verify fan-level change and direction; both D-Bus method
  returns lacked a documented climate readback.
- [ ] Map the stock front blower CAN field and qualify a receive path; live
  `can0` is DOWN and no independent level is available yet.
- [ ] Obtain a genuine stock MQTT door request body before claiming the stock
  remote lock path can be invoked locally; no door method is exported.
- [x] Reconcile the reconstructed selector-`0x22` Unlock pair with the
  retained 300 ms direct test; it already produced no reported transition.
- [ ] Find a genuine stock-session door request and fresh transition evidence
  before another direct door experiment. Do not repeat the identical pair.
- [ ] Find a live climate-status route that returns the decoded blower
  level; the one bounded status-refresh signal produced no observed CAN read.
- [ ] Resolve nine failures from the 2026-12-13 full private local suite
  before treating it as a release gate.
- [x] Qualify the stock door request route: type `0x0b`, status `0xc8`, JSON
  `uri`, and the internal `normal start` NACK status 514 are now pinned.
- [ ] Qualify a vehicle-off period with powered, reachable head unit and
  verify one physical door transition through fresh status and camera.
- [ ] Obtain a passive external CAN blower capture or another verified
  level readback, then identify and verify a fan actuation command.

## Live climate actuation — 2026-12-13

- [x] Qualify relative fan and temperature stepping through the live
  head-unit command path with owner-observed display changes and independent
  `0x384`/`0x380` CAN readback; restore fan 3 and 22 °C.
- [x] Qualify all six vent directions from the head-unit command path.
- [x] Qualify front-seat heat and ventilation, both seats, on and off.
- [x] Qualify Sync, Heat, A/C, Driver Only, Climate Off and Auto from the
  head-unit command path.
- [ ] Isolate and qualify steering-wheel heat; the `0x4BF` candidate path
  returned locally and did not change the indicator.
- [ ] Capture a genuine attended remote-climate START transaction with a
  known `airCtrl` value before claiming off-vehicle climate control over
  Wi-Fi or WAN.
- [ ] Re-test one fan and one temperature pair after a distinct boot and
  record the ignition state with the result.

## Connect 0.76.29 field follow-up — 2026-12-13

- [x] Install and live-load Connect 0.76.29 with six named vent actions;
  observe Face selection and Windshield + Feet restoration on the display.
- [x] Restore hotspot DHCP/IPv4 and verify WiFi route, DNS and one outbound
  connection before claiming WAN access on this boot.
- [ ] Observe head-unit and WiFi availability with the car intentionally off;
  the current on-state snapshot does not answer that question.
- [ ] Capture a genuine remote climate START transaction and physical result
  before claiming cabin climate activation from WiFi WAN with the car off.
- [x] Verify the Global SSH head-unit route with a live MCP root command
  after WiFi's DHCP lease returned.

## Remote-climate request audit — 2026-12-13

- [x] Reconstruct and document the stock inbound climate frame and JSON
  structure; publish the corrected, unsent Connect 0.76.30 source builder.
- [ ] Capture a genuine factory request and vehicle-off behavior before
  installing or claiming working off-car WAN climate control.

## WiFi reliability and post-install acceptance — 2026-12-13

- [x] Run the updated Connect 0.76.29 current-state checker on the head unit;
  all 16 read-only checks passed.
- [x] Qualify the bounded WiFi no-lease recovery policy in synthetic tests and
  install its additive timer; the hotspot-side cause remains unknown.

## Owner WiFi recovery follow-up - 2026-12-13

- [x] Install a separately timed, rate-limited lease watchdog without changing
  the existing station or wired SSH.
- [x] Confirm two scheduled timer runs preserve WiFi, wired SSH and root RO.
- [ ] Qualify a naturally occurring lease-stall recovery and post-reboot timer
  operation on the physical unit.

## Current installed stack - 2026-12-14

- [x] Record a fresh read-only service, WiFi, SSH and storage baseline.
- [ ] Qualify the latest Connect generation and WiFi watchdog after a later
  boot, including visible Home, Map and Connect checks.
- [x] Install Connect 0.76.32 only after its pinned package, storage plan and
  rollback transaction pass; retain the previous release and receipt.
- [x] Qualify signed fan-up/down dispatch across the 0.76.32 relay and
  head-unit journal with separate live terminal results.
- [ ] Observe a physical blower change for a signed 0.76.32 request and
  qualify vehicle-off climate start. The current relay has no independent
  public WAN ingress.
- [x] Qualify automatic Global SSH owner-marker recovery on a later reboot.
- [ ] Investigate the unexplained extra boot ID during that controlled
  reboot; retain the two-boot timeline until its cause is evidenced.
