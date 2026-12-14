# Gen5W climate button capture helper (2026-12-14)

The private Ioniq-5 repository branch `codex/climate-button-capture-20261214` contains `tools/uk_fw/climate_button_capture/capture.sh` version 0.1.1 and a local fake-monitor test harness.

The helper is receive-only. It records system D-Bus method calls addressed to `/Can` for a caller-selected 1–180 seconds, writes a private bundle under an already-mounted head-unit USB path, and verifies SHA-256 hashes. It sends no D-Bus or CAN message and does not restart services. Its single monitor PID is stopped and reaped at the deadline or on exit.

Local validation: shell syntax, three unit tests (bounded capture and hash, early monitor exit, unmounted output refusal), and Git diff whitespace check passed. No physical head-unit capture has been run with this tool. A successful capture alone would not prove physical actuation; front defrost and rear defog still need synchronized stock-button D-Bus and E-CAN traces with physical readback before their command payloads can be implemented.

The archive and capacity recovery procedure is recorded separately in [the public capacity recovery note](gen5w-rw-data-capacity-recovery-20261214.md). Raw USB capture bundles stay out of this public repository.

Staging receipt: version 0.1.1 was copied to the mounted head-unit USB under `CLIMATE-CAPTURES/capture.sh`; the local and saved-file SHA-256 matched (`7220edf61efdb7bb69720b68851e80255c2cf30abe657fe275ee8c5d05725a3b`). Head-unit shell syntax and version checks passed. No live capture was run during staging. The head-unit Home, AppNavi and Connect processes remained running, with 179 MB free on `/rw_data`.

The first target baseline exposed a crash in its legacy BusyBox `awk` while parsing `/proc/mounts`; monitoring never began. Version 0.1.2 uses shell builtins instead. A one-second target baseline then completed at 2026-12-14 06:17:24 UTC with zero `/Can` calls, as expected without a button press. Its bundle passed all SHA-256 checks and no capture monitor remained. The staged script SHA-256 is `c46c7c3db6170fdc1587893e6deadf508983dc18284ec6fd57ec5fc0797ad5ff`. Physical stock-button capture remains outstanding.
