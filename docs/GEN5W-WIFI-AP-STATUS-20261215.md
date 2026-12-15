# Gen5W WiFi AP mode: current status

Date: 2026-12-15

The head unit's WiFi station is connected to `Juicy Interwebs` and has a
working WAN route. The stock WiFi interface and the SCOURGE Basic/Advanced
pages can display station status and scan for networks. **AP mode is not yet
working or qualified.**

A read-only preflight on the physical unit found that the radio advertises
concurrent AP and managed interfaces. It returned
`PLAN=blocked reason=AP_RUNTIME_UNQUALIFIED` and made no changes. The
subsequent offline-only plan, using saved nonsecret capability and link
excerpts, proposes a separate `gen5wap` AP at 2462 MHz. It reports AP and
managed interface limits and exits blocked with `writes=none`. It is a
planning and rollback contract, not a live hotspot.

Before exposing an AP switch in the UI as operational, a controlled trial
must prove virtual interface creation, a separate authenticator and DHCP
binding, client association, and exact-owner cleanup. An independent
watchdog must remove only the trial AP resources if SSH drops. The rollback
must preserve `wlan0`, its WAN route, wired SSH on ports 22/2222, and the
read-only root mount. The private repository contains the dry-run script,
saved evidence, tests, and full rollback sequence under
`tools/uk_fw/wifi_display_controls/ap_trial/`.

The AP preflight contract test passed. The broader WiFi display suite first
reported five failures due to stale test fixtures: an old 1.0.11 UI version
expectation and a missing static BusyBox timeout fixture. After test-only
corrections, all 48 tests passed. This is local software verification, not
physical AP qualification.

An offline-tested exact-owner cleanup watchdog now exists in the private AP
module (version 0.1.2). Its fake-root tests cover timeout, loss of the trial
parent, reused PIDs, and mismatched interface identity; the existing 24 WiFi
module tests also pass. It never starts an AP. A separate owner transaction
must still create and label the virtual interface, record process identity,
arm the watchdog, and verify real client and recovery behavior before the
hotspot mode can be enabled.

The next owner transaction (version 0.1.3) is **simulation-only**. It rejects
execution against the real root, creates and tears down a fake `gen5wap`,
records process/interface identity, and arms the watchdog before a simulated
ready state. Tests passed for normal cleanup, failures at each setup stage,
and loss of the owner process. Live activation still needs a proven secured
AP authenticator/DHCP invocation and a crash-safe handoff before the
watchdog is armed, followed by physical station/client/SSH qualification.

Version 0.1.4 prearms the simulated watchdog before creating any trial
resource. Fake-root hard-kill tests pass after each setup stage. A kill in
the non-atomic gap between interface creation and identity binding, or
between a process launch and PID binding, produces a blocked receipt and
preserves the unverified resource. Live AP remains disabled; these tests do
not establish a crash-safe physical transaction or a working AP driver.

The version 0.1.5 read-only plan was uploaded and run on physical boot
`e54e59b9-3f09-474f-8dac-a3e41327e6a6`. It exited blocked with
`writes=none`, and found the live station on 2437 MHz rather than the saved
fixture's 2462 MHz. It found no existing trial AP interface or DHCP subnet
conflict. Afterward, the station route, read-only root, AppHomeScreen,
AppNavi, and both wired SSH listeners remained present. No AP interface was
created. A future concurrent AP would have to follow the station's current
channel.

A subsequent two-second physical driver probe created a separate
non-beaconing `gen5wap` interface (type AP, ifindex 15), then removed it with
its exit trap. No authenticator, DHCP, address or route was started. The
station stayed associated with `Juicy Interwebs`; afterward, `gen5wap` was
absent, the WAN route and both wired SSH logins remained, root was read-only,
and Home/AppNavi were running. This establishes virtual-interface creation
on the current boot, but still does not establish a WPA2 beacon, client join,
DHCP, or AP mode persistence.

The first short WPA2 beacon trial on the same boot **failed before an AP was
created**. The second `iw` virtual-interface creation returned ENODEV (-19),
and the Broadcom driver logged `Multi p2p not supported` and
`Failed to get connection idx for p2p interface`. The earlier interface-only
probe had removed its interface, but the driver may still have held its
internal P2P slot; this has not been proven. A
[Broadcom driver source snapshot](https://fuchsia.googlesource.com/third_party/bcmdhd/+/e7ce8d184174f6bcdc02e4b6c8010b8e098e6b10/wl_cfgp2p.c)
shows that message when a second P2P slot is requested without multi-P2P
support. The watchdog conservatively recorded a blocked pending-create
receipt. Independent checks found no trial AP interface or process; station
Internet, both wired SSH listeners, Home/AppNavi, and read-only root remained
healthy. No beacon, PSK, client, DHCP, IP address or route was started. We
stopped AP mutations on this boot and kept the AP switch unavailable.

The private probe was subsequently advanced to 0.1.7 with an offline-tested
receipt fix. When interface creation fails, it records complete cleanup only
after checking twice that no trial interface exists; a partial creation
remains blocked for inspection. This fixes the probe's reporting, not the
driver rejection. Version 0.1.7 has not been run on the head unit.
