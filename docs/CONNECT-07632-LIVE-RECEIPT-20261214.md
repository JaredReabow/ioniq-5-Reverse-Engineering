# Gen5W Connect 0.76.32 install: observed boundary

The Connect clone's 0.76.32 source and guarded agent package were built from
a pinned commit. Two Linux amd64 builds were byte-identical, and the
version-owned transaction passed 16 fake-root tests. The package archive
SHA-256 is
`81712464099b7f238c7ed8eb0936c5529bdeac6ac28a083638797e6188e313a7`;
the agent SHA-256 is
`8f22757629c2c2bd5227936cfbeea7a83fd401c3b3b6584b629f1b7a7f6b0bf3`.
The private repository retains the exact build recipe, pins, installer,
tests and rollback procedure.

The head unit's writable data partition had only 16 MiB free. Two old
staging directories were copied to a hash-verified Mac backup before their
transfer copies were removed; the installed release and rollback receipt
were preserved. The new archive was staged in tmpfs. The installer's
read-only plan passed its exact old-release, launcher, artifact and free-space
checks, then install restarted only the Connect agent. The live agent
reported version 0.76.32, running and relay online. Root remained read-only,
Home and Australian AppNavi stayed running, and primary and backup wired SSH
remained available.

After one controlled head-unit reboot, the new Connect agent again reported
0.76.32 and an online relay. SCOURGE reported all six stages installed,
WiFi associated with its lease, AppNavi held Australian map files, and a
compositor screenshot showed a normal Home screen. No vehicle command was
sent to qualify the new relay path, and Map route guidance was not repeated.
The updated read-only stack checker 1.4.12 passed all 16 checks on that boot,
including Connect's release/receipt, restored UI generation, Home and AU
AppNavi process, and both wired SSH listeners.

Direct Global SSH needed manual recovery after reboot. The client entered
a restart loop because its persisted core-owner marker referenced a dead
process. With the service stopped and no client process present, the marker
was preserved by atomic rename and the existing service started once. The
head unit returned online and accepted an authenticated command. A guarded
boot-time repair and another reboot test were still required at the time
of this receipt. They are now documented separately in
`GSC-OWNER-PREFLIGHT-LIVE-RECEIPT-20261214.md`: the later boot did
automatically preserve a stale marker and restore authenticated access.
