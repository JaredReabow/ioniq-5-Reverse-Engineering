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
