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

For a recurrence, check the wired recovery route and gateway first.
Reassociate once only when WiFi reports connected but the gateway does
not respond, then verify both routes and a harmless GSC command. The
private runbook records the exact before/after receipts and process
cleanup: `docs/firmware/GSC_WIFI_RECOVERY_20261214.md` on branch
`codex/replay-runbook-20261214`.
