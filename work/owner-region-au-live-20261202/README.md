# AU presentation-region deployment bundle

Version 0.7.3 prepares a reversible AU presentation-region activation from
`/rw_data/owner-region-au`. It accepts the exact retained EU AppSetup as the
preimage and either the current live or new startup-region postimage as the
activation target. It creates a private generation with both files, then
bind-mounts the postimage over `/app/bin/AppSetup` and remounts that bind
read-only. The vendor file under `/app` keeps its inode. No reboot is
performed, and no firmware, region identity, MICOM, telematics, map asset or
vehicle control is touched.

The 0.7.1 change is modelled and synthetically tested; no device was contacted
while producing it. The current live identity above comes from the retained
qualification record, and no AU presentation or navigation effect is claimed
for the new startup-region postimage.

The source bundle also contains a separate, hash-pinned per-boot transaction
for a future loader integration: `region_au_persist.sh`, invoked through
`region_au_loader_hook.sh`. It stages a fresh boot-bound generation and uses
the existing deploy/reload APIs to preserve stock, one read-only bind,
APPID-60-only reload and rollback. The live
`/etc/initial_root/run_stuff_loader.sh` is unchanged. Its current ordering has
no pre-AppSetup plugin point, so reboot persistence remains unqualified; see
[PERSISTENCE.md](PERSISTENCE.md).

Version 0.7.3 adds a dedicated pre-AppSetup systemd oneshot. It requires the
three wired recovery services, verifies the exact hook SHA-256, completes the
AU bind transaction before `ApplicationLauncher.service`, and leaves the USB
failsafe loader unchanged. The target-root installer records exact preimage
state and supports deterministic restore; see [PERSISTENCE.md](PERSISTENCE.md).
The live unit has no Python in PID1's namespace, so
`install_ioniq_owner_au_region.sh` is the target installer; the Python version
remains the host-side reference implementation.

The unit hash-checks and runs `region_au_readiness.sh` before the existing
loader hook. The helper waits at most 60 seconds for all three recovery units
and the actual wired SSH listener; timeout fails closed without applying the
AU bind.

## Live qualification on 2026-12-02

Generation `gen-20261201T175519Z-24955` was applied on boot
`REDACTED-PREPARATION-BOOT`. Detach reconciliation completed
without a second unmount, capture recorded the admitted predecessor, the new
candidate was bound read-only, and the AppSetup-only reload moved PID 27428 to
PID 25324. The new process executable hashes to
`e54af1104d34b9d530567e730525494cc5b021147e8ab5949a4a09c6e9bc646e`;
its critical-argument hash is
`2c1bf833a5132ac23f96dcc5443a5dedff997b8dce7d3a4fed93a11c5af52f90`
and argv still contains `-cv:5`. Exactly one read-only target bind is present,
`/dev/root` remains read-only, wired `10.42.0.1:22` remains listening and has
an established recovery session, and oFono reports the modem `Powered=false`
and `Online=false`.

No bounded AppSetup journal line exposed the consumed country value. These
checks therefore verify the installed/running country-12 candidate and the
recovery boundary, but not yet a visible AU presentation, a native country
getter, map entitlement or restart persistence.

The exact 0.7.3 unit is installed, enabled and `active (exited)` on boot
`REDACTED-LIVE-BOOT`. Its boot receipt reports
`state=already-au`; PID1 and the running AppSetup process see the exact
country-12 candidate through one read-only bind, AppSetup maps 16 AU
translation resources, AppNavi runs the AU binary with `-cv:12`, root is
read-only, and the owner Ethernet, auth and web services are active. SCOURGE
also verifies 6/6. This verifies the installed current-boot integration only;
no cold reboot has qualified the new readiness timing.

## Exact pins

| Item | SHA-256 | Size |
|---|---|---:|
| AppSetup stock | `5221ed11a7945eee448c39f8c0a6b52ee2e3130ff8df5fb8b0a9d1c2343200b3` | 15,043,040 |
| AppSetup current live postimage | `557239b6b3627bcfdbcf058a13bfe38a1c4917d6896a2c9d3e2047fd79b0d286` | 15,043,040 |
| AppSetup startup-region postimage | `e54af1104d34b9d530567e730525494cc5b021147e8ab5949a4a09c6e9bc646e` | 15,043,040 |
| AppLauncher stock (gated) | `d00efd1363dcaef2c3c5b3c5aefc01d0eea99dce84d60647ab036ce65113e2e0` | 407,720 |
| AppLauncher country-12 (gated) | `033a0fbfd1e536395624d4e23c5ca08e3794beea2375b58f331ecc8589d52e7a` | 407,720 |
| POSIX unit installer | `21550cf2fb9df5fbc51a7c51b5a698d9c92368013cc94a5c1d4d12c81c508a52` | 14,655 |
| AU readiness helper | `af745c9843c49e4727a41165a556447cf20c1911501bd7ccfcf2a56e0ac7cd44` | 2,437 |
| AU persistence unit | `0fb446df6a1b86729902e8455404a997ad52fb576ac0f3a536430910098ee554` | 954 |

The startup-region postimage applies all three pinned edits from
`tools/uk_fw/owner_region/appsetup_candidate.py`: the two notification-handler
edits at `0x29d7f7` and `0x29d819`, plus the startup parser override
`0x2d6efc: 48 89 df 8b 02 -> 53 5f 6a 0c 58`. Its digest was computed from
the retained stock at `work/live-preinstall-20261114/rollback/app/bin/AppSetup`.
The current live postimage is admitted for preservation and migration. The
AppLauncher candidate stays behind `--allow-unqualified-launcher` because its
constructor has six direct callers and is not admitted for live use.

Country 12 is the stock `esinit` AU observation. This bundle does not claim
that every native getter uses that enum.

## Live shell commands

The live unit has no python3. Use `region_au_deploy.sh`, which needs only
`/bin/sh`, `sha256sum`, GNU `stat`, `mount` and `umount`. It uses no `awk`.
The unit's wired
SSH uses a private mount namespace, so every command runs through
`/usr/bin/nsenter -t 1 -m`. Replace `root@10.42.0.1` only if the pinned wired SSH
wrapper uses another host or port.

```sh
scp work/owner-region-au-live-20261202/region_au_deploy.sh \
    root@10.42.0.1:/rw_data/region_au_deploy.sh
```

Build the new postimage offline with:

```sh
/usr/bin/python3 tools/uk_fw/owner_region/appsetup_candidate.py \
    work/live-preinstall-20261114/rollback/app/bin/AppSetup \
    /private/tmp/AppSetup-AU-e54af1
```

For the current live unit, preserve its existing generation and run the
required order. The new generation is already staged on the unit as
`gen-20261201T175519Z-24955`:

```sh
/usr/bin/nsenter -t 1 -m -- /bin/sh /rw_data/region_au_deploy.sh status
/usr/bin/nsenter -t 1 -m -- /bin/sh /rw_data/region_au_deploy.sh disable \
    --detach-busy --generation gen-20261201T163408Z-22514
/usr/bin/nsenter -t 1 -m -- /bin/sh /rw_data/region_au_reload.sh \
    --generation gen-20261201T175519Z-24955 --capture
/usr/bin/nsenter -t 1 -m -- /bin/sh /rw_data/region_au_deploy.sh apply \
    --generation gen-20261201T175519Z-24955
/usr/bin/nsenter -t 1 -m -- /bin/sh /rw_data/region_au_deploy.sh status
/usr/bin/nsenter -t 1 -m -- /bin/sh /rw_data/region_au_reload.sh \
    --generation gen-20261201T175519Z-24955
```

Normal `disable` fails closed while AppSetup keeps the bind busy.
`--detach-busy` is the explicit migration path: it proves one owned read-only
bind, the receipt/generation/journal identity, exactly one APPID-60 process
with an admitted hash, and its exact command line before calling
`umount -l`. It then requires mount count zero, stock visible, and the same
live process/hash/cmdline. The util-linux `umount` on this unit advertises
lazy support.

If the lazy detach completed but the running process resolves through `/`
rather than `TARGET` or `TARGET (deleted)`, `--detach-busy` records
`state=detach-failed detail=exe-path` and leaves the primary receipt unchanged.
The explicit recovery command is:

```sh
/usr/bin/nsenter -t 1 -m -- /bin/sh /rw_data/region_au_deploy.sh \
    reconcile-detach --generation gen-20261201T163408Z-22514
```

`reconcile-detach` performs no second unmount. It revalidates the detach
receipt, zero target mounts, stock visibility, the same PID/hash/cmdline,
APPID 60 and the `/` executable boundary, then writes `detach.receipt
state=detached` and the primary receipt `state=disabled`.

`stage` requires the listed candidate's exact size and hash. `--capture`
records the still-running AppSetup PID, allowed predecessor hash and exact
command line into the staged generation before any new bind is applied.
`apply` then exposes the new candidate to future AppSetup starts and the final
reload performs the single AppSetup restart.

The staged candidate is supplied by the operator; no vendor binary is included
in this bundle. `.../AppSetup-AU-e54af1` must have size 15,043,040 and SHA-256
`e54af1104d34b9d530567e730525494cc5b021147e8ab5949a4a09c6e9bc646e`.

Stage and apply require UID 0, a read-only root, the PID1 mount namespace, a
wired SSH listener on `10.42.0.1:22`, the exact stock hash and no foreign
mount at `/app/bin/AppSetup`. Disable and restore omit the wired-listener gate
so recovery remains possible if that listener disappears.

## Settings reload

Before apply, capture the currently running AppSetup into the new generation:

```sh
/usr/bin/nsenter -t 1 -m -- /bin/sh /rw_data/region_au_reload.sh \
    --generation gen-YYYYMMDDTHHMMSSZ-PID --capture
```

Capture requires the old bind to be disabled, stock to be visible, no mount at
the target, one AppSetup process with APPID 60, an admitted predecessor hash,
the manifest boot identity, read-only root and the wired listener. It writes
`appsetup-launch.before` atomically and refuses to overwrite an existing
record.

After the new bind is active, run the bounded OEM reload helper:

```sh
/usr/bin/nsenter -t 1 -m -- /bin/sh /rw_data/region_au_reload.sh \
    --generation gen-YYYYMMDDTHHMMSSZ-PID
```

It reads the generation `appsetup-launch.before` record (`version=1`, `pid`,
`sha256`, `appid=60`, `boot_id`, `root_ro`, `wired_recovery`,
`cmdline_b64`), decodes the command line, and computes the critical-argument
hash excluding `-cnt`.
The `sha256` record and the running process may be stock, the current live
`557239b6...` postimage, or the new `e54af110...` postimage. Before any DBus
mutation it requires exactly one matching AppSetup, the manifest's visible
candidate hash, read-only root, exactly one read-only AppSetup mount, the
wired listener, and `ask_binary_name=AppSetup` for APPID 60. It then calls
AppLauncher terminate, launches only if no respawn occurs, and polls for at
most 30 seconds for one new AppSetup with the manifest candidate in
`/proc/<pid>/exe`, APPID 60 and matching critical arguments. Phase receipts
include the before, old-process and target hashes and are written to
`GEN/reload.receipt`.

On failure the helper sends no further AppLauncher or ApplicationManager
requests and records `action=disable-bind-and-relaunch-stock` for the
coordinator.

The Python model (`region_au_deploy.py`) remains for offline analysis only.
It requires Python 3 and is not the live path.

`stage` prints the generation identity. `apply` is idempotent and resumes an
interrupted attempt when the mount source is this generation's exact staged
postimage. `disable` unmounts owned binds and verifies the stock hash.
`restore` does the same, verifies the versioned preimage, and retains it.

An absent receipt with foreign mounts, a foreign mount at the target, a
changed boot identity, a symlinked target or stage directory, a non-read-only
root, a wrong stock or candidate digest, and a PID1 namespace mismatch are all
refused.

## Synthetic verification

```sh
cd work/owner-region-au-live-20261202
sh -n region_au_deploy.sh
sh test_region_au_deploy.sh
sh -n region_au_reload.sh
sh test_region_au_reload.sh
sh -n region_au_persist.sh
sh -n region_au_loader_hook.sh
sh test_region_au_persist.sh
python3 -m unittest -v test_install_ioniq_owner_au_region
python3 -m unittest -v test_region_au_deploy
```

The deploy harness runs 74 checks against fake mount and umount commands and
fake `/proc`, covering the full cycle, busy lazy detach success and refusals,
unsupported lazy umount, remaining mounts, wrong PID/hash, process death,
wrong stock, wrong stock/candidate hashes, wrong size, symlinked candidate and
target, foreign mount, root not read-only, namespace mismatch, absent wired
recovery, failed remount rollback and re-entry, plus reconcile-detach success,
wrong argv0/hash/appid, duplicate process, stale PID and cmdline drift.

The 15 tests use `FixtureHost`, an in-memory bind table over a private
filesystem root. They cover both exact AppSetup postimages, the literal patch
bytes and decoded startup sequence, wrong stock hash, symlink refusal, drift,
foreign mount, non-read-only root, boot change,
apply/status/disable/restore, idempotent apply, the launcher gate, and
interruption before and after bind with re-entry.

`--fixture-root DIR` exposes the same CLI over a synthetic root. The fixture
root must contain `app/bin/AppSetup` with the exact stock bytes and a private
`rw_data` directory. Fixture mount state is recorded in
`.fixture-mounts.json` under that root.

The reload harness runs 67 mocked checks covering atomic snapshot capture,
wrong predecessor hash, duplicate and missing PID, malformed cmdline, boot
drift, no-overwrite, current-candidate and stock predecessors, launch,
automatic respawn, wrong post-launch hash, duplicate processes, non-stopping
Settings, the `version=1` launch record, and every preflight gate.

The persistence harness runs 44 checks over eight focused scenarios: fresh
boot and repeat-call idempotence, a changed boot ID with a stale prior
receipt, stock and owned prior-candidate migration, APPID-60-only reload,
missing wired recovery and candidate-hash refusal, rollback, and the
hash-pinned loader-hook boundary. It uses the real 0.7.1 shell deployer over a
fake mount table and `/proc`; the reload helper is modelled because its DBus
requests are outside this source-only transaction.

The systemd installer suite checks the exact unit identity and ordering,
absent and already-owned installs, idempotence, preimage restoration, status,
foreign units and enablement, source drift, symlinked parents, target drift
and receipt drift.

## Live prerequisites and acceptance

Before any authorised device session, confirm:

- exact unit/firmware identity and the current AppSetup stock hash;
- `/bin/sh`, `sha256sum`, GNU `stat`, `mount` and `umount` are available;
- `/` is read-only and `/rw_data` is writable;
- the command runs in the PID1 mount namespace;
- no foreign mount at `/app/bin/AppSetup`; an existing owned mount must be
  disabled before applying a new generation;
- wired UID-0 recovery and OEM update/recovery remain available.

Live acceptance is a shell `status` report with `state=applied`,
`au_presentation_bound=yes`, `mount_ro=yes`, `root_ro=yes`, and
`visible_appsetup` equal to the new postimage hash, followed by one new
AppSetup process with APPID 60 and preserved critical arguments. The running
argv should still contain `-cv:5`; the parser patch changes the stored value
rather than the launch arguments. That proves installation and process
identity, not the visible product region. Native Settings/Home region
getters, the startup-region effect, AppNavi arguments, AU map entitlement and
restart persistence remain unverified. The current live bind activation is
not boot-persistent: after a restart, expect stock and no owned mount until a
separately authorised integration invokes the pinned persistence hook before
AppSetup starts. The existing loader has no such hook.
