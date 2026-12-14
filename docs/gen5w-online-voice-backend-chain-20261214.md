# Gen5W online voice routing evidence

Read-only analysis on 2026-12-14 traced the stock online voice endpoint from MOFManager's regional `WSH.host`, `WSH.port` and `WSH.ssl` values, through AppVH's server-info response and `S.SERVER.URL/PORT` variables, to AppSDS's WebSocket client. `prd.eu-voice.hyundai.com` appears in MOFManager's backend table at file offset `0x20357e`; it is not embedded in AppSDS. AppVH adds `/vars_onecloud` to the selected host. A retained service trace showed the resulting URL.

A hostname-level DNS or `/etc/hosts` override is the only identified reversible runtime route to an owner-controlled endpoint without changing AppNavi, SSH or the stock voice binaries. It cannot change the configured port, path or protocol. An override has **not** been installed. AppSDS's TLS trust behavior and the server response schema for `/vars_onecloud` remain unproven, so this evidence does not establish working online voice or traffic services.

The unit-specific offsets, hashes and next experiment are recorded in the private Ioniq-5 repository's `docs/firmware/VOICE_BACKEND_CHAIN_20261214.md` on `codex/replay-runbook-20261214`.

An offline AppSDS follow-up found OpenSSL's default trust-path strings and
libwebsockets certificate-verification callbacks, but did not establish the
connection's self-signed or hostname-check flags. The exact x86-64 client
could not be run in the existing macOS arm64 environment, so no TLS handshake
was tested. The hosts override remains a conditional design, not a working
connected service.

The exact stock AppSDS x86-64 binary and pinned vendor libraries have now
been staged on a separate x86-64 Linux machine. Hashes matched the head
unit and `ldd` reports no missing libraries. The head-unit copy was read
only, and its temporary archives were removed. This staging did not change
the voice or traffic behavior in the vehicle.

In a later isolated run, the exact AppSDS binary loaded its SmartVui library
and started its worker threads after the test environment supplied its
legacy loader path, stock library path and DLT FIFO. It then reported
missing voice resources. Three bounded runs made no socket connections and
sent no request to a local `/vars_onecloud` WebSocket listener. The stock
AppVH process normally supplies the server URL and port; AppSDS alone does
not dial. TLS trust and the response schema remain untested, and no DNS or
voice-service change was installed in the vehicle.

Retained stock traces confirm the runtime chain: encrypted regional server
configuration in MOFManager → AppVH `SERVERINFO` LP variables → AppSDS's
`wss://…:8004/vars_onecloud` connection. AppVH and AppSDS exchange this
information through SysV shared memory and semaphores. The retained trace
does not expose the setter's numeric message ID or shared-memory payload
layout, so the isolated client cannot yet be given a faithful notification.
The private `SERVERINFO_EXCHANGE.md` records the field set and a bounded
capture method for the next natural head-unit startup.

The VH↔SDS channel is Qt `QSharedMemory` under the stable key name
`SmartVuiCallHistoryList`. A live key file's device and inode reproduce
the observed SysV key exactly through `ftok(path, 'Q')`; its numeric key
changes across boots. Binary analysis pins the six-byte message header
and body offset, but not the server-information setter's message ID or
payload layout. Nine offline fixture tests cover the derived header and
key arithmetic. The retained log ring starts after the relevant boot
handoff, so no live voice-route change or reboot was made for this result.
