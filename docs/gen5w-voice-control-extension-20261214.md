# Gen5W voice controls: window and tailgate evidence

The EU Gen5W English voice program already recognises window open/close and
tailgate open/close phrases. Recognition does not mean the vehicle accepts the
action. On this IONIQ 5, an attended “Open driver window” and “Open window”
each returned unsupported. The retained logs show a front-window capability
value of 0 and a safety-window support value of 0 before either could emit a
vehicle command. The vehicle's BCM option value was 3, while the active
AppVH parser compared that option with 1 before publishing the window
capability.

The pinned stock AppVH SHA-256 is
`68f69da1f2e77a1940f2da34e2c210b7e2473bc2b118866b1fe517f8839b120e`.
An **offline-only** candidate changes its active ThirdHigh parser comparison
immediate at file offset `0x38d76c` from `01` to `03`. The resulting candidate
SHA-256 is
`fbc58c92044692da6eaf3f21b3412430d5cf2ddb3a5098109484f51933a02742`.
The existing vehicle-model check remains in place. This candidate has not
been installed, started, or tested against a window. Its existing stock
signature cannot authorize the changed executable on the normal startup
path; a reversible on-demand canary is required before any live trial.

The English JINIE `PROGRAM.ENG.DB` also has an **offline-only** five-character
candidate in `LpProc.CheckSupportedCommand`. It accepts the observed window
capability values and tailgate-close support value without modifying AppVH.
The candidate retains the stock 544,576-byte length, with SHA-256
`27454fa23c9e4e4e79fbef93879869d917bf5f0b666e36e711c988d80e471219`.
Its parser tests pass. A reversible `/run` file-bind helper is prepared, but
its first live preflight refused because the head unit's read-only `/vr`
mount is shared. No file bind or voice-service reload occurred. The helper
needs a separately tested, reversible private mount layer before activation.
Accepting an intent does not establish hardware actuation.

The owner confirmed that stock voice **Open tailgate** physically worked.
The capture shows a single MICOM passthrough for CAN `0x04A1`, DLC 8,
payload `FF FD FF FF FF FF FF FF`, followed by open-state feedback. Stock
voice **Close tailgate** was recognised but returned unsupported before a
vehicle request. No stock close frame has been captured. The owner closed
the tailgate with its normal control. The close action remains unavailable
pending a genuine request capture and physical verification.

In a later attended test, a brief press of the normal tailgate button did
not move it; about a one-second hold opened it. Another hold closed and
latched it. Two 60-second receive-only Comma 3 logs covering these actions
were preserved privately with hashes. The Comma-visible CAN buses did not
contain the known head-unit tailgate-open request ID `0x4A1` or candidate
tailgate status ID `0x318`. This confirms normal-button operation but does
not reveal the close request on the required head-unit/body-CAN segment.
An independent [IONIQ 5 CAN topology profile](https://philipkocanda.github.io/canair/profiles/hyundai-ioniq-5-ne-ev/)
places the diagnostic port behind the ICU gateway and cautions that ordinary
broadcast frames should not be expected there.

Read-only AppVH disassembly identified a separate close route,
`SendCANSignal(13, 2, 1)`, adjacent to open's `(13, 1, 1)`. A later exact
trace of the command conversion and shared bit merger resolves the close
request as CAN ID `0x4A1`, DLC 8, payload
`FF FC FF FF FF FF FF FF`. The earlier `FF FE…` candidate was incorrect:
the close branch supplies value zero, not two, to the two-bit merger. The
open branch supplies one and reproduces the captured `FF FD…` frame.

A later parked-vehicle test sent the exact 11-byte open request through the
stock MICOM D-Bus service. The tailgate opened, and stock `0x318` logged the
open state. The derived `FF FC…` close request reached MICOM once after the
tailgate had fully opened, then ten times at roughly 130 ms intervals, but
the on-site observer saw no closing motion. One exploratory `FF FE…` request
also reached MICOM without observed motion. The tailgate remained open
after these tests. The actual hardware close path is still unresolved, and
neither candidate is a working Connect Close control.

Other recognised voice families include climate, seats, steering heat,
defrost and charge-door controls. Their model-specific support flags and
actuator paths need separate qualification. Hyundai's [Gen5W voice command
list](https://stg-oneweb-aem-publisher-eu.hyundai.com/eu/en/driving-hyundai/owning-a-hyundai/bluelink-connectivity/voice-recognition.html)
also marks vehicle-control availability as model dependent.

This note reports observed recognition, static binary analysis and the
offline candidate separately. It does not claim working window or
tailgate-close actuation.

On 2026-12-14 the updated 1.2.0 ephemeral LPTE helper passed live read-only
`preflight` and `plan`. It verified the stock and candidate file hashes,
AppVH, AppSDS, AppNavi and BusyBox, and found the original read-only `/vr`
mount with `shared:22` propagation and no candidate bind. Its proposed
transaction creates a private self-bind layer before mounting the candidate
file, with mount-ID-checked rollback. The helper and candidate are staged;
no `/vr` mount, voice process or voice behavior was changed. The physical
voice-command test remains open.
