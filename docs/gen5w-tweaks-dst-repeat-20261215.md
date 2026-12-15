# Tweaks automatic daylight-saving check: repeat-write assessment

Date: 2026-12-15. This is an off-device mitigation plan, not an installed
head-unit change.

The live Tweaks log showed a successful write of the vehicle daylight-saving
key about once a minute, even while the expected Sydney value remained `1`.
The saved source reads through one persistence registration and writes through
another. A write can verify in its own registration while the next periodic
read still appears missing. That explains the repeat pattern but does not
prove the vendor persistence layer's exact caching behavior.

The source supports a 3,600,000 ms maximum interval. Keeping automatic DST
enabled and setting that interval would reduce scheduled checks to at most
25 in 24 hours, including one startup check. A private source-side planner
and three local tests quantify the proposed throttle. This is a rate limit,
not a total disk-use guarantee.

The head unit's `/rw_data` had about 49 MiB free, and its Tweaks `daemon.log`
was about 14.65 MiB. The saved source describes a 1 MiB cap, which did not
match the live file. The active daemon binary, effective log-cap behavior and
rollback path need a fresh read-only receipt before changing its interval or
restarting it. No Tweaks configuration or service was changed in this step.
