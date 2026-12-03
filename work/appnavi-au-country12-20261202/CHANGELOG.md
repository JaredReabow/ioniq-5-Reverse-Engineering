# Changelog

## 0.4.0 - 2026-12-02

- Add a separately pinned AU 260319 profile at 143,903,376 bytes, SHA-256
  `c3f604730b398f6b338684094d88e9842dda11d66662b253d00fe4fe046ff3c4`,
  offset `0x2befbf0`, and candidate SHA-256
  `7585c9bb092c2626a0af1fc3d4103876155829f7fcb3a8d2883b4ba4bf015181`.
- Preserve all EU 260128 pins and offsets while selecting profiles by exact
  size and SHA-256 in the host and target builders.
- Require matching stock and candidate profiles during staging; bind apply,
  disable, restore and status to one manifest profile and its built-in pins.
- Refuse legacy profile-less and duplicate or mismatched manifest keys.
- Add tests for both exact profile pins, every stock/candidate cross-profile
  pairing, legacy manifests and malformed manifest keys.
- Add production-equivalent target auto-selection and refusal tests, late
  candidate-hash cleanup checks, cross-file pin equality, synthetic Python
  source refusals, receipt-profile mismatch, and EU/AU stale-boot recovery.
- Keep production `EXPECT_UID` at 0 and accept the test UID override only in
  test mode.
- Keep manifest parsing compatible with the qualified vendor BusyBox by
  avoiding its unsupported `awk -v` option.

## 0.3.0 - 2026-12-02

- Add a target-side POSIX/BusyBox builder that reads only the pinned stock
  `/app/bin/AppNavi` and writes a new candidate beneath `/rw_data`.
- Verify stock file type, size, SHA-256, and six-byte function preimage; patch
  only those six bytes; verify the candidate size and pinned SHA-256.
- Publish atomically and refuse preexisting, symlinked, or out-of-root outputs.
- Add fake-root builder tests. The builder only creates a file; it does not
  install, mount, or launch the candidate.

## 0.2.0 - 2026-12-02

- Add a deployment helper pinned to exact stock and candidate identities.
- Stage versioned copies and receipts under `/rw_data`; use read-only bind
  deployment and refuse unknown or drifted mounts.
- Add disable/restore and reboot recovery paths that require the exact stock
  executable to be visible before reconciling a missing mount.
- Add focused fake-root deployment tests. This update remains source-only and
  does not implement modem APN provisioning.

## 0.1.0 - 2026-12-02

- Pin the retained EU 260128 AppNavi source at SHA-256
  `62d6e0b3119b99b3fe322ec3bbe03366e9f71ed40dc18b0323d2a9da0e7fa1a3`.
- Replace only the entry of `CAppManagerComm::getCountryVariant(int,char**)`
  with `mov eax,12; ret` in the generated candidate.
- Pin the generated candidate at SHA-256
  `504e7bdd20a6f7c89d3821f089762bf3f2e10e98c80611d646cb8bf522fa90cf`.
- Refuse changed sources, changed function bytes, existing outputs and symlink
  destinations.
