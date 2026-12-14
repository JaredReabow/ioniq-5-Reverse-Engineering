# Attended light and paddle CAN capture, 2026-12-14

The owner performed this sequence while the Mac recorded the head-unit
system D-Bus `/Can` path and the Comma 3 retained its normal receive-only
CAN logs: high beam on/off; left indication on/off; right indication on/off;
hazards on/off; left paddle press/release; right paddle press/release.
Recording began at **03:09:51 UTC**. The owner reported completion before
the 90-second head-unit capture expired. No CAN frame was transmitted by
the recorder and no vehicle control was commanded by this procedure.

The head-unit capture at
`transfers/captures/20261214/lights-paddles-live/micom-can-dbus.txt`
is 158 bytes, SHA-256
`7e67792754b5114ff1dd893b5db3edf381085b215b8dcf1d7247c032a6fa3dbb`.
It contains only `NameAcquired`, with no physical-control `/Can` event.
The exact task-owned orphaned `dbus-monitor` was stopped afterward.

Comma segments were copied to
`/data/media/0/diagnostics/lights-paddles-20261214/` and verified:

| Segment | SHA-256 |
| --- | --- |
| `128.rlog.zst` | `bab9e28df934e04ba70565578f62d8d265a4330014178fbd753049bd1e26d81d` |
| `129.rlog.zst` | `6b09e8b462825a8a235874319d527ab58e36c7bef9e9d03d83fedae86bea07b5` |
| `130.rlog.zst` | `84c7cf856a35ec7581326603bb8bc77d1d0721e0d9b025e52372a3114289d978` |

Times below come from segment 129's embedded clock with a 0.401-second
Comma offset correction, estimated accurate to about 3 ms.

| Control | CAN ID | UTC on → off | Decoded transition |
| --- | --- | --- | --- |
| High beam | `0x3C1` | 03:09:58.836 → 03:09:59.908 | `HIGHBEAM_BACKWARD: 1 → 0` |
| Lamp response | `0x417`, `0x41A` | 03:09:58.868/.876 → 03:09:59.926/.937 | Named `LOW_BEAM_ON: 0 → 1 → 0` on both |
| Left indicator | `0x3C1` | 03:10:01.110 → 03:10:02.520 | `LEFT_BLINKER: 1 → 0` |
| Right indicator | `0x3C1` | 03:10:03.790 → 03:10:05.661 | `RIGHT_BLINKER: 1 → 0` |
| Hazards | `0x413` | 03:10:06.891 → 03:10:08.992 | `LEFT_STALK` and `RIGHT_STALK: 0 → 1 → 0` |
| Left paddle | `0x1CF` | 03:10:10.154 → 03:10:11.454 | `LEFT_PADDLE: 1 → 0` |
| Right paddle | `0x1CF` | 03:10:12.454 → 03:10:13.876 | `RIGHT_PADDLE: 1 → 0` |

`0x3C1` is the clearest physical stalk input. `0x1CF` carries paddle
inputs. `0x413`, `0x417`, and `0x41A` predominantly broadcast body/lamp
state; `0x413` also pulses `LEFT_LAMP` and `RIGHT_LAMP` for indication.
No separate hazard switch frame was identified in this capture. Segment
130 showed all these decoded signals returning to zero.

The receiver saw physical input and response frames, not a demonstrated
head-unit-to-body command path. Raw payload bytes change continuously
with counters and checksums; the named DBC signal transitions are the
supported result. These IDs must not be presented as proven remote
actuation commands. A capture on the body control path upstream of its
gateway is needed before implementing remote light or paddle commands.
