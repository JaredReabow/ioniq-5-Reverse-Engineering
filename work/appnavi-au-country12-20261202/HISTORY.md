# History

## 0.4.0 - 2026-12-02

- Add exact AU 260319 AppNavi source and candidate pins alongside every
  retained EU 260128 pin.
- Auto-select the EU or AU offset from exact source size and SHA-256; an
  optional profile assertion refuses cross-profile reuse.
- Make deployment manifests, receipts, journals and status carry the checked
  profile, and refuse cross-profile staging or legacy profile-less manifests.
- Restrict deployment path and tool overrides to test mode.
- Add dual-profile and fail-closed mismatch coverage, including
  production-equivalent target auto-selection, late candidate-hash cleanup,
  receipt-profile mismatch, and EU/AU stale-boot recovery.
- Keep the production deployment UID fixed at 0; the UID override exists only
  inside test mode.
- Replace the initial host-compatible manifest parser before release because
  the target BusyBox rejects `awk -v`.

## 0.3.0 - 2026-12-02

- Add a POSIX/BusyBox target-side builder for a new hash-pinned candidate under
  `/rw_data`; verify source and candidate hashes and the exact patch preimage.
- Refuse existing or symlinked outputs and keep the builder separate from the
  install/mount/launch helper.
- Add fake-root tests for exact output, invalid stock/hash/preimage, and
  destination refusals.

## 0.2.0 - 2026-12-02

- Add a hash-bound, versioned staging and read-only bind deployment helper.
- Add owned-mount disable, exact-stock restore, and stale-boot reconciliation.
- Add fake-root coverage for rollback, missing journals, and reboot recovery.
- Document the offline-only state and the separate unresolved modem APN work.

## 0.1.0 - 2026-12-02

- Add the first offline AppNavi country-12 candidate builder and tests.
