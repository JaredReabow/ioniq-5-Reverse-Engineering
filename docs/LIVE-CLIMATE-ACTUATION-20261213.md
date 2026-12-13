# Live climate actuation qualification — 2026-12-13

This note records the first end-to-end activation of cabin climate controls on a
physical Gen5W head unit, rather than a passive capture. Commands were created
locally on the head unit, passed through the stock MICOM service, and the owner
watched the vehicle's own display or indicators for each transition. A comma 3
recorded the same runs receive-only on CAN source 5.

## Result summary

Owner-confirmed physical transitions:

- Fan Up/Down and temperature Up/Down, through the installed Connect 0.76.28
  control surface, with an independent CAN readback of both.
- Front-seat heat and ventilation, passenger and driver, on and off.
- Sync, Heat, A/C, Driver Only, Climate Off and Auto.
- All six vent directions.

Not confirmed:

- Steering-wheel heat. The candidate command returned locally and the
  indicator did not change.
- Any off-vehicle or WAN climate control. Climate action with the vehicle off
  remains unresolved.

## Evidence grades

These grades are kept separate throughout this note.

- **Physical**: the owner watched the vehicle's display or an indicator change
  after a command. This is the strongest available result for a cabin control.
- **CAN observed**: the comma 3, receive-only, saw a frame that matches the
  action. A passive frame alone does not prove a remote sender transmitted it.
- **D-Bus accepted**: the head unit's local send returned successfully. This
  proves delivery to the local service boundary only. It does not prove that
  MICOM accepted the pulse, that a bus carried it, or that anything moved.

A local return and a passive stock frame are not sufficient on their own to
claim physical success. The steering-wheel failure below is the worked example:
the send returned and the indicator stayed off.

## Head-unit command boundary

Every tested climate action is a stock MICOM receive record, not a raw socket
write. The records are delivered to the stock service
`com.lge.car.micom` at object `/Can`, interface `com.lge.car.micom.can`,
method `SetCANMicomRecv`, signature `ay`, using the stock `CANService`
wrapper at `/rw_data/battery/bin/CANService`.

Each argument is an 11-byte record in the form
`id-high, id-low, dlc, eight data bytes`. Climate records use CAN ID `0x049F`,
so every record below begins `04 9F 08`.

Stock button captures show a short assertion followed by a release. The
implemented adapter sends one assertion, holds it for 120 ms, then sends one
release. The release must be attempted even if the caller disconnects after
the assertion, or the stock control can remain asserted. The common release
data is `f0f000f0fccc0f0f`, giving the full 11-byte release
`04 9F 08 F0 F0 00 F0 FC CC 0F 0F`.

## Relative fan and temperature records

These four records drive relative stepping. The last byte of the assertion
selects the action; the release is identical in all four cases.

| Action | Assert record | Release record |
| --- | --- | --- |
| Fan Up | `04 9F 08 F0 F0 00 F0 FC CC 0F 07` | `04 9F 08 F0 F0 00 F0 FC CC 0F 0F` |
| Fan Down | `04 9F 08 F0 F0 00 F0 FC CC 0F 0B` | `04 9F 08 F0 F0 00 F0 FC CC 0F 0F` |
| Temperature Up | `04 9F 08 70 F0 00 F0 FC CC 0F 0F` | `04 9F 08 F0 F0 00 F0 FC CC 0F 0F` |
| Temperature Down | `04 9F 08 B0 F0 00 F0 FC CC 0F 0F` | `04 9F 08 F0 F0 00 F0 FC CC 0F 0F` |

The eight-byte payloads here match the passive stock mappings already
published in the fan and temperature capture notes. Relative records step one
level per assertion; they carry no absolute target value.

## Vent direction records

Every vent direction shares the prefix
`04 9F 08 F0 F0 00 <mode> FC CC 0F 0F`. The mode byte at position 6 selects
the direction, and all six values below were confirmed physically from the
head-unit command path:

| Displayed mode | Mode byte | Eight-byte `0x049F` payload |
| --- | --- | --- |
| Face/Main driver vent | `10` | `f0f00010fccc0f0f` |
| Face + Feet | `20` | `f0f00020fccc0f0f` |
| Feet only | `30` | `f0f00030fccc0f0f` |
| Windshield + Feet | `40` | `f0f00040fccc0f0f` |
| Windshield + Feet + Face | `90` | `f0f00090fccc0f0f` |
| Windshield only | `A0` | `f0f000a0fccc0f0f` |

`10`, `20`, `30`, `40`, `90` and `A0` form the complete mode set observed on
this unit. Non-listed values have not been tried and are not claimed.

## Seat and switch results

Front-seat controls use the `0x4A2` payload family. Passenger values occupy
the low nibble of byte 5 and driver values the high nibble; the release
payload recorded from stock is `0000fff3ffffff00`. The owner confirmed these
physical transitions from head-unit commands:

| Control | Physical result |
| --- | --- |
| Passenger heat on / off | Indicator on / off |
| Passenger ventilation on / off | Indicator on / off |
| Driver heat on / off | Indicator on / off |
| Driver ventilation on / off | Indicator on / off |

One passenger-ventilation trial was inconclusive until a stock on/off cycle
established a clean off baseline. A subsequent single On command changed the
indicator, and a single Off command returned it. The later result supersedes
that trial.

The owner also confirmed Sync off/on, Heat on/off, A/C off/on, Driver Only
on/off and the Climate Off switch. The Auto trial began with Climate Off; one
Auto command returned Climate on at its lowest Auto level, and successive
commands stepped through level 3, then 2, then 1. The Auto record is the
shared payload `f0f000f07ccc0f0f`, so the receiver keeps the Auto step state
internally; the payload does not encode the resulting level.

## Steering-wheel heat failure

The stock capture produced two `0x4BF` candidates without a decoded state
field. A head-unit command built from the candidate path returned locally.
The steering-wheel heat indicator stayed off.

**Physical actuation did not occur.** This control is unqualified and must not
be reported as working. The next attempt needs an isolated stock on/off
capture and an independent state readback before another pulse.

## Independent CAN confirmation

Receive-only comma source 5 evidence supplies the readback for fan and
temperature:

- `0x384`'s fourth data byte tracks the displayed fan level plus one. A full
  owner-run 1 → 8 → 1 sweep moved it through `02 → 09 → 02`, and the
  Connect 0.76.28 steps moved it as expected.
- `0x380` carries a setpoint-like value where `C = 14 + code/2`. The owner's
  17 → 27 → 22 °C sweep and the Connect steps both fit this mapping.

Connect 0.76.28 live results, all dispatched over the existing local HTTP
control surface and read back independently by CAN:

| UTC | Action | HTTP dispatch | Physical result | CAN readback |
| --- | --- | --- | --- | --- |
| 11:35:54 | Fan Up | 200, dispatched | Unreported at the time | `0x384` level change |
| 11:37:50 | Temperature Up | 200, dispatched | Later reported 22.0 → 22.5 °C | pending at the time |
| 11:38:22 | Fan Up | 200, dispatched | Owner: level 3 → 4 | `0x384` step |
| 11:38:59 | Temperature Up | 200, dispatched | Owner: 22.5 → 23 °C | `0x380` step |
| 11:39:21 | Fan Down | 200, dispatched | Owner: level 4 → 3 | segment 200: fourth byte `05 → 04` |
| 11:39:21 | Temperature Down twice | 200 each | Owner: 23 → 22 °C | segment 200: `12 → 11 → 10` |

Segment 199 independently records Temperature Up (`0x380` code `10 → 11`) and
Fan Up (`0x384` fourth byte `04 → 05`). Segment 200 independently records the
restoration: the second Temperature Up (`11 → 12`), Fan Down (`05 → 04`) and
the two Temperature Down steps (`12 → 11 → 10`).

| Segment | SHA-256 |
| --- | --- |
| 199 | `034f2e24b0be95169b65ae759aa4f2197c5048e8dd5a712e14569777b39f314f` |
| 200 | `76050aa91c4a080d08d00ed50949c19b60c1e5a17d97ba448733d617fbc7e607` |

The owner confirmed the final dashboard read fan level 3 and 22 °C, matching
the segment 200 readback. `vehicle_changed` in the HTTP response was false on
every command even where the owner confirmed the change; that field is not a
physical readback and must not be treated as one.

Raw comma `rlog` segments containing unrelated vehicle traffic are retained
outside Git. Only the frame mappings and digests above are published.

## Not established

- Steering-wheel heat does not actuate; its candidate path is unqualified.
- Off-vehicle climate over Wi-Fi or WAN is unresolved. The stock remote
  `airCtrl` field sits inside an absolute climate-start request that also
  enters the vehicle wake and power-conditioning path. The recovered evidence
  does not show it reaching an outbound blower record, so no off-vehicle
  climate control is claimed.
- Long-duration stability, behaviour after a distinct cold boot, and
  behaviour across ignition transitions have not been tested for these
  controls.
- Seat and vent tests ran with the vehicle available and powered. They do not
  establish availability in other ignition states.

## Reproduction

1. Confirm Home and the stock navigation app are running, root is still
   read-only, and the unit is not under abnormal CPU or memory pressure.
2. Read the current climate dashboard without changing it.
3. Send exactly one assertion/release pair for one control and preserve the
   local dispatch result.
4. Ask the owner to report the physical display or indicator. A local return
   alone is not acceptance.
5. Stop on an unexpected control change, an indicator that does not follow, a
   process loss, or a root mount change.

## Related evidence

- `COMMA-FAN-PASSIVE-20261213.md`
- `COMMA-SEAT-STEERING-PASSIVE-20261213.md`
- `COMMA-CLIMATE-BUTTONS-PASSIVE-20261213.md`
- `COMMA-TEMPERATURE-PASSIVE-20261213.md`

## Connect 0.76.29 field update

Connect 0.76.29 adds six named live actions for the six vent mode bytes in
the table above. Its package was installed over 0.76.28 without changing
Home, AppNavi, root mount mode or wired SSH. In a camera view of the stock
Climate screen, one `climate.vent_face` action changed the airflow graphic
to Face, and one `climate.vent_windshield_feet` action returned it to the
previous Windshield + Feet graphic. Both actions had local HTTP completion
receipts, which are recorded separately from the visible screen changes.
The other four new actions have exact-record source tests and earlier
owner-attended direct-MICOM physical qualifications, but were not re-pressed
unattended on this build.

The owner intentionally kept the vehicle on during a read-only service
snapshot. Stock status showed ACC and engine on. The WiFi radio remained
associated to its hotspot, while `wlan0` had no IPv4 address or default route
after a lost DHCP lease. Neither off-vehicle availability nor WAN climate
start is established by this field update.

### WiFi recovery observation

One reassociation through the existing station owner completed a fresh WPA
handshake. The running single DHCP client later rebound its prior hotspot
IPv4 lease. A temporary address test made no change because DHCP had
already installed the address. The default route selected `wlan0`; one
public ping, DNS resolution and one outbound TCP connection succeeded.
Global SSH Connect then listed the head unit online and completed an MCP
SSH command as root. This establishes WiFi Internet and Global SSH on this
boot. It does not establish their availability with the vehicle off.

## Stock remote-climate request audit, 2026-12-13

Static analysis of retained TmsRemoteApp and MOFManager binaries found that
`/evc/startFATC` uses a 0x430-byte inbound request frame with discriminator
`0x0b`, client `0x26b` for start and `0x26c` for stop. The JSON dispatcher
expects `uri` and an object `body`; the seat heater states are in
`seatHeaterVentInfo`, while seat commands are in a distinct `seatHeaterVentCMD`
object. Connect 0.76.30 corrects its local, unsent frame builder for those
structural findings. Its agent was **not** installed on the vehicle during this
audit; the live installation remains 0.76.29. No genuine factory remote-climate
request or vehicle-off actuation has been captured. The owner has left the
vehicle on, so WiFi availability after shutdown and off-car WAN climate remain
unverified.

## 2026-12-13 post-install state check

After the Connect 0.76.29 vent release, a read-only current-state checker
(1.4.11) passed all 16 local contracts on the head unit: current SCOURGE
6/6 coordinator status, WiFi association and address, one Home and one
country-12 AppNavi, wired SSH listeners, Global SSH service, exact Connect
agent/launcher/receipt, boot overlay and its live capability catalogue.
A fresh 1920×720 compositor frame visibly showed the stock Climate page;
backup wired SSH separately authenticated as root. These checks do not
substitute for the earlier owner-observed physical climate and Map results.

The WiFi station once remained associated after losing its DHCP lease, leaving
no usable WAN route while the DHCP client kept running. One reassociation
allowed the existing client to obtain a lease again; WiFi routing, DNS and
Global SSH then worked. The precise hotspot-side failure is unproven. A
bounded recovery watchdog is being developed offline and is not part of the
installed release.

### Later WiFi recovery update

The private Ioniq-5 branch now contains a tested, single-flight lease
watchdog. A small, additive systemd timer was installed on the head unit
without replacing its existing WiFi owner or changing wired SSH. At
installation, the timer was active and enabled, two one-shot runs exited
successfully, the Juicy Interwebs DHCP lease remained present, and root was
returned read-only. A naturally occurring lease stall and cold-boot recovery
are not yet qualified. Exact transfer hashes, command and rollback are kept
in the private `docs/firmware/WIFI_LEASE_RECOVERY_AUDIT_20261213.md`.

### Off-vehicle probe prepared

The existing one-shot, read-only availability probe was rebuilt, tested and
staged on the head unit. Its vehicle-on baseline found WiFi associated,
Connect 0.76.29 with relay online, stock TmsRemoteApp and MOFManager present,
and root read-only. The fresh stock status still reported ACC and engine on.
No vehicle-off state, WAN wake, remote climate actuation or physical response
was established. The exact binary hash and transfer receipt are retained in
the private off-vehicle probe record.
