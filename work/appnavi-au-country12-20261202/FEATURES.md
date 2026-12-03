# Features

- Exact EU 260128 and AU 260319 AppNavi size, hash and function-entry
  admission with automatic profile selection.
- Optional profile assertion that refuses an EU-to-AU or AU-to-EU pin swap.
- Navigation-local country-12 return candidate with exclusive publication.
- Target-side POSIX/BusyBox candidate generation from `/app/bin/AppNavi` with
  profile-specific offsets, exact source/preimage checks, six-byte patch, and
  candidate hash verification.
- Versioned stock and candidate staging with one validated profile in
  hash-checked manifests, receipts, journals and status output.
- Rejection of cross-profile staging and legacy or malformed profile-less
  deployment manifests.
- Read-only bind deployment gated on root, PID 1 namespace, read-only root,
  and wired SSH recovery listener.
- Owned-mount detection, disable, exact-stock restore, and stale-boot handling.
- Fake-root tests for admission failures, rollback, foreign mounts, missing
  journals, reboot recovery, both exact profiles and cross-profile refusal.
