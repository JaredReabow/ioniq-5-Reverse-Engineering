# Passive stock Climate button capture — 2026-12-13

The owner operated Sync, Heat, A/C, Driver Only, Climate Off, Auto, and
six vent directions while a comma 3 passively logged CAN source/bus 5.
The owner corrected the vent sequence after a mistaken press; the first
vent section is not used for mapping.

Short assert/release pulses aligned in order with the first controls:

| Reported control pair | CAN ID | Assert payloads in order |
| --- | --- | --- |
| Sync off/on | `0x4A0` | `ffff03f70000ffff`, `ffff03fb0000ffff` |
| Heat on/off | `0x41D` | `030003003700e000`, `030003003300e000` |
| A/C off/on | `0x49F` | `f0f000f0fc0c0f0f`, `f0f000f0fc4c0f0f` |
| Driver Only on/off | `0x41D` | `030003003d00e000`, `030003003c00e000` |
| Climate Off candidate | `0x49F` | `f00000f0fccc0f0f`, then `f0f000f0dccc0f0f` |
| Auto 3→2→1 candidates | `0x49F` | `f0f000f07ccc0f0f` three times |

These labels are **timing correlations**, not decoded vehicle-state
feedback. A mistaken vent press also produced the repeated Auto
candidate payload, so that value is not unique to Auto.

The corrected vent-only run (09:57:52–09:58:48 UTC) generated pulses at
IDs `0x4B9`, `0x4A0`, `0x41D`, `0x49F`, and `0x4BF`. The first two
different `0x49F` values are provisional mode candidates, while the
last three `0x49F` asserts are identical. This capture cannot map all
six directions one-to-one or establish actuator-side state. Short
segment-boundary gaps also limit completeness.

The completed comma logs were retained privately on the owner's M1;
their SHA-256 matched the originals:

| Route segment | SHA-256 |
| --- | --- |
| `0000055a--77d36d691c--98` | `7b73e035b702ca51d3055244142f7f93e86d9157b2c4b0814bf0518e12b52043` |
| `0000055a--77d36d691c--99` | `93e3cd257efdecc3d0a2d7c5a571882625d8c92798ec9fb1969f84570ebdaf7e` |
| `0000055a--77d36d691c--100` | `4d57a1b797a95c0a9bede198a23201fd2a4d2f00bbd547399b4b53e8510e7dff` |

No CAN command or head-unit change was made. A remote implementation
requires exact bus and transmitter identification and independent
state readback; these request-like frames are insufficient by themselves.
