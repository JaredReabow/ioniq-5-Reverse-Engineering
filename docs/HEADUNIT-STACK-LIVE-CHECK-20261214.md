# Gen5W installed stack: read-only check, 2026-12-14 AEDT

A bounded check through an authenticated remote command route found the
head unit on its expected boot, root filesystem read-only, with about 2 GiB
available memory. SCOURGE 1.1.9 reported six of six stages installed. The
WiFi station was associated with its configured hotspot, had an IPv4 lease,
and passed one public Internet ping and DNS lookup. The owner wired SSH and
independent backup SSH listeners each authenticated as root. The direct
remote administration service also accepted a real authenticated command.

One Home process and one Australian-region AppNavi process (`-cv:12`) were
running. The installed Connect clone was 0.76.29 with its agent and relay
running. The 0.76.32 source release has not been installed. This check did
not trigger Home, Map or a vehicle control, so it does not establish a fresh
physical display or actuation result.

The writable data partition had only 16,144 KiB free (99% used). Connect's
prior release and rollback receipt were preserved. A newer package needs a
version-pinned transaction and a storage preflight before deployment; the
archive should be staged outside the nearly full data partition. Cold-boot
acceptance of the latest UI and WiFi watchdog remains a separate check.

No service, route, mount, Home/AppNavi process, SSH listener or vehicle state
was changed in this baseline.
