# Gen5W Connect V4R4 boot result — 2026-12-15

This is a physical head-unit result for the label-only V4R4 Home overlay.
It changes the existing `tailgate.open` button text to **Open tailgate**.
It does not install a new Go agent or claim tailgate Close works. The
installed agent remains 0.76.37; the QML label comes from source 0.76.42.

The private repository's `tools/uk_fw/connect_v4r4_label_promotion/` contains
the pinned builder, no-write planner, stager, promoter, tests, full hashes,
and rollback procedure. Its V4R4 generation has 98 regular files and no
AppleDouble members. An initial staging check used `find -quit`, which the
head unit's BusyBox rejects. The corrected stager 0.1.1 and promoter 0.1.4
enumerate symlinks and reject any found. The promoter's complete no-write
plan passed before it applied the matching helper and pointer, preserving
the V4R3 pair in a separate rollback directory. Root returned read-only.

After one reboot, boot ID `e54e59b9-3f09-474f-8dac-a3e41327e6a6`
produced a receipt with `MOUNT=component`, `MOUNT=HomeScreen`, and
`RESULT=restored generation=20261215-r6-traffic-v4r4-connect-07642-label`.
The pointer SHA-256 is
`36ce92c2e2d569c1d76843edd2c081bc2c1c74a8f41dd96c7316a448b915dc11`;
PID 1's mounted `HomeScreen/ConnectPage.qml` SHA-256 is
`fb0a765200096a5355ed8de1601c50366b90daf4b0d116519e7f8cfe7371d01a`.
The normal Home dashboard appeared in a 1920×720 compositor image SHA-256
`3f17b3e249f68f2622e63e532ccbdba58645b216fff9036afbb39bc5fbcec70b`.
AppHomeScreen and AppNavi ran, root remained read-only, and both wired SSH
listeners on 10.42.0.1 ports 22 and 2222 were listening.

**Evidence limit:** no Connect page tap or Map → Home interaction was
performed on the V4R4 boot. The unit has no proven remote touch injector;
the previous V4R3 boot holds the latest direct screen interaction check.
The boot receipt and mounted QML hash prove persistence, not that every
button or vehicle actuator works. Tailgate Close, windows, exterior lights,
vehicle-off controls, and Hyundai OEM connected services remain open.
