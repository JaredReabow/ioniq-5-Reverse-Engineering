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
