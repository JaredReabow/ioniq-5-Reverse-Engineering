# Passive seat and steering heat capture — 2026-12-13

During an owner-operated stock-control sequence on 2026-12-13, a comma 3
logged CAN source/bus 5 without transmitting. The owner cycled passenger
seat heat 3→2→1→off, passenger ventilation 3→2→1→off, then the same
driver sequence, followed by steering-wheel heat on→off.

CAN ID `0x4A2` carried 16 short assert/release pulses between
09:48:47.092 and 09:49:02.893 UTC, in the exact seat-control order.
The release data was always `0000fff3ffffff00`. The changing nibble of
byte 5 matched side and setting:

| Control | Level 3 | Level 2 | Level 1 | Off |
| --- | --- | --- | --- | --- |
| Passenger heat | `f8` | `f7` | `f6` | `f2` |
| Passenger ventilation | `f5` | `f4` | `f3` | `f2` |
| Driver heat | `8f` | `7f` | `6f` | `2f` |
| Driver ventilation | `5f` | `4f` | `3f` | `2f` |

All assert payloads had the form `0000fff3XXffff00`, with `XX` from
the table. Each assert lasted about 0.11–0.14 seconds and was followed
by a release. This is a strong **stock button-pulse correlation**. It
does not establish a remote sender or independent seat-state readback.

Two `0x4BF` pulses at 09:49:04.133 (`cf0701a98b031102`) and
09:49:17.763 (`ca0701a98bf91103`) align with the steering-wheel heat
on/off pair, but attribution is only medium confidence pending an
isolated confirmatory capture.

Original compressed comma segments were retained privately on the
owner's M1 and their SHA-256 values matched the comma originals:

| Route segment | SHA-256 |
| --- | --- |
| `0000055a--77d36d691c--89` | `46b9596a7b116df2263a4015741cf8985917335a88a6b9e819f3033d67285767` |
| `0000055a--77d36d691c--90` | `cf111df5a124f1c6c5cc08b9d4462995a1dddfb664607db4e94e407f59436ece` |

No CAN command was sent during this capture. A later actuator design
needs target-bus and frame-format qualification plus independent
physical-state feedback before these bytes can be used as commands.

## Steering heat follow-up after the failed control test

The later isolated steering capture did not contain the static payload
attempted from the earlier mixed segment. Observed `0x4BF` traffic repeated
with a changing last-byte counter and a changing first byte resembling a
checksum. Connect's steering-heat endpoint was only a simulation
acknowledgement, and the physical indicator stayed Off during the candidate
test. Attribution, target bus, frame construction and state readback remain
unqualified. The next capture must synchronize a stock steering heat On/Off
pair with exact press times, comma CAN, and the head unit's originating
request. Do not treat a local command acknowledgement as actuation.

## Installed comma bus map

A read-only check of the installed comma 3 (`/data/openpilot` revision
`4a553da`) decoded current `CarParams` as `HYUNDAI_IONIQ_5`, two safety
configurations and flags `10241`. The installed Hyundai `CanBus(cp)` returned
`ACAN=4`, `ECAN=5`, `CAM=6`; pandad adds four to the per-Panda local bus index.
The retained `CanData.src=5` `0x4BF` frames are thus on the second Panda's
local bus 1, called E-CAN by this installed openpilot configuration. This
names the logical observed bus; it does not prove the physical harness
conductor, sender, checksum or suitability of transmitting there. No CAN
frame was sent for this check.

## Rejected third-party 0x418 state label

The [Sterlingarcher2525 IONIQ 5 DBC](https://github.com/Sterlingarcher2525/ioniq5-can/blob/main/dbc/I5_with_torque_pids.dbc)
labels decimal ID 1048 (`0x418`) byte 2 as a steering heat On/Off state.
The retained comma segments 89, 90, 147 and 148 show `0x418` only on source 5,
with byte 2 fixed at `01`. In segment 90, the full payload was unchanged from
09:49:05.633 through 09:49:25.614 UTC, spanning the documented stock Off press
at 09:49:17.763. Its proposed state field therefore did not track the
observed transition and is not qualified as live feedback for this car.
Segments 147/148 do not contain an exact later stock On/Off bracket. The next
capture still needs two isolated stock cycles with exact press timestamps.

## Stock steering dispatcher and receive-only capture status

Static analysis of a retained stock AppHomeScreen binary found the steering
button's QML calls `setCANValueControl(E_SETTING_STEERING_WHEEL_HEATING, 1)`
on press and the same setting with `0` on release or cancel. A 200 ms fallback
release exists. The display reads `steeringWheelHeat2StepSta`. The numeric enum
and the resulting MICOM request bytes remain unverified.

Live interface introspection placed `com.lge.car.micom.can` at `/Can`; the
similar `/com/lge/car/micom` object did not expose the CAN interface. A bounded
30-second, receive-only monitor using the corrected `/Can` filter completed
with no targeted method calls during a quiet window. This proves the recorder
can run with a fixed budget, not that it will observe a genuine button press.
No frame or method was transmitted. The next step is one synchronized stock
On/Off press with passive MICOM and comma E-CAN captures, followed by physical
indicator confirmation. Until then, the steering control is unqualified.
