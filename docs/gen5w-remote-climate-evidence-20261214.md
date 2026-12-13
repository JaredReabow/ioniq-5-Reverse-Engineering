# Remote climate start/stop evidence grade

Read-only static analysis of the EU 260128 Gen5W firmware found a legacy
remote-climate start/stop route. `MOFManager` recognises
`/evc/startFATC` and `/evc/startFATC/stop`; the related client IDs are
`0x26b` and `0x26c`, and the queue frame is 0x430 bytes. The exact frame
type and downstream actuation path were disputed. A fresh disassembly of the
pinned `MOFManager` and `TmsRemoteApp` binaries identifies the MOF FATC
producer's type as `0x0b` at `0x1733a3`. `TmsRemoteApp` checks that type at
`0x19b476`, the `0xc8` status class at `0x19bb4d`, then calls the URI
dispatcher at `0x19bbc3`. Type `0x11` enters `RECV_MQTT_RSP` and an adjacent
response JSON reader. The [no-network VM trace](https://github.com/JaredReabow/gen5w-connect/blob/main/docs/reverse-engineering/CLIMATE_VM_TRACE_2026-12-14.md)
received a synthetic `0x11`/`0xc8` frame; it did not prove a program
counter at the dispatcher or handler execution. The static branch and VM
observations therefore still need an exact frame/PC reconciliation.

The [CCAN emitter audit](https://github.com/JaredReabow/gen5w-connect/blob/main/docs/reverse-engineering/CLIMATE_MICOM_EMITTER_2026-12-14.md)
traces the `0x0587`/`0x039B` `SetCCANMicomRecv` records to the RSC
start/stop object. A direct FATC-handler call to that emitter was not found.
Do not treat those records as a proved result of `/evc/startFATC`.

This is **static evidence**, not a working remote-climate receipt. No
genuine `/evc/startFATC` frame or physically verified vehicle-off start
was found in retained captures. The exact accepted header/body values and
resulting MICOM bytes remain unknown. Earlier type-`0x0b` and FATC-to-CCAN
claims of accepted actuation are not established; neither type should be
sent to the vehicle based on these notes alone.

The owner physically confirmed a different local MICOM path for fan,
temperature, seat heat/ventilation, Sync, Heat, A/C, Driver Only, Climate
Off, Auto, and vent directions with the car on. Steering-wheel heat did
not visibly actuate. These results do not prove the remote start/stop path
or powered-off climate operation. The next test requires a genuine
remote-climate request and passive queue, CAN, status, and physical-result
capture in an attended parked vehicle.
