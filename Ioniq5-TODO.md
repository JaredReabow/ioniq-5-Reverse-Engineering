# IONIQ 5 public research status

- Done: record the later Battery and Wi-Fi display repairs, their bounded
  HomeScreen relaunch and the private recovery-copy boundary in
  `docs/STOCK-DELTA.md`.
- In progress: owner visual check of the Battery, Wi-Fi and Tweaks pages,
  followed by a controlled reboot of the revised display state.
- Done: publish a sanitized component inventory of the later EU Gen5W
  bench-unit changes in `docs/STOCK-DELTA.md`.
- Done: the scoped repair restored Tweaks QML and assets; daemon and
  AppHomeScreen process checks passed, and the owner confirmed the tile
  appears and opens on the physical display.
- In progress: confirm the restored Wi-Fi status page opens on the physical
  display and shows the station network and address. Its adapter and station
  passed live and controlled-reboot checks.
- To do: compare the active root image against a verified stock image before
  claiming an exhaustive file-level stock delta.
- To do: independently qualify Australian Settings/Home presentation,
  separate-device Wi-Fi SSH, and long-duration remote connections.
- To do: qualify primary owner SSH installation from a truly stock root and
  document safe external inputs; the current private phases require an
  already active owner-auth service. Global SSH packaging also remains open.
