# Gen5W AP and cellular registration boundaries — 2026-12-15

## SCOURGE access-point mode

The saved capability list advertises AP and managed interface combinations. A guarded interface-only trial created and removed an AP-type virtual interface while the WiFi station stayed connected. A later same-boot create failed with `ENODEV` and a driver `Multi p2p not supported` diagnostic. No authenticator, beacon, DHCP server, address, or route was left active. This does not demonstrate a repeatable AP path. The UI should continue to show AP as unavailable until boot-pinned driver evidence and a station-preserving recovery path justify another trial. The existing station Internet connection and wired recovery SSH remain the priority.

## OEM cellular registration

A filtered read-only oFono checkpoint showed the modem powered and online, SIM present, LTE registration `searching`, and two Internet contexts inactive. WiFi is the Internet default route; the wired route remains separate. Neither a registration reject code nor an explanation for continued search was captured. Inactive data contexts and a historical interface-name constraint do not establish why network registration is searching. No APN, context, radio, route, or service setting was changed.

The smallest next diagnostic is one current-boot read-only registration event filtered to status and a standardized reject/cause code, excluding SIM, operator, cell, APN, credential, and raw modem payload fields. Without that evidence the cause remains unknown.

These are evidence decisions, not claims that AP mode or OEM connected services are working.

A bounded read-only check of the most recent 500 current-boot oFono journal records found no standardized registration/NAS reject-cause match. This is a limited log result; it does not establish the cause of continued searching. No raw journal lines or identifiers were retained.
