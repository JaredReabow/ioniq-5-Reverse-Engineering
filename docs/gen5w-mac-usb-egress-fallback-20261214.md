# Gen5W Mac USB internet fallback, live receipt

When the saved WiFi hotspot was absent, the head unit kept a stale WiFi
default route and resolver despite reporting no wireless link. Its Global
SSH agent process was active, but the relay roster showed it offline.

The M1 Mac already had a working `10.42.0.2/24` USB Ethernet link to the
head unit at `10.42.0.1`; both wired root SSH listeners worked. A temporary,
source-restricted PF NAT child anchor on the Mac, IP forwarding, a lower
metric head-unit default via that USB link, and a temporary DNS override
restored a route to the internet. Initial probes still failed because the
head unit's owner USB iptables chains explicitly dropped all non-SSH traffic.
Two temporary rules allowed only outbound traffic from the head unit on that
interface and established replies. Existing SSH rules and the connected
`10.42.0.0/24` route were not altered.

A single numeric ping and bounded DNS lookup then succeeded. Global SSH's
roster changed to online/ready, and an MCP SSH command returned UID 0.
Backup wired SSH still returned UID 0; Home and AppNavi were running and
root remained read only. The stock BlueLink Settings screen separately
displayed Enrolled and All services with Offline mode unchecked. That UI
state does not establish an OEM backend session: the existing MOF trace still
has an invalid token sentinel and `TIS=false`.

This fallback is session-level and depends on the Mac. Its metric-50 route
will continue to outrank WiFi if the saved hotspot later returns. Restore
the original DNS and remove that exact route and the two temporary iptables
rules before taking the Mac away or switching back to WiFi; release only the
PF enable token and child anchor created for this transaction. The private
repository has the full command sequence, rollback order, and receipts in
`docs/firmware/MAC_USB_EGRESS_FALLBACK_20261214.md`.

At the later 08:53 UTC revisit, Global SSH still reported online/ready and
the head-unit supplicant remained `SCANNING`. Its saved list contained
`Juicy Interwebs`, but none of twelve current radio results had that SSID.
The installed WiFi page version 1.0.11 had already rendered its scan UI and
nearby networks; this result calls for hotspot availability before another
association test, not a speculative page rewrite.

A possible hidden hotspot was checked with a runtime-only directed scan:
the saved supplicant profile's `scan_ssid` was changed from 0 to 1 and a
reassociation requested. After ten seconds the radio still reported
`SCANNING`, no link, and no target SSID. The flag was restored to 0; the
persistent station-config hash and the running Home/AppNavi processes were
unchanged. This bounded attempt did not establish a target association.
