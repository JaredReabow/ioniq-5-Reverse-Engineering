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

The owner confirmed that stock voice **Open tailgate** physically worked.
The capture shows a single MICOM passthrough for CAN `0x04A1`, DLC 8,
payload `FF FD FF FF FF FF FF FF`, followed by open-state feedback. Stock
voice **Close tailgate** was recognised but returned unsupported before a
vehicle request. No stock close frame has been captured. The owner closed
the tailgate with its normal control. The close action remains unavailable
pending a genuine request capture and physical verification.

Other recognised voice families include climate, seats, steering heat,
defrost and charge-door controls. Their model-specific support flags and
actuator paths need separate qualification. Hyundai's [Gen5W voice command
list](https://stg-oneweb-aem-publisher-eu.hyundai.com/eu/en/driving-hyundai/owning-a-hyundai/bluelink-connectivity/voice-recognition.html)
also marks vehicle-control availability as model dependent.

This note reports observed recognition, static binary analysis and the
offline candidate separately. It does not claim working window or
tailgate-close actuation.
