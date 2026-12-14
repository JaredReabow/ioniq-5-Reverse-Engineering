# Gen5W SCOURGE WiFi page replay and recovery (2026-12-14)

The rooted Gen5W test unit already ran SCOURGE's WiFi station, AppHomeScreen, country-12 AppNavi, and wired root SSH on ports 22 and 2222. The root filesystem was read only before and after the documented work.

## Version 1.0.9

The WiFi page has a Basic screen for current connection, nearby network scan, network selection and an on-screen masked password keyboard. Advanced shows mode, IP address, radio, hotspot status and SSH status. The adapter uses the existing station supplicant for explicit saved, open, or WPA network connection; it does not start a second supplicant. Local AAC speech clips cover scanning, connected, connection lost and hotspot activated. The page does not speak the SSID or credential. Hotspot switching remains unavailable until an AP transaction is qualified.

The installer pins the retained original WifiPage source by SHA-256, compares the original overlay and Home ownership block byte for byte, and records every target preimage in a rollback manifest. Stage the module on writable data, run its read-only `plan`, then run `install` from PID 1's mount namespace. Record the exact `backup=` stage path and restore it with `install.sh rollback --stage STAGE` if Home fails. Root is remounted writable only for the install transaction and returned to its previous read-only mode. The ordinary SSH mount namespace can see a different QML overlay; verify the installed page from PID 1's mount namespace.

Version 1.0.8 failed at the first Home reload: Qt 5.4 rejected seven semicolons between QML child objects, producing a white Home display. The explicit rollback restored the previous page and normal Home. Version 1.0.9 removed those separators and declared a missing Home sequence property. Static tests now catch both. AppLauncher terminate and launch calls require `dbus-send --session --type=method_call`; without the type argument a send can return without restarting Home.

## Evidence and limit

The corrected 1.0.9 Home reload displayed a normal dashboard; AppNavi kept running; root stayed read only; both wired SSH ports returned root UID 0. The loopback adapter answered health as 1.0.9 and returned a nearby WiFi network and saved profile from a bounded scan. The focused WiFi suite passed 38 tests.

The new WiFi page was not opened on the physical display in this transaction. Visual layout, touch entry, speech audio, and a new credential connection remain to be directly accepted. A working scan response or normal Home screenshot does not prove those interactions. The private installation record holds the exact stage paths and screenshot hashes; no credentials or audio data are published here.

## One-shot page-open trial

A temporary Advanced Home QML bind with a six-second `wifiPage.open()` timer reloaded successfully, but the compositor screenshot still showed the normal dashboard, not WiFi. The file bind was removed, the original QML hash restored, and Home reloaded again. A second 1920×720 screenshot showed the normal dashboard. AppNavi, both wired root SSH listeners, read-only root and WiFi internet remained working. The WiFi page's physical visual/touch qualification is still open; the private record includes exact candidate, journal and screenshot hashes.

The follow-up review found that Advanced Home is created only after entering that screen; its timer cannot run while the dashboard is shown. Existing D-Bus methods have no qualified page-specific route to the app grid, so no unverified event values were sent. An attended app-grid input or another proven navigation route is needed for the physical WiFi-page screenshot.

## Root Home navigation trial, 2026-12-14

A second bounded visual trial placed a one-shot symbolic Advanced-Home event in root `main.qml` and the previous WiFi-page opener in the lazily loaded Advanced QML. Both files were temporarily bound in PID 1's mount namespace, then AppHomeScreen was reloaded with a pinned helper. The 1920×720 trial screenshot again showed the ordinary dashboard, so the WiFi page was **not** physically qualified. Both binds were removed, original hashes restored, and Home reloaded to PID 1610; AppNavi remained PID 5957. The restored dashboard screenshot was normal, root stayed read only, both wired root SSH ports worked, WiFi routing remained present, and Connect 0.76.37 remained online. The startup event may not have fired or may have been rejected; this trial does not distinguish those causes. Do not repeat it unchanged. Full hashes, journals, and replay details are in the private `SCOURGE_WIFI_UI_20261214.md` ledger.

The inert staged QML, trial script, and remote screenshots were removed from `/rw_data` after copies and hashes were retained on the M1; the forward and rollback journals remain.

## Completion-triggered WiFi visual trial, 2026-12-14

A revised one-shot root-QML diagnostic waited seven seconds after `Component.onCompleted` before sending the stock symbolic Advanced-Home event. This removed the prior Home-mode-signal timing ambiguity. The Advanced-page WiFi opener remained staged. After a successful Home reload and a 16-second wait, the 1920×720 compositor capture still showed the normal dashboard, not Advanced Home or WiFi. Both file-specific overlays were removed, original hashes restored, and Home reloaded successfully. AppNavi remained running, root read only, wired SSH ports 22 and 2222 worked, WiFi retained the internet route, and Connect 0.76.37 remained online. Temporary remote files were removed after the captures were retained on the M1; only transaction journals remain. The physical WiFi page is still unverified. Two distinct root triggers have failed, so this symbolic event should not be retried from root without new handler evidence. Full hashes and screenshots are in the private WiFi ledger.

## Top-message WiFi visual trial, 2026-12-14

A third bounded diagnostic used stock Home's `qmlChangeTopMsg` helper with the symbolic Wide Advanced event after a seven-second root-QML timer. The pinned Home reload succeeded, but the 16-second compositor capture still showed the ordinary dashboard rather than Advanced Home or WiFi. Both temporary file binds were removed, original QML hashes restored, and Home relaunched successfully. AppNavi stayed running; root remained read only; both root SSH ports, WiFi route, and Connect online status passed postflight. Local screenshot copies and exact hashes are recorded in the private WiFi ledger. The inert remote candidates and PNGs were removed after the captures were retained. Three distinct remote QML navigation triggers have now failed, so this route is closed pending new stock input evidence or an attended app-grid tap.

A later read-only input-route check confirmed the installed WiFi 1.0.9 page hash and loopback backend listener, but found no installed synthetic-touch route: the unit exposes a physical touchscreen input device, no `/dev/uinput`, and no running owner web tap service. The saved app-grid image places the WiFi tile near `(195, 509)` at 1920×720, which is a coordinate reference only. No input was injected. The page still needs an attended physical tap and screenshot for visual and touch acceptance.
