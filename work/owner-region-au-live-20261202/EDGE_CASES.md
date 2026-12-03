# Edge cases

- Python 3 is not available on the live unit; use `region_au_deploy.sh`.
- The reload helper accepts the existing `version=1` launch record and decodes
  `cmdline_b64`; `base64 -d` is required on the unit.
- Run `region_au_reload.sh --generation GEN --capture` after disabling the old
  bind and staging GEN, but before applying GEN. Capture refuses an existing
  launch record and never overwrites it.
- Capture requires stock visible with no target mount, exactly one APPID-60
  process, an admitted predecessor hash, matching boot identity, read-only
  root and wired recovery.
- Reload failure never retries AppLauncher. The coordinator must disable the
  bind and relaunch stock.
- Wired SSH runs in a private mount namespace; use `nsenter -t 1 -m` for
  stage/apply/status/disable/restore.
- Losing the wired listener blocks new apply operations. Disable and restore
  deliberately do not require the listener.
- Normal `disable` must fail closed while the running AppSetup holds the bind.
  Use `disable --detach-busy --generation OLD` only for this reviewed
  migration. It uses `umount -l` after proving the owned mount and process
  identity and writes `detach.receipt` on success or failure.
- Busy detach remains failed if lazy unmount is unsupported, any mount remains,
  stock is not visible, the original PID dies or changes hash/cmdline, or more
  than one AppSetup process exists.
- If lazy detach succeeds but the surviving process resolves through `/`,
  `detach.receipt` records `detail=exe-path`. `reconcile-detach` validates the
  exact recorded state and performs no second unmount.
- After reconcile, capture and reload accept the `/` exe boundary by taking the
  admitted predecessor hash from the matching primary and detach receipts.
  A missing or mismatched receipt fails closed and publishes a failed receipt.
- A mount that exists without any journal entry is foreign and is never
  unmounted automatically.
- A crash after `mount` but before the journal identity write is adopted only
  when the mount source resolves to this generation's staged postimage.
- A changed boot identity invalidates resumption; stage again.
- Bind activation is namespace-local and does not survive reboot. The new
  `region_au_persist.sh` transaction can recreate it on each boot only when a
  separately authorised loader hook invokes the pinned wrapper first.
- The live initial-root loader has no plugin hook and is ordered after
  `multi-user.target`; inserting the transaction into its polling loop would
  not prove that AppSetup starts after the bind.
- The persistence transaction refuses a running AppSetup unless
  `--reload-appsetup` is explicit. A pre-AppSetup boot expects no AppSetup
  process and never restarts unrelated applications.
- A prior admitted `557239b6...` bind is migrated only through an owned
  detach. A changed boot ID stages a new generation; an old generation
  manifest is never resumed.
- The AU pre-launch unit requires the Ethernet, auth and web recovery services.
  If recovery or the pinned hook is unavailable, the oneshot fails before any
  AppSetup bind and the ordinary application launch remains available.
- Installation accepts an absent unit or the exact owned unit only. Foreign
  units, enablement links, receipts, symlinked parents and target drift are
  refused; restore uses the recorded exact preimage.
- The target PID1 namespace has no Python interpreter; live install/restore
  uses the POSIX-shell installer. The Python installer is host-reference code.
- Start the oneshot only after the temporary root-write window has been closed.
  A manual start while PID1 root is writable deliberately refuses
  `root-not-read-only`; remount root read-only, reconcile the installed unit,
  then reset and start only that unit.
- The current live handler-only candidate may be replaced with the startup
  candidate without relaunching stock first: disable its generation, apply the
  new generation, then reload from the old candidate process. The reload
  helper accepts stock or either admitted candidate as the predecessor.
- Replacing an executing or SMACK-labelled AppSetup inode is out of scope; the
  vendor inode is retained and the running process may need a separately
  authorised restart before the bound bytes take effect.
- Native region getters, the startup-region effect, AppSetup
  `NotifyRegionChanged`, AppNavi arguments, AU map assets/entitlement and
  BlueLink provisioning remain unverified.
