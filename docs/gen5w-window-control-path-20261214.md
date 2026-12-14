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
