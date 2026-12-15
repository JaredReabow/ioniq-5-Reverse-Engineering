# Gen5W window-control evidence, 2026-12-14

The installed Connect UI lists window open, close and ventilation, but
marks them unavailable. Retained stock voice logs show recognition of
driver-window and general-window open requests, followed by a stock
precondition failure and “This feature is not supported.” No stock
window command or CAN payload was established from that trace.

Stock AppVH contains window availability/status code. A retained candidate
changes one capability byte, but it does not add a command handler. It has
not been installed on the head unit. An isolated x86-64 replay started
AppVH worker threads but exited during QML initialization before the
retained SDS request could be delivered, so the absence of a dispatched
window frame in that run is inconclusive.

The next useful replay needs the complete stock `/app` QML/runtime and a
binary `SDS_MESSAGE_ST` fixture. The detailed binary hashes, offsets and
replay receipt are in `docs/firmware/WINDOW_CONTROL_PATH_20261214.md` on
private branch `codex/window-path-20261214`. No live vehicle command,
head-unit patch or SSH change was made for this analysis.

A targeted audit of the retained USB and recovery archives found no
complete `/app/lib` runtime and no binary `SDS_MESSAGE_ST` recognition
buffer. Five vendor libraries used by AppVH are missing from those
archives. `BaseScreen.qml` itself is embedded in the stock binary. An
offline replay cannot be completed from the retained backup alone; the
missing inputs must be acquired before retrying. The 39 GiB navigation
payload was outside this targeted audit.

The 2026-12-15 offline follow-up recovered the separate LPTE and AppVH
candidate artifacts. The LPTE support-check candidate reaches the stock
logical window workflow and driver-open transition `38100`; its receipt
explicitly contains no actuator frame. The AppVH candidate changes a startup
verification byte. Generic MICOM send methods are present in AppVH, but no
call from transition `38100` to a particular method or argument bytes was
established. Window actuation therefore remains unverified. The next bounded
offline step is to trace that transition consumer to a concrete stock send
call before any vehicle trial.
