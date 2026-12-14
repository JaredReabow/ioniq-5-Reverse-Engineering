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
only, its temporary archives were removed, and AppSDS has not yet been
started. This prepares an isolated TLS handshake test; it does not change
the voice or traffic behavior in the vehicle.
