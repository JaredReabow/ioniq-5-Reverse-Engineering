# OEM online services over working WiFi: evidence boundary

Date: 2026-12-15. This is a read-only diagnostic result, not an OEM service
activation or a vehicle-control test.

On the physically booted head unit, WiFi was the default Internet route and
`example.com` resolved. The configured EU voice, MCP and connected-service
names each returned no IPv4 address through the current resolver. The head
unit's root filesystem remained read-only. The check did not initiate a stock
voice or traffic request, so a snapshot without a port-8004 TCP socket does
not prove what would happen during such a request.

Public SCOURGE Weather and NSW Traffic use independent Internet endpoints.
Their success establishes WiFi transport for those apps, not Hyundai OEM
voice, traffic, credentials, account provisioning or vehicle activation.
Changing the default route cannot make an unresolved configured hostname
usable. The current evidence does not justify a guessed hosts entry, DNS
override, substitute regional endpoint or proxy as an OEM fix.

Hyundai Australia's [Bluelink overview](https://www.hyundai.com/au/en/owning/bluelink)
and [FAQ](https://www.hyundai.com/au/en/owning/bluelink/bluelink-faqs-and-app-questions)
describe the Australian product's embedded modem/SIM and mobile data
arrangement. They do not establish the imported EU unit's provisioning or
whether its stock clients can use general WiFi. The useful next input is an
authentic region-compatible service configuration or authorized activation
path, followed by a bounded observation of an ordinary stock request.

The private implementation repository has a read-only metadata probe with
local fixture tests, an explicit 3-second limit for each resolver query, and
an optional TCP-state sampling window. It records no payloads or credentials
and sends no OEM application request. DNS queries themselves are disclosed.
The probe was also streamed over wired SSH without installation for a
one-sample physical check: the three configured names returned no IPv4
records, a public control name resolved, root remained read-only, and no OEM
port socket appeared in that instantaneous sample. The command exited 0.
