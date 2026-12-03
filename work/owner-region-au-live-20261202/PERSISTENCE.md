# Country-12 reboot persistence transaction

Version 0.7.3 prepares the 0.7.1 AU AppSetup transaction for a dedicated
pre-AppSetup systemd oneshot. The existing USB failsafe loader remains
unchanged. Live timing showed `ApplicationLauncher.service` starts near 21
seconds and `initial-root-failsafe.service` near 109 seconds, so the loader is
not a valid pre-launch integration point.

`ioniq-owner-au-region.service` requires the owner Ethernet, auth and web
recovery services, orders after them and before `ApplicationLauncher.service`,
then verifies the exact loader-hook digest and invokes the boot transaction
without `--reload-appsetup`. The target-root installer records its preimage
and receipt under `/rw_data` and supports exact restore.

Before the transaction, the unit hash-checks a bounded readiness helper. It
requires the owner Ethernet, auth and web units plus the actual wired SSH
listener, waiting no more than 60 seconds. This closes the observed race where
unit ordering completed before the listener was available.

## Files and pins

| Item | SHA-256 |
|---|---|
| `region_au_persist.sh` | `2a88aec50b721198645520193904d9e626ac912be7013c163fea73dad13f082f` |
| `region_au_loader_hook.sh` | `8f04cd04a8d515edba46e358d29ca7b0bf4a1ec94e59a1cb0695fed0acb1f216` |
| `region_au_readiness.sh` | `af745c9843c49e4727a41165a556447cf20c1911501bd7ccfcf2a56e0ac7cd44` |
| `ioniq-owner-au-region.service` | `0fb446df6a1b86729902e8455404a997ad52fb576ac0f3a536430910098ee554` |
| Pinned `region_au_deploy.sh` | `6df3c170c728fd59d53a71c6e980570fd5a729db3d8f506eb3a4259ab92d0372` |
| Pinned `region_au_reload.sh` | `66e2225bb3d6353efb48c065401792437687e49c0421b99123777f2e59a12a2e` |

The AppSetup pins remain unchanged:

| Item | SHA-256 | Size |
|---|---|---:|
| Stock rollback | `5221ed11a7945eee448c39f8c0a6b52ee2e3130ff8df5fb8b0a9d1c2343200b3` | 15,043,040 |
| Prior admitted candidate | `557239b6b3627bcfdbcf058a13bfe38a1c4917d6896a2c9d3e2047fd79b0d286` | 15,043,040 |
| Country-12 candidate | `e54af1104d34b9d530567e730525494cc5b021147e8ab5949a4a09c6e9bc646e` | 15,043,040 |

The persistence transaction delegates mount creation, read-only remount,
stock verification and rollback to the already pinned 0.7.1 deployer. It
writes only below `/rw_data/owner-region-au`.

## Runtime layout

Suggested live location:

```text
/rw_data/owner-region-au/persist/v0.7.1/region_au_persist.sh
/rw_data/owner-region-au/persist/v0.7.1/region_au_loader_hook.sh
/rw_data/owner-region-au/persist/v0.7.1/boot.receipt
```

Helpers remain at their existing paths:

```text
/rw_data/region_au_deploy.sh
/rw_data/region_au_reload.sh
```

The default candidate is the already staged exact file:

```text
/rw_data/owner-region-au/gen-20261201T175519Z-24955/appsetup/candidate
```

`--candidate FILE` may select another regular non-symlink copy only when its
size and SHA-256 exactly match the country-12 candidate. The transaction
copies it into a new boot-bound generation; it never uses the old generation
manifest after a reboot.

## Pre-AppSetup invocation

The dedicated oneshot calls only the hash-pinned hook:

```sh
/bin/sh /rw_data/owner-region-au/persist/v0.7.1/region_au_loader_hook.sh
```

The unit verifies the hook digest first; the hook then verifies the exact
`region_au_persist.sh` pin before executing `boot`. No reload option is used,
because systemd ordering requires the transaction to finish before the first
AppSetup launch.

Manual status and recovery commands are:

```sh
/usr/bin/nsenter -t 1 -m -- /bin/sh \
    /rw_data/owner-region-au/persist/v0.7.1/region_au_persist.sh status
/usr/bin/nsenter -t 1 -m -- /bin/sh \
    /rw_data/owner-region-au/persist/v0.7.1/region_au_persist.sh rollback
```

If the transaction is intentionally invoked after AppSetup has already
started, require the bounded APPID-60 reload:

```sh
/usr/bin/nsenter -t 1 -m -- /bin/sh \
    /rw_data/owner-region-au/persist/v0.7.1/region_au_persist.sh \
    boot --reload-appsetup
```

Without `--reload-appsetup`, a running AppSetup causes a refusal before any
new transaction. A pre-AppSetup boot invocation expects no AppSetup process
and does not restart unrelated applications.

## Transaction order

On every fresh boot the transaction:

1. verifies exact helper and candidate hashes, root read-only, PID1 mount
   namespace, and wired UID-0 recovery on `10.42.0.1:22`;
2. reads the current boot ID and deploy status;
3. returns `state=already-au` without creating a generation when the exact
   country-12 candidate already has one read-only owned bind;
4. for an owned prior `557239b6...` candidate, disables that generation,
   using the reviewed lazy busy detach only when the AppSetup process holds
   the bind, and requires stock visible with zero target mounts;
5. stages a new generation bound to the current boot ID;
6. when requested, captures the one admitted running AppSetup before applying
   the bind;
7. applies exactly one read-only bind through `region_au_deploy.sh`;
8. when requested, invokes only the AppSetup reload helper for APPID 60;
9. verifies the exact visible candidate, one read-only mount, stock preimage,
   root read-only and wired recovery before publishing `boot.receipt`.

`rollback` unmounts only an owned bind, verifies stock visibility and writes
`state=rolled-back`. Repeated rollback is idempotent. A foreign mount, an
unmounted non-stock target, a missing helper, a changed candidate, missing
recovery, a duplicate AppSetup process, or a non-read-only root fails closed.

## Live installation and remaining acceptance

The exact unit is installed, enabled and `active (exited)` on boot
`REDACTED-PREPARATION-BOOT`. Its live receipt reports
`state=already-au`; PID1 sees one read-only bind with candidate SHA-256
`e54af1104d34b9d530567e730525494cc5b021147e8ab5949a4a09c6e9bc646e`,
root is read-only, and all three owner recovery services remain active.

The target has no Python interpreter in PID1's namespace. Live installation
therefore uses `install_ioniq_owner_au_region.sh`, SHA-256
`1c73c91cc33b08bf136ff9087f854d1266c9b7b8d24d5b79004e22446895e33a`.
Five focused fake-root tests and target read-only status smoke passed.

The following live acceptance remains required:

Source and fake-root checks do not qualify reboot behavior. A live trial must
still prove:

- the pinned hook completes before the first AppSetup PID exists;
- exactly one read-only bind is visible before AppSetup starts;
- the stock inode and root filesystem remain unchanged and root stays
  read-only;
- wired recovery remains listening and connected;
- failure receipts are written and `rollback` restores stock;
- two reboots preserve the exact country-12 candidate and remain idempotent.

Until a cold reboot passes those checks, restart persistence is installed and
verified only on the current boot; it remains unqualified across reboot.
