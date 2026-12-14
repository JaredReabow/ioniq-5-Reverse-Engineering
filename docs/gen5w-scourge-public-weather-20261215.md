# SCOURGE public Australian Weather trial — 2026-12-15

The physical Gen5W head unit now runs a separate SCOURGE Australian city
forecast backend over its working WiFi connection. It requests Open-Meteo
data only when the Weather page selects a city. The backend reports version
0.1.1, listens on loopback, uses bounded timeouts and cache size, and runs
under systemd CPU and memory limits. A live Sydney request returned a fresh
three-day forecast. Backend high-water RSS at verification was about 11.4 MiB;
the system retained about 2.3 GiB available memory.

An additive V4R5 Home QML generation containing a Weather tile and page was
hash-verified, trial-mounted and loaded in AppHomeScreen. AppNavi kept running,
the root filesystem remained read-only, and both established wired SSH
listeners remained present. A 1920×720 capture after the reload showed Map in
the foreground. It **does not** verify the Weather page's appearance or touch
behavior. The boot pointer still selects V4R4, so a reboot restores the prior
Home generation. GUI acceptance and guarded boot promotion remain open.

The first guarded trial preflight failed before mutation because the legacy
BusyBox `awk` crashed on long mountinfo records. Trial version 0.1.3 replaced
that check and passed. The private repository retains the source, tests,
generation archive, exact hashes, physical install receipt and rollback
procedure. This public record deliberately excludes device keys, private
routes, and credentials.

This feature is **not Hyundai OEM Weather**. It does not establish OEM live
traffic, online voice or BlueLink service authentication. Those pathways
still need separate qualification. The Connect controls already physically
verified on prior attended tests remain distinct from the new forecast page;
unsupported vehicle controls are not claimed as working here.

## Same-boot correction

Boot review found the first V4R5 overlay metadata still pinned the prior
component-tree digest even though a Weather tile had been added. The live
mount was rolled back to V4R4 before correction. The rejected generation was
kept for evidence. A corrected candidate pins the actual component digest
`0ca802fff31008002b944eea332a53b0f775df992b8eac9826c32ee7d158f63c`;
the updated checksum list has digest
`abf22ec6ebe50f5b8c9d7e570cd1ee8b0b67518797aa8b00fbc9c01318cc76ea`.
The guarded 0.1.4 live-mount plan and trial passed, and Home and AppNavi
remained running. A revised boot-helper/pointer package passed a read-only
physical plan. It was **not applied**; the boot pointer remains V4R4 until
the Weather page is visibly checked and cold-boot restoration is qualified.

The stock Home foreground D-Bus method and documented Home key candidate
were each tried without changing Map foreground. A second bounded foreground
call also left Map visible in a fresh compositor capture. The D-Bus return
value is not a visual success signal. No proven remote touch or Weather-page
method is exposed on this unit, so the tile and page still need a physical
Home → Weather interaction for acceptance.
