# Gen5W WiFi and Global SSH recovery, 2026-12-14

Global SSH Connect marked the head unit offline while its local controller
and relay were healthy. Wired root SSH on `10.42.0.1:22` and the backup
listener on `:2222` still worked. The head-unit GSC service was running,
but its WiFi gateway was unreachable: `wlan0` claimed association while
the gateway ARP entry was failed and one-packet gateway/Internet pings
failed.

Through the preserved wired SSH route, one
`wpa_cli -p /run/ioniq-wifi-station -i wlan0 reassociate` returned `OK`.
The gateway became reachable, Internet ping succeeded, the GSC roster
returned online/ready, and a GSC `uptime` command exited 0. No DHCP
signal, GSC restart, SSH change, head-unit reboot, or mount change was
needed. Root remained read-only; AppNavi and Home stayed running.

For a recurrence, check the wired recovery route, current BSSID, lease
and gateway first. If the BSSID changed under the same WiFi name, verify
the exact `wlan0` DHCP client and request one lease renewal before trying
reassociation; then verify both routes and a harmless GSC command. The
private runbook records the exact before/after receipts and process
cleanup: `docs/firmware/GSC_WIFI_RECOVERY_20261214.md` on branch
`codex/replay-runbook-20261214`.

The first recovery was temporary. The head unit roamed between two APs
using the same WiFi name but different IP subnets, kept the old DHCP
lease, and again lost its gateway while reporting association complete.
After verifying the exact running `udhcpc` process and its `wlan0`
hook, one `USR1` lease-renewal signal obtained the second AP's correct
address and gateway. Internet and GSC recovered again; wired SSH,
AppNavi and Home were unaffected. A watchdog pinned to the first subnet
would miss this failure and is being revised before deployment.

Subsequent testing found the GSC command path intermittent: the roster
showed online/ready and one `uptime` completed, but a later `true` command
timed out waiting for the relay stream. Direct wired SSH remained healthy.
An initial port-2222 check used incomplete SSH settings and failed. A
repeat with the Mac's established pinned key and known-hosts file returned
UID 0, so wired ports 22 and 2222 both remain verified recovery routes on
this boot. The head unit's writable partition had only 9.7 MB
free; the revised watchdog source passed 21 fixture tests and read-only
target preflight but still needed a bounded receipt log and scheduler before
activation. Its source and detailed procedure are on the private
`codex/wifi-watchdog-20261214` branch.

The corrected watchdog scheduler 1.0.1 was subsequently installed and its
five-minute timer started. Manual preflight and the first scheduled run
succeeded; the latter reported a healthy gateway and no DHCP signal. Root
remained read-only, AppNavi and Home kept running, and both wired SSH ports
remained available. The scheduler caps its receipts to two 256 KiB files.
Boot persistence and a real DHCP-renewal event still need observation.

A separate GSC command request continued to time out. Restarting only the
head-unit GSC agent left SSH, WiFi, and the applications intact, but the
agent was still connecting and the roster was offline at the immediate
follow-up. Global SSH's remote command path remains unqualified.

After several minutes, GSC returned online and a remote `id -u` request
completed with UID 0. Read-only diagnosis found repeated WiFi roam timeouts
and occasional multi-second gateway and TLS delays. A temporary
`iw dev wlan0 set power_save off` experiment reverted to on automatically
within about 30 seconds, before GSC recovered; causation is unproven.
Three scheduled watchdog runs were healthy with no DHCP signal. Root,
AppNavi, Home and both wired SSH paths remained intact. At that point,
post-reboot behavior had not yet been checked; the check below followed.

An attended head-unit reboot then confirmed the watchdog timer starts
enabled and active. The head unit associated to the other same-name AP
with a stale DHCP lease, leaving its gateway unreachable. Three guarded
manual watchdog runs recorded failures 1 and 2, then signalled the
validated DHCP client once. A correct lease and internet reachability
followed; GSC returned online and a remote UID 0 check succeeded. Root
remained read-only, AppNavi/Home ran, and both wired SSH routes stayed
available. The natural five-minute automatic recovery timing still needs
observation; the real failure was resolved promptly with manual invocations.
