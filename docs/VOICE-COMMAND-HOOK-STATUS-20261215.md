# Offline voice control: charging-door hook status

Date: 2026-12-15

The stock offline recognizer has charging-door Open and Close grammar IDs
`307600` and `307700`. Its LPTE program checks a vehicle support flag and
parked state, then requests AppVH transitions `38157` and `38158`. A separate
saved trace proves the stock tailgate Open voice request reaches AppVH and
MICOM D-Bus. That tailgate trace does not establish the charging-door route.

Current Connect source 0.76.42 includes `charge.port.open` and
`charge.port.close`. Its local agent posts those actions to the SCOURGE
charge-door daemon on loopback. The owner physically confirmed both Connect
buttons move the charge flap. The saved evidence does not show AppVH
transitions `38157`/`38158` calling that daemon or Connect's local command
endpoint, so the voice-to-Connect bridge remains unproven.

The next read-only step is to trace those two AppVH transition branches in
the saved binary and compare their destination with Connect's verified local
path. The private repository records the exact input hashes and call sites
in `docs/firmware/VOICE_COMMAND_HOOK_20261215.md`. No vehicle command or
head-unit change was made for this audit.

The subsequent offline AppVH trace found a separate charging-door branch:
`onSendCANSignal` selector 15 reaches a state-gated helper referencing
`getChargingDoorControl`, then constructs an internal type-`0x3d` message.
The saved binary has no literal `38157`/`38158` instruction operand and the
retained logs have no matching charging-door event. This narrows the stock
path but still does not identify its physical payload or establish a call
into Connect's local charge-port backend. No live command was sent.
