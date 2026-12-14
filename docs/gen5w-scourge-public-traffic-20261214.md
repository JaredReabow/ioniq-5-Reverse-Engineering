# Gen5W SCOURGE public NSW traffic, 2026-12-14

The stock AppNavi connected-traffic path was not restored. The tested unit's MOF state reports `TIS=false` with an invalid token sentinel, and the Australian map configuration leaves its traffic endpoint empty. There is no demonstrated safe way for a public feed to enter stock AppNavi.

A separate SCOURGE traffic service is now implemented in the private Ioniq-5 repository. It reads the Transport for NSW public incident GeoJSON feed through HTTPS, sanitizes up to 100 incidents, caches a successful response for 120 seconds, and serves a compact JSON result on head-unit loopback `127.0.0.1:48767`. It sends no vehicle commands. Failures return HTTP 503 and `stale=true`. Its companion Qt Quick page passed a temporary physical display trial described below.

The official [Live Traffic developer guide](https://opendata.transport.nsw.gov.au/sites/default/files/2025-08/Live%20Traffic%20NSW%20Developer%20Guide%202023-10%20v1.9_opendata_AUG25.pdf) describes the feed. Its newer `api.transport.nsw.gov.au` endpoint rejected an unauthenticated request during this test. The legacy public `data.livetraffic.com` host returned a current document; its continued availability should be monitored. No Hyundai credential or API key is embedded in SCOURGE.

On the physical head unit, the 0.1.2 binary ran from `/rw_data/scourge-live-traffic/0.1.2` with root still read-only. A loopback request returned HTTP 200, 54 incidents, `stale=false`, and publication timestamp `2026-12-14T09:34:32Z`. The service was using the Mac's temporary USB internet route because the `Juicy Interwebs` SSID was absent from the head-unit scan.

A pinned systemd 225 unit is now installed, enabled and active. Two refused install attempts rolled back safely: one SSH mount namespace mismatch and one absolute enablement symlink mismatch. After handoff, the first service request failed because `PrivateTmp` hid `/tmp/resolv.conf`, the target of `/etc/resolv.conf`. A one-file unit correction preserved the prior unit hash and restored read-only root. A fresh request under the corrected systemd service returned HTTP 200 and `stale=false`.

An actual head-unit reboot then auto-started trafficd, restored Home/AppNavi and wired SSH ports 22/2222, and left root read-only. The reboot cleared the temporary Mac USB route, DNS file and firewall allowances. After those documented temporary settings were reapplied, the auto-started service again returned HTTP 200 with `stale=false`. The unit remained unassociated with the target WiFi hotspot. A 1920×720 compositor capture showed the normal idle Home dashboard. Subsequent trial captures are described below.

The reboot also revealed that the existing Connect r6 boot overlay had been altered after its checksum manifest was written: `WifiPage.qml` was the sole mismatch among 95 files. The fail-closed boot helper rejected the overlay and left stock Home available. The divergent WiFi file was preserved, the exact manifest-pinned stock WiFi file restored to r6, and the existing boot helper remounted Connect successfully. Home was reloaded through the pinned launcher tool, and a new compositor capture showed a normal dashboard. Future WiFi and Traffic UI changes need a new complete, verified generation; modifying r6 in place would repeat this boot failure.

Home's existing Connect overlay and its boot generation pin complete directory trees and exact hashes. A second bind mount over HomeScreen could break that working display. Traffic UI integration requires one coordinated overlay generation, full hash receipts, a reversible transaction, a physical screenshot, and Home → Map → Home verification. The existing SSH ports 22 and 2222 and AppNavi are to be checked before and after that transaction.

## Temporary physical Traffic trial

A new complete Connect/Traffic/WiFi generation was assembled offline from the repaired r6 tree. The first staged copy was rejected because its manifest hashes differed from the separately prepared boot helper; no mount or boot pointer changed. The corrected pair verified all listed files and was staged as a new generation on `/rw_data`. For the live trial, a narrow PID 1 namespace transaction swapped only the two owned AppHomeScreen bind mounts. The r6 boot pointer and boot helper remained unchanged.

After a pinned AppHomeScreen relaunch, the Home app grid showed a **Traffic** tile alongside the existing Connect, WiFi, Battery, Tweaks, and Reboot tiles. Tapping Traffic displayed the SCOURGE page with **55 NSW incidents**, a current public-feed label, and publication time `2026-12-14T11:24:32Z`. AppNavi stayed running and root stayed read-only. This proves a temporary, physical Traffic UI and feed path; it does not prove boot persistence, target WiFi association, or Hyundai/AppNavi traffic integration.

In the same trial, WiFi, Connect, and Battery tiles did not open their pages through remote taps. Tweaks and Traffic did. The new mounts were swapped back to exact r6 and Home relaunched; the original r6 WiFi tile showed the same failure. The page-opening issue therefore predates the Traffic addition. Map opened on the head unit and its Home button returned to the app grid after the r6 return. The combined generation was **not** promoted to the boot pointer while the page-opening issue remains open.

The station supplicant uses `/run/ioniq-wifi-station/wlan0` for its control socket. It reports `SCANNING`, and the latest scan did not show `Juicy Interwebs`. The traffic service continues to use the temporary Mac USB internet path until the target network is available.

## WiFi association and fallback cleanup

The owner later enabled `Juicy Interwebs`. The head unit associated and received `10.77.215.166/24`; its hotspot gateway answered. The temporary lower-metric Mac default route was removed, and a direct numeric internet ping succeeded through `wlan0`. Global SSH remained online and ready. The two task-added USB egress firewall rules were removed while the wired SSH rules remained. The Mac's task-owned PF NAT anchor was cleared, forwarding restored to its captured disabled state, and the PF enable token released. Wired root SSH still authenticated on both ports 22 and 2222; the head unit root stayed read-only. The traffic endpoint continued to serve a current, non-stale public-feed response, though a post-cache-expiry fetch over WiFi remains to be separately confirmed. This does not establish that Hyundai's authenticated traffic or voice services are available.

## Corrected page-opening trial

An initial foreground-gate patch made Home black because it left an `else if` without its preceding `if` in ConnectPage QML. The reversible live mounts were switched back to the verified r6 generation and Home returned normally. The boot pointer and helper were never changed. A regression assertion now checks the exact `onVisibleChanged` syntax.

A separately named V3R1 generation fixed that syntax, verified all files against `SHA256SUMS`, and was mounted for another live trial. Weston captures showed the normal Home grid and open WiFi, Connect, Battery, and SCOURGE Traffic pages. The Traffic page showed 55 NSW public incidents with a fresh `2026-12-14T11:54:32Z` publication time. Stock Map opened, and its Home button returned to the normal app grid. AppNavi remained running, root remained read-only, and wired SSH was left intact. This is physical display validation of a **temporary** generation; persistence through reboot still needs a matching pinned boot helper and pointer. The earlier failed V3 generation is retained for audit and must not be selected for boot.

Later on the same boot, the station supplicant still showed `Juicy Interwebs` connected and the default internet route selected `wlan0`. A new `/incidents` response contained 55 records, `stale=false`, and a later upstream publication time of `2026-12-14T11:59:32Z`. This confirms a post-cache-expiry fetch over WiFi on this boot; reboot persistence remains to be tested.

## Pinned reboot result

A V3R1-specific helper 1.2.2 and exact generation pointer were installed with a `BOOT-DISABLED` gate and captured r6 helper/pointer preimages. The install returned root to read-only and left the running Home and AppNavi processes alone. An actual head-unit reboot created a boot receipt for new boot ID `e07ef3eb-0488-48c6-91d1-abcf346ed093` with `RESULT=restored generation=20261214-r6-traffic-v3r1`. The component and HomeScreen mounts matched the V3R1 directory in PID 1's namespace.

After that reboot, compositor screenshots showed the Home dashboard and open WiFi, Connect, Battery, and SCOURGE Traffic pages. Traffic completed a fresh request and displayed 54 current NSW incidents published at `2026-12-14T12:14:32Z`. The stock Map opened, and its Home button returned to the normal app grid. The head unit independently re-associated with `Juicy Interwebs`; its default internet route selected `wlan0`. Wired root SSH worked on ports 22 and 2222, Global SSH reported the head unit ready, and root remained read-only. A fresh stock vehicle-status probe at 12:18:14 UTC reported the doors locked; no door command was sent during promotion or reboot testing.

This validates persistence of the separate SCOURGE Traffic page and the existing Connect/WiFi/Battery pages. It does not establish Hyundai OEM AppNavi traffic, cloud voice, or the rest of the requested vehicle controls. The private repository holds the installer, exact hashes, backup path, rollback command, and screen receipts.

## WiFi page integration trial

The pinned Traffic generation retained an older three-tab WiFi page. A new
offline candidate combined the previously tested SCOURGE WiFi 1.0.11
Basic/Advanced page with the working Traffic, Connect and Battery generation.
Only the WiFi QML page and generation metadata differ from the pinned version.
All 23 overlay tests passed. The complete candidate was checksum-verified on
the head unit and switched into the running Home application through a
reversible bind-mount trial; the boot pointer still selects the known working
Traffic generation.

Physical 1920×720 captures showed the normal Home grid, WiFi Basic status,
a scan result for the associated hotspot, Advanced status, the stock map
canvas, and a successful Map → Home return. The station remained associated,
its internet route stayed on WiFi, AppNavi continued running, wired root SSH
on both ports remained available, and root stayed read-only. The UI trial
found two text layout issues at the bottom of the 720 px screen. The next
revision is correcting those and showing approximate signal percentage
instead of raw dBm before boot promotion. Speech playback has returned a
successful controller response, but audibility at the vehicle speakers is
still unverified.

## Redesigned SCOURGE pages, 2026-12-15

The next combined overlay added a simpler WiFi Basic page, a separate Advanced
view, and a Scan button. Signal strength is shown as an approximate percentage.
It also made Connect open on a one-page tile grid with friendly controls and a
Technical toggle, and reorganized Tweaks into Basic and Advanced pages. The
existing service APIs and AppNavi installation were left in place. Offline
overlay, WiFi controller, and Tweaks renderer tests passed (37, 24, and 3
tests respectively).

On the physical 1920×720 display, compositor captures show Home, Connect
Tiles and Technical, Tweaks Basic and Advanced, and WiFi Basic rendering
without the earlier footer clipping. Map opened and its Home button returned
to the normal app grid. `Juicy Interwebs` was associated and WiFi Basic showed
the connected status and percentage signal. This validates the interface and
navigation; it does not establish that every Connect vehicle-control tile
actuates hardware. The installed Connect agent remains 0.76.37 while the
display source is 0.76.41. The updated WiFi controller 1.0.13 is source-only
until a separate backend install is verified.

![WiFi Basic page](images/scourge-v4r3/wifi-basic.jpg)

![Connect control tiles](images/scourge-v4r3/connect-tiles.jpg)

![Tweaks Basic page](images/scourge-v4r3/tweaks-basic.jpg)

An earlier combined candidate made Home black. Isolation found invalid QML
semicolons between animation child objects in the Connect page. A corrected
Connect page restored Home in a reversible live trial. The final combined
candidate was then loaded and visually checked. The private repository records
the exact generation hashes, mount rollback, screen receipts, and boot
qualification steps. A source review also found that upstream `hkg_SCOURGE`
has moved substantially beyond the pinned 1.1.9 baseline; its coupled host,
backend, UI, and manifest changes need a separate compatibility qualification
before adoption on this head unit.

The combined V4R3 overlay is now boot persistent. The first reboot did not
mount it because the macOS-created archive included unlisted AppleDouble
`._*` files; stock Home and AppNavi, WiFi and both wired SSH routes remained
available. After removing only those sidecars and rechecking the complete
generation against its manifest, a second reboot restored the pinned V4R3
component and HomeScreen mounts. The boot service exited successfully, its
failure counter reset to zero, and postboot captures again showed Tweaks,
Connect, WiFi Scan/Advanced, Map, and Map → Home. Root stayed read only. The
private repository retains the exact receipts, hashes, backup pair, and
rollback procedure. Future archives made on macOS must use
`COPYFILE_DISABLE=1` and a full extracted-member check before boot promotion.

The WiFi loopback controller was subsequently upgraded from 1.0.11 to 1.0.13
without restarting the station, Home, or SSH. The exact-hash transaction saved
the 1.0.11 handler on `/rw_data` for rollback. Live `/health` returned 1.0.13;
`/scan` returned a pending scan and `/scan?poll=1` completed with four nearby
networks. `Juicy Interwebs`, AppHomeScreen, AppNavi, wired SSH listeners on
ports 22/2222, and root read-only state remained intact. This supersedes the
earlier source-only status for the controller. A new WiFi credential connection,
audible speech prompt, and AP mode remain unverified or unavailable.

A separate read-only stock voice review found a configured Hyundai WebSocket
endpoint in DLT, but no captured DNS/TCP/TLS/authentication success for the
request. It does not establish online voice availability over WiFi. The private
repository contains a bounded live diagnostic procedure for the next voice
request; no DNS or stock voice binary was changed for this review.

A current read-only head-unit check then found the configured stock voice
hostname did not resolve (`getent` exit 2), while a public control hostname
did resolve (`getent` exit 0). The head unit retained its WiFi default route
and wired recovery route. This is a present DNS/provisioning blocker for the
configured stock endpoint; no DNS override or service patch was applied.
Separate queries to Cloudflare, Google and Hyundai's authoritative DNS also
returned NXDOMAIN for that exact EU voice hostname. The public result does not
establish whether a provisioned vehicle network has private DNS. Hyundai's
[Gen5W Bluelink manual](https://ownersmanual.hyundai.com/ivi/STD_GEN5W/AVNT/EU/English/beforeusingbluelink.html)
describes activation and modem state as service prerequisites; neither was
altered in this check. A compiled AU hostname without an initialized AU
service profile is not a verified replacement.

The latest control audit found no captured actuator transaction for windows,
exterior lights, or tailgate Close. A stock window voice request was recognized
but rejected as unsupported; the saved light/paddle D-Bus monitor contained
only its own startup record. Connect retains those unverified vehicle actions
as visibly unavailable. The private repository now includes a timed,
receive-only `/Can` D-Bus capture helper for an attended stock tailgate Close
press. It uses the same observation surface as the inconclusive earlier
capture and explicitly labels every result as lacking physical proof; it does
not issue a vehicle command or establish a Close payload. The helper was staged
in the head unit's private file-transfer inbox and its read-only `plan` passed
for the current boot. No capture or tailgate actuation was run during staging.

A separate read-only AP preflight found that the radio advertises concurrent
station and AP modes, but a live AP start and independent rollback after SSH
loss remain unqualified. The preflight deliberately returned
`AP_RUNTIME_UNQUALIFIED` and made no network change; the WiFi page continues
to show AP mode as unavailable.
