# Gen5W writable-data capacity checkpoint (2026-12-14)

The rooted test unit's 1.2 GB `/rw_data` partition reached 100% use with about 7 MB free. Its mounted USB held a completed full eMMC image, with a saved hash, from before the latest application changes. To recover working space, the 96 MB Global SSH Connect transfer inbox was archived to that USB and its SHA-256 and tar listing were checked. Seven superseded Connect transfer tarballs were then removed from the inbox; installed releases and rollback snapshots were preserved.

Free space rose to about 62 MB (95% used). Home and AppNavi remained running, root stayed read only, and the USB clone was left mounted. The archive and image can contain private deployment data and were not published. A fresh clone after the later Connect and WiFi updates would be needed for a byte-identical restore of today's state. The private repository contains the exact archive path, hash, removed filenames, and repeatable checks.

## Post-clone changed partitions

The active root partition and writable-data partition were subsequently copied at low priority to the same USB. The saved images are 3,095,388,160 and 1,342,169,088 bytes respectively, each with a SHA-256 receipt computed from the saved file. They supplement the prior full eMMC image and include the newer application state. The root source was read only; writable data remained live, so its image needs offline filesystem inspection before a restore. This is not an offline, byte-identical whole-device clone. The private record contains exact paths and hashes.
