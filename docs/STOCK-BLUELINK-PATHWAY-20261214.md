# Stock Gen5W BlueLink pathway: evidence inventory

This report covers the EU 260128 Gen5W userspace observed on a rooted IONIQ 5
head unit. Australian navigation map data is a separate overlay. The stock
Hyundai service path and the owner's `gen5w-connect` clone are separate
implementations. This pass read retained binaries and one bounded live
process/queue snapshot. It made no vehicle or network change.

## Pathway

```mermaid
flowchart LR
  Cloud[Hyundai app and backend] --> MOF[MOFManager]
  OFONO[oFono network context] --> MOF
  MOF -->|remote-control queue| TMS[TmsRemoteApp]
  TMS --> MICOM[MICOM D-Bus and UART bridge]
  MICOM --> ECU[vehicle CAN / ECUs]
  MOF --> FG[TmsFgApp: GIS, weather, notices]
  MOF --> VCRM[TmsVcrmApp]
  MOF --> DM[AppDMClient: OTA]
```

The backend-to-MOF arrow is the intended stock architecture, **not** a
completed OEM cloud session observed on this unit. The live EU service names
for voice and GIS return `NXDOMAIN` while ordinary WiFi DNS and Internet
access work. The wired `10.42.0.0/24` link is a protected recovery route,
not an Internet path. An installed encrypted EU MOF configuration exists; no
initialized Australian configuration was found as a loose installed file.

A 2026-12-15 filename-only review of retained USB, head-unit and Radxa backup
manifests, AU redirect residue and relevant archive member lists likewise
found no initialized Australian MOF service profile in those checked stores.
The staged physical-unit MOF snapshot contains only an `app_data/EUROPE/`
configuration pair. This is a bounded inventory, not proof that an initialized
AU profile cannot exist elsewhere. No configuration values or credentials
were read or published. Authentic AU provisioning or a compatible private
service route remains the input needed to qualify OEM connected services.
The retained official AU package index names AU map and generic voice assets
but no distinct MOF/CCS/GIS profile; it also lists an opaque rwdata envelope
whose contents are not exposed by the index. The original package payload is
not in the current Mac workspace, so this index check cannot rule out data
inside that envelope.

Live descriptors show MOF holding the GIS, remote-control, weather, OTA,
provisioning, alert, notice and other named queues. `TmsRemoteApp` holds the
remote-control queue. `TmsFgApp` holds GIS and weather queues;
`TmsVcrmApp` holds VCRM; `AppDMClient` holds OTA. `AppSDS` and `AppNavi` held
no MOF queue descriptor in that snapshot, which does not rule out other IPC.

## Feature map

| Feature family | Evidence on this firmware | Limit |
| --- | --- | --- |
| Provisioning, authentication, profiles and subscription | MOF configuration, CryptoService and profile/provision URI strings | No authenticated OEM session established |
| Vehicle status, location and reports | Status builder and remote-status/location URI strings; CAN-derived door status observed locally | Phone/cloud delivery unverified |
| Remote doors | Stock MOF-to-TMS queue envelope and MICOM dispatch traced; owner observed local queue Unlock and Connect Lock | Neither action came from an official cloud request; interior Unlock regression followed the test |
| Remote climate start/stop | Stock URI, client IDs and JSON body fields reconstructed statically | No genuine request or off-vehicle physical result |
| Charging and reservations | EV charge, reservation, target and inquiry URI strings | OEM remote actuation unverified |
| Windows, lights, horn and alerts | URI strings and named queues | No genuine request or physical result |
| Diagnostics, emergency and vehicle recovery | URI strings and service names | Handler reachability and authorization unverified |
| POI, search and destination push | GIS/POI URI strings and TmsFg GIS queue | No completed online result |
| Traffic and weather | Weather request failed at backend DNS; live GIS host selection and queue ownership, traffic URI strings, separate MICOM TMC interface | No traffic URI handler or GIS-to-AppNavi delivery proven; traffic transport and display result unresolved |
| Online voice | EU voice endpoint configured; AppSDS uses local speech resources | No WSH call site or cloud voice request proven; endpoint currently fails DNS |
| OTA/FOTA | MOF OTA queue, AppDMClient and NaviUpdateApp ownership | No successful OEM update inferred |

The [101-row URI inventory](../evidence/stock-bluelink-uri-inventory-20261214.tsv)
was extracted from hash-verified retained binaries: `MOFManager`
SHA-256 `84e3fd380feda27a6bd9971b2e24589900d1bef9d7729ce591181373b9323872`
and `TmsRemoteApp` SHA-256
`180c434e881fa2ff0170cd31699156fab90fb29c192697f189b90800a0206992`.
Ninety-two URI strings occur in both; nine additional strings occur only in
TMS. The 101 rows comprise `/g2` 60, `/rc` 22, `/evc` 13,
`/vehicle` four and `/ev` two. A string is evidence of vocabulary, not a callable or working feature.
No credential, VIN or private key is included in the inventory.

The owner's Connect clone provides separate local controls and a private
relay. Its local door, climate and charge-flap results do not establish stock
BlueLink cloud reachability. The clone's published 0.76.32 source adds a
bounded signed-relay path for relative climate commands. At the later
2026-12-15 physical checkpoint, the installed head-unit agent is 0.76.37;
source 0.76.43 is under review and is not installed.

## Missing proof

The largest gaps are a genuine authorized OEM request at MOF ingress, a
matched response, an initialized regional service configuration, and a
working DNS/TCP/TLS route to the exact backend. An attended voice request and
Traffic refresh with passive MOF, AppSDS, TmsFg, AppNavi and MICOM observation
would settle their actual consumers. A genuine off-vehicle climate request is
needed before claiming parked remote start. No static URI list or synthetic
local queue command substitutes for those results.

Hyundai [advertises](https://www.hyundai.com/eu/en/driving-hyundai/owning-a-hyundai/bluelink-connectivity.html)
remote controls, vehicle status, live traffic, parking, online voice and OTA
across its European BlueLink family. Availability varies with model, market
and subscription; that product list does not certify this firmware's active
features.

Hyundai's [Gen5W Bluelink manual](https://ownersmanual.hyundai.com/ivi/STD_GEN5W_8/AVNT/USA/English/009_BlueLink_menu.html)
describes service activation and modem information, and its [Australian
Bluelink FAQ](https://www.hyundai.com/au/en/owning/bluelink/bluelink-faqs-and-app-questions)
describes an established vehicle network connection before app status can be
refreshed. Those are product requirements, not evidence that a WiFi default
route alone provisions this EU unit with an authorized Australian service
identity. The retained Weather DLT reaches stock MOF dispatch and then fails
DNS before TCP/TLS; OEM registration and backend acceptance remain untested.

The 2026-12-15 remote-trigger audit found no proven AppNavi Weather UI method
or mapped remote key that reproduces the ordinary Weather request. An older
stock request is captured in DLT, but its initiating UI event was not. The
next meaningful test is an ordinary Weather selection observed alongside
bounded UI/input and MOF metadata; replaying an internal MOF call would not
prove the stock user path.

A bounded metadata probe is now staged on the head unit for that future
ordinary Weather refresh. Its synthetic launcher test and on-unit syntax and
version checks pass. It has **not** been run; no fresh OEM request, endpoint
connection, or response has been observed by this staging step.

On the same 2026-12-15 head-unit boot, the configured EU Weather/MCP,
connected-service, voice and GIS names each returned no IPv4 address from
`getent` (exit 2), while `example.com` resolved and the public route selected
WiFi. That is a current DNS boundary for those configured names, not proof
that a different server would accept the unit's identity or requests.

At that check, oFono and MOFManager processes were active, but the route
snapshot showed no mobile IPv4 interface or route. WiFi carried the public
default route; the dedicated wired recovery subnet remained separate. This
does not establish SIM registration or an authenticated OEM session.

The read-only oFono state check further showed a present SIM and a powered,
online LTE modem, but registration remained `searching` and both internet
contexts were inactive. It queried no SIM identifiers or credentials and
changed no context. The reason for the registration state is unresolved.
