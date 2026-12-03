# Features

- POSIX `/bin/sh` live deployer for units without Python 3.
- Bounded OEM Settings reload helper with phase receipt.
- Atomic pre-apply AppSetup launch-record capture with no-overwrite semantics.
- Prebuilt candidate admission with exact hash and size checks.
- Current live and new startup-region AppSetup candidate admission.
- Exact AppSetup stock/postimage admission and hash-bound generation.
- Versioned atomic preimage, manifest, journal and receipt.
- Apply, status, disable and restore over a read-only bind mount.
- Explicit busy-bind migration detach with lazy-unmount and process checks.
- Manual reconcile of a successful lazy detach with a `/` executable boundary.
- Separate atomic detach receipt for success and failure recovery.
- Root-read-only, boot identity, symlink, drift and foreign-mount refusals.
- Interruption recovery before and after mount, with idempotent apply.
- Explicitly gated AppLauncher country-12 candidate.
- Manifest-driven reload from stock or either admitted candidate predecessor.
- Boot-bound capture and reload records with exact predecessor hash.
- Exact startup patch byte and disassembly assertions.
- Separate hash-pinned per-boot persistence transaction with fresh
  boot-bound generations and exact repeat-call idempotence.
- Owned prior-candidate migration, stock rollback, and APPID-60-only reload
  without editing the live initial-root loader.
- Pinned loader-hook boundary, source-only tests, and explicit unresolved
  pre-AppSetup ordering gate.
- Dedicated pre-AppSetup systemd oneshot with explicit wired-recovery ordering.
- Bounded readiness gate for all three recovery units and the actual wired SSH listener.
- Atomic exact-unit install/restore transaction with private receipt and
  preimage state on `/rw_data`; the USB failsafe loader is unchanged.
