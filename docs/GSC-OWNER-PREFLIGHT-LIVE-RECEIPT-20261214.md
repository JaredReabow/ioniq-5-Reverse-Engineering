# Gen5W Global SSH automatic owner recovery, 2026-12-14

This is the public live-state receipt for the versioned Global SSH owner
preflight in the private Ioniq-5 repository. It contains no enrollment
identity, relay token or SSH private key. The head unit is a Gen5W Linux
4.1.27 unit with systemd 225, a read-only ext4 root and writable data
partition.

An earlier controlled boot left Global SSH in a restart loop. Its
version-2 owner marker referenced an absent PID, while no client process
remained. The marker was preserved by atomic rename before manually
starting the existing service. That was a recovery on one boot, not an
automatic fix.

The new helper 0.1.1 runs as `ExecStartPre` from a new additive service
drop-in. It permits a missing marker, preserves a provably stale marker
under a unique private name, and refuses ambiguous or still-live ownership.
It does not print the marker token. The drop-in adds a six-start limit
within 120 seconds using syntax verified against systemd 225. The existing
service file and Home drop-in remain unchanged. A separate transactional
installer 0.1.4 pins their hashes, the exact root device mapping and both
wired SSH listeners; it restores root read-only and does not restart the
service. A versioned rollback bundle remains on the unit.

Seven host fake-root tests passed. The first live read-only plan refused
the firmware's `/dev/root` alias. Mount inspection proved the root was
ext4 on block `179:5`; the installer was corrected to require matching
read-only state in both mount tables and that exact mapping. A temporary
systemd verification also corrected the retry-limit section. Neither
rejected check changed the running service. The corrected live plan passed.

One install returned root read-only and left the existing Global SSH PID,
Home, AU AppNavi and both wired SSH routes intact. The loaded service
reported the new drop-in. A deliberate restart of only Global SSH returned
one active client and an authenticated root command through its remote
control route.

After one controlled head-unit reboot, an initial new boot ID answered
wired SSH briefly; both wired ports then timed out as a second boot
occurred. Its cause is not established. On the later boot, systemd reported
the preflight exiting successfully, and a **new** stale-marker preservation
directory appeared at seven seconds of uptime, before the clock synced.
Global SSH stayed active as one process and accepted authenticated root
commands. Both wired SSH ports returned and authenticated. Root was ext4
read-only; WiFi had its hotspot lease and default route, DNS resolved, and
one public Internet ping succeeded. The current-state checker passed all
16 stack checks, including SCOURGE 1.1.9, Connect 0.76.32, Home and
Australian AppNavi. A 1920×720 compositor capture showed a normal Home
screen. No vehicle command or Map interaction was sent for this receipt.

The source, exact command sequence, artifact hashes, unit preimage archive,
failure cleanup and rollback procedure are recorded in the private
`docs/firmware/GSC_OWNER_PREFLIGHT_INSTALL_20261214.md`. The extra boot
requires investigation before it can be called a clean single reboot.
