# Gen5W remote climate start: recovered target, unproven actuation

A read-only review of pinned stock TmsRemoteApp and MOFManager binaries found the `/evc/startFATC` and `/evc/startFATC/stop` request targets. Their fixed inline frame is 0x430 bytes, with type 0x11 and destination/client 0x26b for Start or 0x26c for Stop. The request enters MOFManager's `/mof_rcs_recv_q` queue; response handling uses `/mof_recv_q`, a PacketRes record, and a `/response/ack` path. Retained Connect source has a byte codec that constructs an **unsent** candidate frame.

The stock request parser names `igniOnDuration`, `defrost`, `airCtrl`, `heating1`, `airTemp`, `seatHeaterVentInfo`, and `frontWindowHeating`. The retained messages contain outbound vehicle-status JSON, not a genuine inbound `startFATC` request. Its accepted body values and MOF authorization response remain unverified.

Stock code references an IGN3 relay/TMU wake path for remote climate, but no retained trace shows a successful vehicle-off wake, FATC start, and release. No remote climate request was sent in this review. The separately confirmed fan and temperature controls operate with the vehicle on through MICOM; they do not prove vehicle-off remote start.

**Acceptance gap:** capture one genuine inbound request and its accepted acknowledgement, then observe a complete vehicle-off wake and physical climate transition. Queue delivery or a local acknowledgement alone is insufficient evidence of actuation.
