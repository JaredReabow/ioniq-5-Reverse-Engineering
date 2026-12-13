# Passive IONIQ 5 fan-button capture — 2026-12-13

The owner operated the factory fan controls in a parked vehicle while a
comma 3 recorded CAN traffic. No CAN command was transmitted from the
comma, ELM327, or head unit. The displayed fan sequences were **1 → 2 → 1**
and **1 → 2 → 3**.

On comma CAN source/bus **5**, ID `0x49F` carried a short 8-byte payload
with final byte `07` during Up, `0B` during Down, and `0F` after release.
ID `0x384`'s fourth data byte followed the displayed level plus one
over levels 1–3 in both initial trials:

| UTC | Physical press | `0x49F` data | `0x384` fourth byte after press |
| --- | --- | --- | --- |
| 08:27:50.364 | Up, 1 → 2 | `f0f000f0fccc0f07` | `03` at 08:27:50.374 |
| 08:27:51.043 | Down, 2 → 1 | `f0f000f0fccc0f0b` | `02` at 08:27:51.043 |
| 08:33:09.901 | Up, 1 → 2 | `f0f000f0fccc0f07` | `03` at 08:33:09.908 |
| 08:33:12.487 | Up, 2 → 3 | `f0f000f0fccc0f07` | `04` at 08:33:12.501 |

The release data was `f0f000f0fccc0f0f`. The other `0x384` bytes
changed but are not decoded. ID `0x47F`, whose generic DBC labels name
HVAC touch buttons, stayed constant during these physical presses; an
earlier apparent ID `0x4A3` level match failed to repeat. Neither is a
qualified fan signal from these trials.

The stock Climate slider also generated the same `0x49F` Up pulse for
the owner's displayed **3 → 4** move at 09:05:39.479 UTC and **4 → 5**
move at 09:09:35.388. In each case `0x384`'s fourth byte advanced one,
from `04 → 05` and `05 → 06` respectively. A later attended
**1 → 8 → 1** sweep recorded seven Up pulses (09:32:03.114–11.344)
followed by seven Down pulses (09:32:13.265–20.389). The `0x384`
fourth byte traversed `02 → 03 → 04 → 05 → 06 → 07 → 08 → 09`
and back to `02`. This confirms the passive mapping across all eight
displayed levels, including the stock screen path.

A system `dbus-monitor` filter did not show the slider's method call,
but also failed to show a known test method call. The empty monitor
output cannot establish that the slider made no D-Bus call. Candidate
stock MICOM records `0x057B` and `0x04EF` were not seen on comma bus 5
during the 3 → 4 move; runtime routing remains unverified.

Original compressed `rlog.zst` segments were preserved outside Git
on the owner's M1 and checked against comma-side SHA-256:

| Route segment | SHA-256 |
| --- | --- |
| `0000055a--77d36d691c--9` | `eb0ae7be57f81f0ad7d072e66d6ce7cd187f87ecbc14cd49f0a8b7c2089261e7` |
| `0000055a--77d36d691c--14` | `7c99845e98859964965861da2f6b416b69933e65ba11dc52651ecac90a7c9861` |
| `0000055a--77d36d691c--47` | `ec162b35ec10374a392df796613dbce7a88a14ca4b51c6dc253071851dfea314` |
| `0000055a--77d36d691c--51` | `e9143ce8bccdec7a11b6c264ec81f69f4c9ec614423e072f4b1b1ea0c888c0c7` |
| `0000055a--77d36d691c--70` | `afe59fc4014135f928b5076b5b66613d8d915b784029abf1f8ec0a52761e4aa4` |
| `0000055a--77d36d691c--71` | `07dcb933a14e8857ec1268b840f69ce286738d3d439a1294646e961b20febb53` |
| `0000055a--77d36d691c--73` | `4d785f2507b7bfc266bc16af7228fe8f6dd22d10ad94428a85091d08e8195dfe` |

The owner's switched USB ELM327 could passively see diagnostic CAN ID
`0x738` in HS/500 kbit/s mode, but focused `0x56A` and `0x4A3`
monitors saw no frames. It did not capture these comma bus-5 fan signals.

This is a **repeatable passive observation**, not a demonstrated remote
fan actuator. The installed Connect 0.76.27 fan adapter does not dispatch
vehicle commands. A head-unit route to transmit `0x49F` on the relevant
bus remains unproven. Any later actuator test needs separate bus routing
and transmit safety review, a short attended Up pulse, and independent
`0x384` level confirmation.
