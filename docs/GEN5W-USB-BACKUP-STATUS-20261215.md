# Gen5W USB backup status — 2026-12-15

A fresh read-only metadata check on the head unit found the previously
recorded USB capture set still present. The completed live eMMC user-area
image is 127,305,515,008 bytes. Separate boot0 and boot1 images and a saved
partition map are present. A later directory holds active-root and
`/rw_data` partition images. The exact status files, saved hash receipts and
file sizes matched the capture records. No large image was reread or hashed
in this check, and no USB file was changed.

The full image was read while the unit was running, so it is not an atomic
snapshot. The later `/rw_data` image was also captured while writable and
does not update the other partitions. RPMB, volatile state and changes made
after these captures are not covered. This set is valuable recovery material,
but it does not demonstrate a bit-identical restore of the current system.
The earlier aborted partition-copy directory is not a restore set.

Any raw restore needs a verified offline or quiesced recovery environment,
matching physical eMMC geometry and partition map, and a separately tested
procedure. Never write a raw image onto the mounted running head unit. The
private runbook contains exact paths, hashes, and the low-impact receipt
check; binary images and the private staging archive stay off GitHub.

A later, guarded file-level snapshot captured about 25 MB of the currently
loaded Connect release, V4R4 Home overlay/boot pointer, WiFi handler and
Global SSH runtime/configuration to the same USB. Its saved archive hash
verified, and Home/AppNavi, WiFi, services and both wired SSH listeners
remained present afterward. Both wired SSH ports also authenticated with the
existing owner key after capture. The archive includes private Global SSH
state; it stays on the owner-controlled USB and is not in this repository. This
supplements the older live images but still does not prove an atomic or
bit-identical full-system restore.
