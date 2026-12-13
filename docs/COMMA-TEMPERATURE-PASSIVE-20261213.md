# Passive stock Climate temperature capture — 2026-12-13

The owner changed the stock Climate setpoint **17 → 27 → 22°C** while
a comma 3 logged CAN source/bus 5 receive-only. No CAN command was sent.

CAN ID `0x49F` carried short button-like pulses:

| Action | Assert payload | Release payload |
| --- | --- | --- |
| Temperature Up | `70f000f0fccc0f0f` | `f0f000f0fccc0f0f` |
| Temperature Down | `b0f000f0fccc0f0f` | `f0f000f0fccc0f0f` |

An independent ID `0x380` changed once per visible press. Bytes 3–6
(zero-based) repeat a numeric setpoint code. Against the owner's
displayed endpoints, **°C = 14 + code/2**: `0x06` = 17°C, `0x1A` =
27°C, and `0x10` = 22°C. Nine visible Up presses moved the code
`0x06 → 0x0F`. The next **8.791 seconds** were absent at a log-segment
boundary, and the first retained state was `0x1A`; 11 intermediate
half-degree steps are inferred, not directly captured. Ten visible
Down presses then moved `0x1A → 0x10`, exactly matching 27 → 22°C.

The original comma segments were retained privately on the owner's M1
and SHA-256 checked against their source:

| Route segment | SHA-256 |
| --- | --- |
| `0000055a--77d36d691c--108` | `5c615dbec3826ff51f7e7bf3e727909c44d107d4c029dbe1db2048db24ce898d` |
| `0000055a--77d36d691c--109` | `6a8d14835031972adf18e7bac30abb92a177737652d14ef7a162b62d4cffff72` |

These are button-path and setpoint-state observations, not proof of a
remote transmit route. The originating controller, target bus, and
transmit constraints need qualification before a live Connect control.
