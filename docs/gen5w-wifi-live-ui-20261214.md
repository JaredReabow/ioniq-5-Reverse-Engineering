# Gen5W WiFi live UI acceptance — 2026-12-14

This is a public, credential-free record of the physical Gen5W WiFi display
test and the 1.0.10 status/scan correction. It does not contain network
passwords, SSH keys, relay tokens or vehicle identifiers.

## Remote screen input

The head unit has a physical `siw_touch_input` node at `/dev/input/event1`.
The earlier conclusion that `/dev/uinput` was mandatory for remote touch was
incorrect. [Linux 4.1 evdev_write](https://github.com/torvalds/linux/blob/v4.1/drivers/input/evdev.c#L2903-L2955)
passes accepted events to `input_inject_event`. On the live unit, one bounded
multitouch press/release on Home changed the screen from Climate to the app
grid. A bounded swipe moved from app-grid page 2 to page 3; a tap opened the
SCOURGE WiFi page. These visible transitions were recorded as 1920×720 PNGs.
No Weston restart, root modification, or new virtual input device was needed.

## Observed WiFi state

The 1.0.9 page rendered its Basic and Advanced tabs, current status, Scan
button and network list. A Scan tap populated nearby networks. The page
also exposed two message defects: after a valid disconnected status it kept
“Opening WiFi status...”, and after results appeared it displayed “Network
scan failed.” The saved target network was absent from the live scan.

`wpa_cli status` showed `SCANNING`; `iw dev wlan0 link` said `Not connected`;
the former gateway did not answer a single ping. The retained DHCP address
and default route therefore did not prove current internet access.

## 1.0.10 transaction and result

Version 1.0.10 updates the initial connected/disconnected message and the
bounded scan polling lifecycle. Polls read results without issuing another
scan. No station service, saved profile or SSH route was modified. The
installer's backup transaction completed, then Home was reloaded once. The
new page hash matched the pinned build. The physical page displayed the
correct disconnected message, listed nearby networks, and ended a scan that
remained busy with an explicit timeout message. The screenshot showed a
normal Home screen; Map and Home both opened afterward. AppNavi stayed live,
root returned to read-only, and both wired SSH listeners authenticated.

The target hotspot was still absent, so actual reconnection and internet
services remain unverified. A Scan tap attempted the local prerecorded voice
prompt but the QML player reported it unavailable. The four AAC assets were
present and a GStreamer decode-to-fakesink check succeeded; the installed
Qt media service directory exposed only an audio-capture plugin. Audio output
from this page is not yet qualified. No speculative audio package was
installed.

The private recovery record contains exact backup stage, page hashes,
screenshots and local installation commands. Continue with the saved-profile
connection only when the target hotspot is visible, then verify association,
gateway reachability and an external request separately.

## 1.0.11 audio path and live result

The head unit has an AAC decoder and the stock GStreamer `media_mixer`
speaker output. A two-second fixed prompt sent directly to that output
exited without an audio error. Version 1.0.11 routes only four reviewed
prompt names through the WiFi loopback controller, limits each playback to
five seconds, and drops overlapping prompts. Audio errors leave the network
status visible.

The versioned installer completed with a rollback record and restored root
read-only. Screenshots showed Home, Map, Home return, the app grid and the
WiFi page. Scan populated nearby networks; a fixed prompt request returned
success from the physical controller. Audible speech at the vehicle
speakers has not been confirmed. The target network remained absent from
scan, so WiFi internet remains unverified. AppNavi, Connect and both wired
SSH listeners stayed live after the Home reload. The private recovery
record holds the exact stage and screenshot checksums.
