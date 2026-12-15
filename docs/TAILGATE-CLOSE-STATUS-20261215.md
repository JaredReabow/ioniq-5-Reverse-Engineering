# Tailgate Close control: evidence limit

Date: 2026-12-15

The stock tailgate button physically closes the tailgate when held. The
Connect Open command physically opens it. These observations do not identify
a working remote Close command.

The head-unit code serializes its Close candidate as CAN `0x4A1`, data
`FF FC FF FF FF FF FF FF`, but that candidate returned without physical
closure in live tests. An exploratory `FE` value also left it open. Repeating
the working Open value `FD` while open did not close or toggle it.

The saved physical Close capture showed changing `0x3A6` state feedback,
ending at `A96142100B100006`; it did not contain `0x4A1` or `0x318` on the
captured buses. The head-unit `/Can` monitor contained only its own startup
record. Thus `0x3A6` is an observation of state, not a proven Close request.

The next useful test is receive-only capture on the body bus upstream of the
gateway while the normal Close button is held once and someone confirms the
tailgate latches. The private repository has the full trace and input hashes
in `docs/firmware/TAILGATE_CLOSE_FRAME_TRACE_20261214.md` and the focused
assessment in `docs/firmware/TAILGATE_CLOSE_OFFLINE_ASSESSMENT_20261215.md`.
No Close frame should be called working until physical motion is observed.

A later low-priority, receive-only comparison decoded the saved physical
Open and Close button segments on Comma bus 5, IDs `0x300–0x3FF`, aligned to
each button marker. Both scans completed without truncation and each covered
3,162 frames in 36 groups. The same 18 recurring IDs changed around both
presses; no distinctive Close request appeared, and `0x3A6` had no recorded
delta in either marker band. This narrows the bus-5 evidence but does not rule
out a command upstream on the body/PTGM bus. No frame was transmitted.

The existing MICOM D-Bus observer and OBD-side Comma/ELM327 captures are not
qualified to see the physical Close request. A receive-only capture upstream
of the gateway is the next target, but the saved material does not identify
an authoritative connector or pinout. No harness should be attached from a
guessed wire location. The useful observation is one normal Close press,
hold and release through confirmed latch, paired with request direction and
payload plus synchronized PTGM status.
