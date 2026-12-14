# Gen5W tailgate control trace, 2026-12-14

An attended parked-vehicle test established that a head-unit MICOM request with bytes `04 A1 08 FF FD FF FF FF FF FF FF` physically opened the powered tailgate. The call used `com.lge.car.micom.can.SetCANMicomRecv` on the system D-Bus. A request with `FC` in the same field returned from D-Bus but did not close it. A `FE` candidate also failed to close it. Repeating the `FD` Open request ten times over about two seconds while the tailgate was open did not act as a close toggle.

The owner then held the normal tailgate button and confirmed that it closed and latched. A simultaneous `dbus-monitor --system "path=/Can"` capture contained no vehicle event. The successful physical close cannot be attributed to any of the remote payloads.

Receive-only Comma 3 logs covering that physical close showed bus-5 CAN ID `0x3A6` stable at `5A7142102B100006` for about 51 seconds, then changing from 02:56:15 to 02:56:20 UTC:

| UTC | Payload |
| --- | --- |
| 02:56:15.050 | `398141102B100006` |
| 02:56:15.551 | `C69140102B100006` |
| 02:56:15.981 | `52A1401043100006` |
| 02:56:19.853 | `F341401013100006` |
| 02:56:20.054 | `C651421013100006` |
| 02:56:20.525 | `A96142100B100006` |

The last payload persisted through 02:57:23.990 UTC. Byte 4 moved `2B → 43 → 13 → 0B`, consistent with a closing state transition, but one observed event does not prove each state's semantics. No `0x4A1` or `0x318` frames occurred on the captured buses. This capture contains state feedback, not the physical close command. Identifying the command requires a receive-only body/PTGM bus or pre-gateway IHU-to-MICOM capture.

The two Comma log segments were preserved on the Comma. Their SHA-256 hashes are `7223db4b27f6c806fbfeb40bca394f17c39f8cc608855fc1a3fea2b31ed0309c` and `3cf3975cba0166264245dc7e3f00d8eeb3f0dc7f62756692e56233f4a1cfae17`. The private repository contains the full test receipts and recovery context.
