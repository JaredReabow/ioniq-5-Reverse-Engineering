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

## Physical display findings and corrected trial

The owner opened the Weather page. A compositor screenshot after manual
refresh showed the forecast loaded, but lower content was clipped and the
city selector displayed a replacement glyph. Another screenshot of the app
grid showed the Weather icon overlapping Radio. The lower-right cell of the
first app-grid page was empty. The existing Weather backend subsequently
returned a fresh HTTP 200 Sydney forecast; no specific backend defect was
established.

The pending boot promotion package for the overlapping layout was made inert;
the V4R4 boot pointer was not changed. The prior V4R5 live mount was rolled
back before a corrected V4R5 0.1.1 generation was installed and trial-mounted.
The new QML places Weather in the empty page-0 cell, fits the page content in
the 720-pixel display, uses a plain-text selector label, and retries one
failed initial forecast request after 1.2 seconds. The new trial passed file
hash checks; Home relaunched with AppNavi still running and root read-only.
The immediate screen capture showed the normal dashboard. A fresh app-grid
and Weather-page screenshot are still required before the corrected layout
can be accepted or made persistent across a reboot.

An updated, hash-pinned boot package for the corrected generation passed its
three local contract tests and a no-write physical `plan`. Its helper and
pointer are staged, but neither was applied. The existing V4R4 boot pointer
and rollback generation remain intact.

## Second physical layout failure and rollback

The next physical app-grid screenshot showed the corrected trial's Weather
tile overlapping **Settings** on the second page. This rejects the 0.1.1
placement: its static visibility test did not reproduce the real page
behavior. The guarded live mount was immediately rolled back to V4R4 and
Home relaunched. The V4R4 bound QML was verified by hash and no Weather tile
remained in that file. AppNavi stayed running, root remained read-only, and
the boot pointer was still V4R4. The unused 0.1.1 promotion stage was made
inert. Weather's separate forecast backend remains installed, but its Home
tile is withdrawn pending a placement verified on every app page.

The owner selected the cell immediately right of Traffic. A physical V4R4
screenshot shows Traffic in the lower row's fifth column and its right-hand
neighbor empty. A new 0.1.2 generation follows Traffic's slot on its actual
page and hides Weather if that neighboring cell is occupied or crosses a row.
Its 7 UI and 9 overlay tests and complete on-device checksum verification
passed. The generation is mounted only as a reversible same-boot trial. Home
and AppNavi run with root read-only; the first capture after Home reload
showed the dashboard, so app-grid and Weather-page visual acceptance remain
open. The boot pointer is still V4R4.

## 0.1.2 visual gate and Connect layout checkpoint

The 0.1.2 Weather trial was **rolled back** because its only fresh compositor
frame showed the dashboard. That frame cannot establish that Weather is beside
Traffic or that Settings is unobstructed. The head unit again uses V4R4 Home;
the distinct 0.1.2 generation remains staged, with the V4R4 boot pointer
unchanged. AppNavi, read-only root, and both wired SSH ports survived the
rollback. This correction supersedes the preceding statement that 0.1.2 is
still trial-mounted.

A separate Connect 0.76.43 compact-page trial uses a same-boot single-file QML
bind over the pinned V4R4 Connect page. Its first read-only plan exposed a
BusyBox `awk` crash on `/proc/1/mounts`; no mount occurred. After replacing
that mount-file read, the bind verified, but `awk` aborted again while updating
the receipt. Candidate/target device and inode, both QML and boot-pointer
hashes, AppHomeScreen/AppNavi, read-only root, and both SSH listeners were
checked before repairing the receipt to `active`. The corrected 1.0.3 trial
script removes `awk` from its production paths. Home relaunched normally;
AppNavi kept its PID. The screenshot after reload shows the dashboard, not
Connect, so the compact layout is **mounted but not visually accepted**. The
installed Connect agent remains 0.76.37. Details and exact recovery steps
are in the private engineering record; no vehicle command path changed.

## Local Home navigation trial

A loopback-only Weather backend 0.1.2 now runs under the existing systemd
memory and CPU limits. Its previous 0.1.1 executable has an exact-hash backup
and the loaded binary and `/health` response were verified after replacement.
The first R8 QML navigation trial mounted a distinct Home generation without
changing the V4R4 boot pointer, but the named-command session remained
inactive from the dashboard (HTTP 503). The bridge had been placed in a grid
screen that Home loads only after navigation. R8 was promptly rolled back to
V4R4; AppNavi and both wired SSH listeners survived. The follow-up moves one
bridge instance into the always-loaded Home root. No R8 boot promotion or
remote vehicle-command interface occurred.

## R9/R10 bridge and physical screens

R9 placed the sole navigation poller in always-loaded Home, but a visibility
binding still left its session inactive from the dashboard. That generation
was rolled back. R10 corrected the activation binding; its loopback session
became available, and a named command opened the stock app grid. A second
app-grid capture after the stock Phone overlay cleared shows Weather directly
right of Traffic, with both icons fully visible and Settings unobstructed.
The boot pointer still selects V4R4; R10 is a reversible same-boot trial.

![Traffic and Weather on the head unit](images/scourge-weather/r10-traffic-weather-placement.png)

The compact Connect 0.76.43 QML was separately mounted and Home reloaded.
After the surround-camera safety view cleared, Connect displayed its one-row
header and footer with the redundant controls list removed. The installed
agent still reports 0.76.37; this check only qualifies the QML layout.
Another named command opened Weather and showed a fresh Sydney Open-Meteo
city forecast. Its attribution footer remains crowded and is a follow-up.
These captures do not establish Hyundai OEM Weather or other online services.

![Public city forecast on the head unit](images/scourge-weather/r10-weather-current.png)

AppNavi kept PID 5312 across the Home reload, the root filesystem remained
read-only, and both wired SSH listeners stayed open. Map → Home and reboot
persistence were still outstanding at this checkpoint. A small WiFi status
glyph with a tap target for the existing WiFi page is implemented in the
private R11 source branch and passed source tests, but is not installed.

The owner subsequently opened Map/Navigation and returned Home on the
physical unit; both screens worked normally. AppNavi kept its PID and the
read-only root and wired SSH listeners remained intact. Reboot persistence
and the R11 WiFi status glyph remain to be qualified.

## Home WiFi glyph physical trial

The R11 source trial added a small WiFi glyph left of the existing BlueLink
and Bluetooth indicators. The first physical screenshot showed it gray even
while SCOURGE's local status API reported `connected:true`; the app-grid
visibility binding suppressed its status poll. R11 was rolled back. R12 keeps
one five-second poller active from Home, while preserving the separate visible
hit area. The R12 screenshot shows the glyph cyan for the connected `Juicy
Interwebs` link and no overlap with the stock indicators.

![WiFi glyph on the head-unit app grid](images/scourge-weather/r12-wifi-status-grid.png)

This remains a same-boot trial: the V4R4 boot pointer is unchanged. AppNavi,
read-only root, and both wired SSH ports survived the trial transitions.
Opening WiFi by tapping the glyph and reboot persistence still require
physical verification before promotion.

## R14 combined visual trial

The R14 same-boot generation combines the compact Connect page, a shorter
Weather attribution, and the connected WiFi glyph. Its 102 listed members
passed hash verification on the unit. After rolling back the preceding
single-file and directory trials to the pinned V4R4 baseline, the read-only
R14 plan and reversible bind-mount both passed. The boot pointer still names
V4R4. Root stayed read-only, AppNavi retained PID 5312, and wired SSH ports
22 and 2222 remained open through the Home reload.

The physical dashboard shows the cyan WiFi glyph. A named Home action opened
Weather; its fresh Sydney city forecast, three cards and source attribution
are visible without bottom clipping. The owner confirmed Map → Home works.
The forecast uses a public city service, not Hyundai's OEM connected service
or live vehicle location.

![R14 WiFi glyph on the physical dashboard](images/scourge-weather/r14-wifi-dashboard.png)

![R14 compact Weather forecast](images/scourge-weather/r14-weather-compact.png)

The stock phone contacts prompt interrupted the first Connect capture.
After it cleared, the named `open_app_grid` action displayed the full stock
app grid, but `open_connect` and `show_traffic_page` returned queue receipts
without changing the visible page. A source-level routing correction is in
progress; HTTP acceptance is not counted as physical UI success. A tap on
the WiFi glyph and boot persistence remain unverified. The R14 trial remains
reversible and its boot pointer is unchanged.

Two later source-only routing fixes were staged as distinct, reversible R15
and R16 same-boot trials. Both passed offline tests and device file-hash
checks, but neither visibly opened Connect from a named Home action. R16 did
visibly open the fresh Weather forecast through the same bridge, narrowing
the remaining issue to Connect's opening/visibility path. Each trial was
rolled back to R14, and stock AppLauncher reloaded Home. AppNavi, root
read-only state, both wired SSH listeners, and the V4R4 boot pointer remained
intact. Neither R15 nor R16 was promoted for reboot persistence.

## R18 Connect and Traffic physical acceptance

R18 applies the previously documented SCOURGE foreground fix to the generated
compact Connect page. It removes stale initial `isAtOtherApp` checks that
silently rejected an accepted tap, while keeping the stock app-switch and
screen-change close handlers. The offline suite passed 13 overlay/trial and
9 UI checks. A distinct, hash-verified R18 generation passed a reversible
same-boot mount and stock AppLauncher reload. A named command then **visibly
opened Connect** on the head unit, with its compact header, controls and
footer. No vehicle command was sent in this UI test.

![Compact Connect page on R18](images/scourge-weather/r18-connect-live.png)

A second named command visibly opened the current public NSW Traffic page,
showing 54 incidents. It is separate from Hyundai/AppNavi OEM traffic.

![Current public NSW Traffic page on R18](images/scourge-weather/r18-traffic-current.png)

The R18 boot helper and pointer were generated from the exact V4R4 helper
template and passed a no-write device plan. The guarded apply published that
pair and retained verified V4R4 preimages. Root returned read-only, Home and
AppNavi remained running, and both wired SSH listeners stayed open. The apply
did not reboot; cold-boot restoration and the WiFi glyph's physical tap target
remain to be verified.

The subsequent head-unit reboot produced a new boot ID and restored the exact
R18 Home and component bind mounts from the published helper/pointer.
Home and AppNavi are running, root is read-only, both wired SSH ports returned,
WiFi rejoined Juicy Interwebs, and the public Weather service is active.
The stock Driver 1 profile confirmation screen is currently in front of Home;
post-boot page navigation and the WiFi glyph tap remain open until Confirm is
pressed at the vehicle.

## R18 postboot page and WiFi tap evidence

The owner confirmed the stock Driver 1 profile, then physically tapped the
cyan WiFi glyph. SCOURGE WiFi opened and showed `Juicy Interwebs` connected,
with percentage signal and Basic/Advanced controls. Named loopback Home
actions subsequently opened Connect, Weather and Traffic; each page was
separately confirmed in a compositor screenshot after the queued action.
Connect shows the compact one-row header, one-press tiles and short footer.
Its agent still reports 0.76.37; page visibility alone does not verify all
vehicle commands. Weather fetched a current Sydney public city forecast
without bottom clipping. Traffic showed 57 current NSW public incidents.
The public feeds are separate from Hyundai/AppNavi OEM services.

| Postboot page | Screenshot SHA-256 |
| --- | --- |
| WiFi | `7cd1801bc3cd746671944bf5c037362841723c32a82a921df81131b98d1c8fe4` |
| Connect | `13331e2444db5b9d872f4ae52d5882451b074a498df76c6f7fdabae8b2002c28` |
| Weather | `9a33e5239436c47eaff7ddcaebe8e1695bc99e84b39b2af175b140fb1b73dca0` |
| Traffic | `527ffc5d0956b59c14174e4d63d08620fd396f0d47c7ca60e06230b88ea6418a` |

After the screenshots, Home and AppNavi remained running, root was read-only,
WiFi remained associated, and wired SSH was still reachable. The owner had
confirmed Map → Home earlier in the R18 work; a fresh manual Map → Home
check after this reboot is pending.

![R18 postboot WiFi](images/scourge-weather/r18-postboot-current.png)

![R18 postboot Connect](images/scourge-weather/r18-postboot-connect.png)

![R18 postboot Weather](images/scourge-weather/r18-postboot-weather.png)

![R18 postboot Traffic](images/scourge-weather/r18-postboot-traffic.png)

## R19 attribution source package

The private SCOURGE overlay builder now produces a distinct, offline R19
generation with one small, noninteractive `By JR` credit at the bottom right
of each of the seven custom pages: Connect, Traffic, Weather, WiFi, Tweaks,
Battery and Reboot. Its transform reserves footer text space and avoids
duplicating an existing Connect source credit. The generated generation is
`20261215-r19-traffic-v4r5-weather-control-wifi-compact-connect-byjr-0.1.19`.
All seven page files contain one credit; the package's SHA256SUMS verifies.
The local checks passed: 3 shared credit tests, 13 Weather overlay tests and
6 Traffic builder tests. This is source/package validation only. The physical
head unit still runs R18, and no R19 visual or boot trial has been performed.
The companion [Connect source PR](https://github.com/JaredReabow/gen5w-connect/pull/1)
contains the footer credit in source 0.76.44; the installed agent remains
0.76.37.

## R19 live page trial and boot publication

After the offline checkpoint above, the R19 package was staged and checked
against its full checksum list and exact file set on the head unit. A no-write
same-boot plan passed against the running R18 boot pointer, read-only root,
both wired SSH listeners, Home, AppNavi and available memory. A reversible
bind-mount trial then loaded R19 with one stock AppLauncher Home reload.
Compositor captures visibly show `By JR` at the bottom right of Connect,
Weather and Traffic; their screenshot SHA-256 values are
`f42ee1b4556c0b54ecc688c405a23ed8123efc1d434d8d3a642681c75ed39c7c`,
`ff5c1e2d0471c7c57c79e7e4334ffbf9fee446f586baf5965ed03f4afbf2dd68`,
and `58752b485da359a097c276114f10d9f70ae1fba0f93afb9d5b024b67637dceb5`.
No vehicle-control command was sent. The stock app grid and top bar also
appeared; that screenshot SHA-256 is
`049bdbdc5f1946cab8d982e13bb0cdbce69cc75dab0cfdc253c657cf43683f6e`.

The guarded R18-to-R19 boot publisher passed its no-write plan, then stored
the exact R18 helper/pointer rollback pair and published the R19 pair. The
new helper SHA-256 is
`5658b9ff5b668f48ee7541599466f8a46dc064e42a01714164cb431f0a2ceea5`;
the pointer SHA-256 is
`1cb0116de7ac80d67e463f9f023ce5884fbe4e313016f01918a38879cd76e7b2`.
Root returned read-only, Home and AppNavi ran, both wired SSH listeners
remained, and WiFi stayed associated with `Juicy Interwebs`. A controlled R19
reboot and three postboot page checks were completed afterward, as recorded
below. Connect's installed agent still
reports 0.76.37. A named `open_connect` request from the stock app grid
returned HTTP 202 but did not visibly open Connect; the visible page route
needs a separate correction. The private runbook retains exact rollback
commands and package hashes.

![R19 Connect credit](images/scourge-weather/r19-connect-trial.png)

![R19 Weather credit](images/scourge-weather/r19-weather-trial.png)

![R19 Traffic credit](images/scourge-weather/r19-traffic-trial.png)

![R19 stock app grid](images/scourge-weather/r19-app-grid-trial.png)

## R19 reboot and postboot page receipts

One attended head-unit reboot changed kernel boot ID from
`60f44a21-9dab-4be5-9b9a-2d6371929e78` to
`ee78d983-cf71-4c69-b071-e5deb7a67da5`. The R19 pointer and boot helper
retained their published hashes. The PID 1 mount namespace loaded the R19
HomeScreen and component generation. Root remained read-only; Home and
AppNavi ran, both wired SSH listeners survived, and WiFi rejoined
`Juicy Interwebs`. The first compositor image showed the stock Driver 1
profile Confirm gate, SHA-256
`d10ff2c83057350323f3a539914ff22ce823945ffe9d8e1cfeae69985695bbf6`.
The owner pressed Confirm. An active call dashboard then appeared; the call
was not altered.

Named Home actions from the dashboard opened Connect, Weather and Traffic.
Each page was independently verified in a compositor screenshot after its
HTTP 202 queue receipt. All three show the bottom-right `By JR` credit.
Connect retained one-press control tiles and reported UI 0.76.37. Weather
fetched a fresh Sydney city forecast; Traffic loaded 60 NSW public incidents.
Those public feeds do not establish OEM Hyundai/AppNavi connected-service
operation. No vehicle command was sent. The remaining four page credits are
pending; the manual Map → Home result is recorded below.

| Postboot page | Screenshot SHA-256 |
| --- | --- |
| Connect | `ab0f12fd17e8a9a133521baf4dab0b342e01bd29027cad6b826459c904aac107` |
| Weather | `712c30c5e6828f8f863d3d8d296328c01c0dd672ad13310ed3bac406710d1118` |
| Traffic | `cb96911ccd42927961a0841050115dbff4f994cdd0f9d7fe44bcbc1dc3b36ca5` |

![R19 reboot reached the stock profile](images/scourge-weather/r19-postboot-initial.png)

![R19 postboot Connect](images/scourge-weather/r19-postboot-connect.png)

![R19 postboot Weather](images/scourge-weather/r19-postboot-weather.png)

![R19 postboot Traffic](images/scourge-weather/r19-postboot-traffic.png)

## Australian map handover after the reboot

The owner's postboot Map check showed UK maps. The active navigation pointer
still selected the installed AU AppNavi binary, but the running process used
country code 5. The installed one-shot AU handover service had exited 64 during
startup. Its runner and helper hashes matched their pinned installed versions.
The prior R18 boot check only established AppNavi process existence, so the
first boot when this country setting reverted is unknown.

One invocation of the existing bounded AU handover runner later in the same
boot completed with `LIVE_OK`, changing AppNavi from PID 5097 and country 5 to
PID 22734 and country 12. Independent checks found 15 open Australian map
files, root read-only, Home running, and both wired SSH listeners intact. No
map content or navigation pointer was edited. The owner then confirmed the
Australian map and Home both appeared normally. Another cold-boot
qualification remains pending. The exact early preflight
failure was not logged; startup timing is a hypothesis, not a confirmed cause.
The Home screenshot after the AU recovery shows Weather immediately right of
Traffic, no tile overlap, and the WiFi top-bar glyph (SHA-256
`eb571e20b56d263bb556be66e7f17d5c5ff2d5f99911773127985ba632d9c68b`).

![R19 Home after Australian navigation recovery](images/scourge-weather/r19-after-au-map-home.png)

## Bounded Australian navigation boot retry

The private AU persistence module now has a v1.4.1 runner that retries only a
preflight exit 64 before the per-boot claim exists, at two-second intervals
for at most 120 seconds. It does not retry a claimed or mutating handover.
Its full local module harness passed, including four retry scenarios and
runner-only install/rollback/reinstall. A hash-pinned updater installed only
the runner on the physical head unit and kept its exact old preimage for
rollback. The same-boot service rerun exited 0; AppNavi remained country 12
with Australian map files open, Home and both SSH listeners remained, and
root stayed read-only. The subsequent owner-approved reboot result is below.
Global SSH Connect independently listed the head unit online and completed a
remote UID/boot-ID read with UID 0 and the same boot ID as wired SSH.

## Australian map retry and four Home page routes

The owner approved one attended reboot. R19 remained the boot generation.
The navigation process was initially at country 5 while the AU service was
still running, then changed to one `-cv:12` process with 18 Australian map
files open. The service ended successfully. Checks need to wait for that
result and inspect the process argument and open map files; an early process
check is insufficient. The Home screenshot after the reboot is below. WiFi
remained connected, root stayed read-only, and wired SSH port 22 remained
available.

The independent wired port 2222 service failed early, while the wall clock
still read 1970. Restarting its existing service after boot restored the
port without changing port 22. The service's wall-clock readiness timer is
a plausible cause; a monotonic-time fix and test are being prepared.
Automatic port 2222 recovery is **not yet verified**.

The source-only R20 candidate adds four named, loopback-only Home actions:
open WiFi, Tweaks, Battery, and Reboot. It accepts no raw taps or vehicle
commands. Backend Go tests, 13 overlay tests, and nine UI tests passed, and
the 103-file candidate verified its SHA-256 manifest on the head unit. The
backend was updated with an exact preimage backup and 128 MiB/25% resource
limits retained. The R20 QML was mounted as a reversible same-boot trial;
the boot pointer stayed R19. Stock AppLauncher relaunched only Home; Australian
AppNavi, root read-only, and both wired SSH listeners remained intact.

Independent 1920 × 720 compositor screenshots prove that the WiFi, Tweaks,
and Battery actions opened their pages, each with one `By JR` footer credit.
The `open_reboot` request was queued but showed the dashboard or All menus,
so that route failed physical acceptance and is being corrected before boot
promotion. The Battery page's bottom status line is also visibly dense and
partly clipped.

![R20 postboot Home](images/scourge-weather/r20-postboot-home.png)

![R20 remote WiFi page](images/scourge-weather/r20-wifi-trial.png)

![R20 remote Tweaks page](images/scourge-weather/r20-tweaks-trial.png)

![R20 remote Battery page](images/scourge-weather/r20-battery-trial.png)

## R22 attended reboot acceptance

The R20 Reboot route below failed physical acceptance. R21 removed an extra
close hook but still failed the same-boot screenshot check. R22 removed a
stale synchronous visibility gate while keeping Back, Home and app-switch
cleanup. Its same-boot trial opened the stock Reboot confirmation; `back`
closed it. A hash-pinned promotion then installed R22 as the boot generation.
The boot pointer SHA-256 is
`78755f8490cd93a832b0c894efbb1d1db30a307dfeca0d2eb91a411dbfdd0a72`;
the helper SHA-256 is
`03e0a2d1f27b1b94678c4fb22f3dc265f847bf326fa7a1d1b9e5a9198f2a8a7e`.
The exact R19 preimages remain under the private device rollback directory.

The independent port 2222 boot helper now uses monotonic uptime for its
readiness deadline. Its 53-test module harness passed, and its updater
changed only that helper, with an exact old preimage backup. Port 22 was
neither changed nor restarted. The owner approved one final attended reboot.
In boot `80a3f826-2d4f-45e4-8004-52727e9c43f5`, both wired ports 22 and
2222 came up automatically. The 2222 unit reported active/success/exit 0;
root remained read-only and WiFi rejoined `Juicy Interwebs`.

Global SSH Connect independently listed the head unit online and ready on
that final boot. A fresh remote command returned exit 0, UID 0, the same
boot ID, and a read-only root mount. This is separate from the two wired
port checks.

AU AppNavi temporarily started at country 5 while the retry service was
activating, then changed to one country-12 process with 18 Australian map
files open. The retry service finished successfully. Its early `Result`
field alone is insufficient for acceptance; wait for the service to stop
activating, then check the AppNavi argument and AU files.

After that reboot, compositor screenshots at 1920 × 720 confirmed Connect,
Weather, Traffic, WiFi, Tweaks, Battery and the Reboot confirmation dialog.
The Reboot dialog was dismissed with `back`; no second restart was sent.
Weather's initial labelled loading state resolved to a Sydney three-day
forecast. Traffic displayed 60 current public NSW incidents. All seven pages
showed `By JR`. The Tweaks page showed a blue-light service error and Battery
has a dense bottom diagnostic line, so those cosmetic/service issues remain.
The separate [Tweaks DST repeat-write assessment](gen5w-tweaks-dst-repeat-20261215.md)
records the storage and persistence concern without changing the live daemon.
This acceptance does not establish OEM Hyundai connected-service operation
or every Connect vehicle actuation. The installed Connect agent reports UI
0.76.37; later source PR changes require separate installation and testing.

![R22 Connect](images/scourge-weather/r22-postboot-connect.png)

![R22 Weather](images/scourge-weather/r22-postboot-weather-settled.png)

![R22 Traffic](images/scourge-weather/r22-postboot-traffic.png)

![R22 WiFi](images/scourge-weather/r22-postboot-wifi.png)

![R22 Tweaks](images/scourge-weather/r22-postboot-tweaks.png)

![R22 Battery](images/scourge-weather/r22-postboot-battery.png)

![R22 Reboot confirmation](images/scourge-weather/r22-postboot-reboot.png)

## OEM connected-service boundary

The [15 December WiFi path check](gen5w-oem-service-wifi-path-20261215.md)
confirmed `wlan0` as the head unit's default route with public DNS working,
while three configured EU OEM service names returned no IPv4 addresses. A
bounded read-only probe and synthetic test were added to the private
implementation repository. This evidence does not support a route shim or
claim OEM service success.

The R19 head unit resolves public names over `Juicy Interwebs`, but fresh
read-only lookups return no address for its configured EU voice, MCP,
Connected and GIS hostnames. Historical stock traces show the voice client
selecting its EU WebSocket hostname and MOF requests failing during DNS
lookup; they do not prove a successful OEM session or an authentication
failure. Hyundai Australia's [Bluelink overview](https://www.hyundai.com/au/en/owning/bluelink)
describes an embedded modem/SIM and mobile network, and its [FAQ](https://www.hyundai.com/au/en/owning/bluelink/bluelink-faqs-and-app-questions)
specifies Optus coverage. The [Gen5W EU manual](https://ownersmanual.hyundai.com/ivi/STD_GEN5W/AVNT/EU/English/beforeusingbluelink.html)
lists service activation and modem information for network voice search.
Those sources do not establish that this imported EU unit is activated or
that OEM services can use general WiFi. A short passive observation during
one ordinary stock voice or Traffic request is the next diagnostic; the
public SCOURGE Weather and Traffic pages remain separate services.
