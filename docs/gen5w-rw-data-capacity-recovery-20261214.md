# Gen5W writable-data capacity recovery, 2026-12-14

The live head unit's `/rw_data` partition had 62 MB free (95% used). A bounded audit found 132 MB in 15 Connect release directories. The installed launcher and running agent used 0.76.37; the recorded previous release was 0.76.32. The other 13 release directories were superseded.

Before cleanup, the complete release tree was archived uncompressed on the attached USB stick and compared with the source using `tar -d`. The 132 MB archive's SHA-256 is `2f5fd282ba54cbfc33a0bf31d9a2db57171ec9b80abee4fcb8f6f14f8ce55354`. The USB archive also has release-binary hashes, a SMACK-label manifest, the exact pruned-directory list, and copies of the current/previous pointers. A separate 41 MB transfer-inbox archive was made and verified (SHA-256 `287a5255582ad14ddd07da01d95071c7e99c55e8b5f0430a7283a0d9ccded87d`); **the transfer inbox was retained** because it contains recovery helpers.

The first release-prune pass stopped when an older directory contained a saved launcher in addition to its agent. After a read-only inventory, an explicit allowlist pass removed that file and the remaining older directories. The 0.76.37 live and 0.76.32 previous releases were untouched. The final release tree has exactly those two directories and is 15 MB.

Postflight showed **179 MB free (86% used)**. Root remained read only. Home, AppNavi and the live Connect agent were running; Connect reported relay online, WiFi kept its internet route, and wired root SSH worked on ports 22 and 2222. No service was restarted. The archive is private deployment material; verify its SHA-256 and per-binary hash and restore its SMACK label before using an older release. Detailed commands, the partial-stop recovery, and receipts are in the private capacity ledger.
