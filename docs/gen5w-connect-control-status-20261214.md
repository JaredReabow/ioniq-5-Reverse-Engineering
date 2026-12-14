# Gen5W Connect control status, 2026-12-14

The tested head unit runs Connect agent `0.76.37-r1` with Home UI generation
`20261214-r6`. The live QML and agent hashes match the packaged release.
This was a read-only audit of the installed catalogue and retained physical
test receipts. A completed endpoint request records local dispatch; it is
not, by itself, a vehicle-state confirmation.

The installed QML sends a live action on one press, without a second
confirmation. It shows live controls with a blue accent and explicit
`LIVE · ONE TAP · JOURNALED` text. Unavailable controls have muted grey
styling and a disabled button. Fifteen UI harness tests pass. The pinned
screen capture shows the live Doors controls; unavailable styling was
verified from the live QML and harness, not a physical screen tap.

| Control area | Evidence status |
| --- | --- |
| Door lock and unlock | Physically observed, but remote Lock can temporarily impair the interior Unlock button until the car is switched off and the key is used. |
| Cabin fan, temperature, six vent modes, seat heating/ventilation, Sync, Heat, A/C, Driver Only, Climate Off and Auto levels | Physically observed during attended tests; displayed settings were restored afterward. |
| Charge flap open and close | Both movements reported in an attended session; the retained journal records dispatch rather than sensor readback. |
| Tailgate open | A direct MICOM command physically opened it; a separate Connect-tile tap receipt was not found. |
| Tailgate close | Visible but inactive. Two candidate values were physically tried without closing it. |
| Steering-wheel heat, remote climate start/stop, defrost and mirror/rear-window heat | Visible but unqualified or inactive. |
| Windows, flash lights, horn/lights | Visible but live-disabled; no vehicle movement is qualified. |
| Headlights and high beam | Separate actions are absent from the installed catalogue. |

The open work is to recover genuine stock command paths for the inactive
controls, test them physically with state readback, and keep Home/AppNavi
and both SSH routes working during any deployment. The detailed private
matrix and source hashes are in `docs/firmware/CONNECT_CONTROL_AUDIT_20261214.md`
on the private `codex/replay-runbook-20261214` branch.

## 2026-12-15 source and installed-overlay check

The boot-restored V4R4 Home overlay uses a 0.76.42 Connect page label while
the active Go agent remains 0.76.37. The 0.76.42 source builds a friendly
one-tap grid from the capability catalogue and gives explicit button labels
to all 33 locally live-allowlisted actions. Unavailable actions are visible
with muted styling and disabled taps. This is a source and overlay inventory,
not a movement-linked test of every 0.76.42 tile.

The packaged overlay page is not byte-equivalent to the 0.76.42 source page:
it removes three checks that close or deny Connect while another app is
active. This lifecycle difference is being reviewed before another Home
change. Tailgate Close, windows, exterior lights, off-vehicle climate and
other simulation-only entries still lack a verified live actuator path.

A separate [0.76.43 source draft PR](https://github.com/JaredReabow/gen5w-connect/pull/2)
reconciles that lifecycle behavior and passes its UI harness and full Go
suite. It has not been installed on the head unit; the live identities and
physical-control evidence remain as stated above.

The two retained Comma tailgate-Close raw segments were verified by hash and
decoded in place at low priority. They show bus-5 `0x3A6` state changes during
the physical close and then a stable closed-state payload. Neither segment
contains the previously considered `0x4A1` or `0x318` frames. This is
feedback, not an identified Close request; the Connect Close tile remains
inactive until a genuine command path is recovered and physically tested.

An additional read-only pass screened the retained physical Close log on
Comma bus 5 in two bounded ranges: IDs `0x300–0x3FF` (37 groups, 3200
frames) and `0x400–0x7FF` (43 groups, 3122 frames). Neither scoped pass
omitted a group. Several IDs changed near the lid-status transition, but
timing alone cannot distinguish request direction, counters, or state
feedback. The Close command is still unidentified; no tailgate or other
vehicle action was sent in this review. The private runbook contains the
script hashes, memory gate, exact capture receipt, and repeat command.

The stock embedded voice path has an internal recognition notification for
tailgate Open. The retained research has not identified an externally
subscribable recognition API for an add-on, so new voice-to-Connect actions
remain unimplemented pending that interface and a proven actuator.
