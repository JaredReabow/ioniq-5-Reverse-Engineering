# Remote climate start/stop evidence grade

Read-only static analysis of the EU 260128 Gen5W firmware found a legacy
remote-climate start/stop route. `MOFManager` recognises
`/evc/startFATC` and `/evc/startFATC/stop` and sends a 0x430-byte frame
to `/mof_rcs_recv_q` with inbound type `0x0b`, client `0x26b` or `0x26c`,
URI, and JSON body. `TmsRemoteApp` parses that frame and has a branch that
builds CAN 0x0587 and 0x039B records through
`com.lge.car.micom.can.SetCCANMicomRecv(ay)`.

This is **static evidence**, not a working remote-climate receipt. No
genuine `/evc/startFATC` frame or physically verified vehicle-off start
was found in retained captures. The exact header/body values and final
MICOM bytes remain unknown. Earlier notes that called the inbound type
`0x11` are superseded: `0x11` belongs to the MQTT-response branch.

The owner physically confirmed a different local MICOM path for fan,
temperature, seat heat/ventilation, Sync, Heat, A/C, Driver Only, Climate
Off, Auto, and vent directions with the car on. Steering-wheel heat did
not visibly actuate. These results do not prove the remote start/stop path
or powered-off climate operation. The next test requires a genuine
remote-climate request and passive queue, CAN, status, and physical-result
capture in an attended parked vehicle.
