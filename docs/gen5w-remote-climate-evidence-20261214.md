# Remote conditioning: BlueLink ingress to MICOM

Status: 14 December 2026, Australia/Sydney. This is a sanitized account of
static analysis, one isolated VM receiver test, and read-only physical checks.
It is **not** a record of working vehicle-off conditioning.

## Stock software chain

The pinned European 260128 `MOFManager` recognizes `/evc/startFATC` and
`/evc/startFATC/stop`, using service IDs `0x26b` and `0x26c`. Its bounded
queue frame is 1,072 bytes. In the pinned `TmsRemoteApp` binary (SHA-256
`180c434e881fa2ff0170cd31699156fab90fb29c192697f189b90800a0206992`),
type `0x0b` with no matching sequence can enter the inline JSON path. The
receiver checks `(status & ~4) == 0xc8`, nonempty data and an allowed client
mask before calling its URI dispatcher at ELF virtual address `0x19bbc3`.
Type `0x11` belongs to the MQTT response path; earlier notes that called it
the inbound JSON climate path were incorrect.

The parser reads the climate request body, including air control, target
temperature, duration, defrost and heating fields. Seat option commands and
seat heat states come from different JSON objects. The FATC handler classifies
start and stop, then checks model support, provisioning, server status, busy
state and start-specific properties. A rejected request produces a negative
response; a queued request alone never establishes actuation.

On a positive FATC branch, the static call path is
`0x1c2490 -> 0x164450 -> 0x163c20`. For the installed unit's mapped model
`0x22`, it first invokes `SetTMUOBCWakeUp`, then selects
`SetCANFixedMicomRecv` on the system D-Bus MICOM interface. The latter is a
fixed-field update for CAN identifier `0x04F1`; the parsed climate body is
not copied into these immediate method arguments. Other model cases can
take `SetCANMicomRecv`. The `0x0587`/`0x039B` CCAN records reported in older
notes belong to a separate RSC family; no direct FATC-to-RSC call was found.

The same-build `micommanager_userspace` (SHA-256
`e5f040ffc41cc980d49ab4dd607f1ba763e1b57ee7b6d612289b8907bd6d7949`)
checks the sender executable name before forwarding CAN methods. The
four-argument fixed method reaches its `0x0400` packet builder. A successful
D-Bus send by an unlisted process can therefore be dropped before serial
output. Even a serial write does not prove that the MICOM or climate ECU
accepted the request.

## Isolated VM observations

One corrected, synthetic type-`0x0b` climate request was consumed by stock
`TmsRemoteApp` in a no-network, snapshot-mode VM. It produced a correlated
`/response` with status `515` (`0x203`), the stock
`EVCServiceNotSupported()` rejection path. No climate MICOM method was
observed for that request. The precise failing VM prerequisite was not
captured; the cloned stock CryptoService also reported an unwrap failure.

In a **separate** VM-only experiment, the genuine pinned MICOM daemon owned
its D-Bus name and handled one synthetic local fixed-field call through a
fake serial port. A daemon write and an independent QEMU socket capture
agreed on a 16-byte, checksum-valid `0x0400` frame. That proves
D-Bus-to-UART serialization for the tested tuple in the offline VM. It does
not connect the rejected remote request to this write and cannot establish
physical CAN or cabin behavior. The raw capture, VM disk, firmware binary
and private partition data remain outside this public repository.

## Physical unit and WAN boundary

Read-only checks on the physical head unit found raw OEM type `0`, car type
`38`, and the pinned mapper's supported model `0x22`. A guarded read of the
running, hash-matched `TmsRemoteApp` found its live `PEVC` support input set
to `1`. These two support inputs pass on that unit; later eligibility and
vehicle state were not thereby proven.

A separate passive stock-status snapshot reported ACC, IGN3 and engine true,
while another status source did not establish park. The safe parked/off
preflight failed, so **no physical remote-climate request was sent**. No
climate sender was installed or enabled by this research.

The unit already has generic Internet over Wi-Fi and an active synthetic
oFono Internet context exposing `wlan0`. A natural stock MOF token request
for the selected EU backend stopped at DNS: the configured Wi-Fi resolver
returned NXDOMAIN for `prd.eu-mcp.hyundai.com`, and no subsequent TCP
connection was observed in that bounded trace. A later read-only lookup on
the head unit also returned no address. Thus a local modem-shaped bearer
exists, but stock EU BlueLink is not yet online. Backend DNS/private routing,
TLS, identity and accepted command delivery are separate qualifications.

## Parked-car wake and power boundary

The stock systemd units establish that `TmsRemoteApp` is a Linux service,
`remote.service`, activated by `remote.path` when `/tmp/no_isa` exists.
`remote.service` requires the MICOM D-Bus service and is ordered after MOF,
oFono and CryptoService. `MOFManager` likewise runs as a Linux service and
requires D-Bus/MICOM; oFono has its own marker-triggered path unit. The
`After=` entries describe startup ordering, not hard dependencies.

Static inspection also finds a `/wakeup` URI in MOFManager's received-SMS
parser and an in-process wakeup handler reached after an oFono modem Online
state transition. The latter callback target is unresolved, so these labels
do not establish an electrical wake. `TmsRemoteApp` logs that its WakeUpManager
started during its own `main`, after Linux has launched the service.

| Pinned software site | Observed behavior | Boundary |
|---|---|---|
| MOFManager `0x1688e0`, `/wakeup` comparison `0x168d07` | Assembles received SMS bytes and checks the pseudo-HTTP URI. | A Linux parser, not a pre-boot interrupt handler. |
| MOFManager `0x152110` to `0x170440` | A modem Online/state transition calls an in-process one-shot wakeup handler. | Its virtual callback is unresolved; no power-rail effect is shown. |
| TmsRemoteApp `main` at `0xcfd0` | Logs that WakeUpManager has started during process startup. | The name does not imply it booted Linux. |
| TmsRemoteApp `0x1585d0` and `0x14acb0` | Builds MICOM sleep-block `05 01`/`05 00` and remote CAN wake `01`/`00` requests. | These are downstream MICOM requests from running Linux. |

The inspected MOFManager is SHA-256
`84e3fd380feda27a6bd9971b2e24589900d1bef9d7729ce591181373b9323872`.
Offsets are ELF virtual addresses in that pinned European 260128 image;
the other TMS sites use the TmsRemoteApp hash stated above.

The traced remote start/stop handler calls `SetTMUServiceControl`, asks MICOM
to block sleep, starts TMU control and toggles remote CAN wake **after**
`TmsRemoteApp` is already executing. A retry/result path also sets a modem
operating mode and requests TMU shutdown. These calls explain how the running
software can wake or hold downstream modules. They do not identify what first
wakes Linux when the car has been parked with its display dark.

No authentic parked-car BlueLink transaction with before/after Linux power
telemetry has been captured. A dark screen is compatible with Linux still
running, suspended, or being booted later. The recovered stock command path
uses Linux userspace; an autonomous MICOM command path that bypasses it has
not been demonstrated. A discriminating physical observation would compare
Linux boot identity, uptime, boot/resume logs and modem/MICOM activity across
one genuine remote command while the vehicle is parked and the screen dark.
That observation is pending, so the initial hardware wake source is unknown.

## Completion boundary

The traced chain establishes a plausible stock software route from a remote
climate URI to MICOM and qualifies one isolated receiver-to-UART step. Full
remote conditioning remains open until an eligible request is observed on a
safe physical vehicle, its MICOM/serial handoff is correlated, and fresh
independent vehicle-state feedback confirms the requested cabin change.
The next live test should send at most one uniquely identified request,
reconcile any ambiguous outcome, and avoid automatic retries.
