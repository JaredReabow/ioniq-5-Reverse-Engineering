# AppNavi Australian country candidate

Version 0.4.0 contains offline candidate builders and a gated, reversible
deployment helper for the exact retained EU 260128 and AU 260319 `AppNavi`
images. The candidate changes AppNavi's country-variant return to 12
(Australia). It does not change MICOM identity, MOF configuration, carrier
provisioning, BlueLink networking, GPS, or the AppLauncher argument passed to
other applications. In particular, it does **not** configure an Australian
modem APN.

## Candidate identity

Each source is pinned separately. Exact size and SHA-256 select one profile
before any output is written:

| Profile | Source size | Source SHA-256 | Patch offset | Candidate SHA-256 |
| --- | ---: | --- | ---: | --- |
| `eu-260128` | 143,718,392 | `62d6e0b3119b99b3fe322ec3bbe03366e9f71ed40dc18b0323d2a9da0e7fa1a3` | `0x2beb570` | `504e7bdd20a6f7c89d3821f089762bf3f2e10e98c80611d646cb8bf522fa90cf` |
| `au-260319` | 143,903,376 | `c3f604730b398f6b338684094d88e9842dda11d66662b253d00fe4fe046ff3c4` | `0x2befbf0` | `7585c9bb092c2626a0af1fc3d4103876155829f7fcb3a8d2883b4ba4bf015181` |

The candidate changes the first six bytes of
`CAppManagerComm::getCountryVariant(int,char**)` from `41 57 41 56 41 55` to
`b8 0c 00 00 00 c3` (`mov eax,12; ret`). A requested `--profile` must match
the exact source identity; it cannot redirect an EU image to AU pins or the
reverse. The builder refuses unknown sizes, hashes and function-entry bytes.

## Build and test locally

Build only to a new destination; the source is never modified. The optional
profile assertion defaults to exact size-and-hash auto-selection:

```sh
python3 appnavi_country12_candidate.py /absolute/path/to/AppNavi \
  /absolute/new/path/AppNavi-AU-country12
python3 appnavi_country12_candidate.py --profile au-260319 \
  /absolute/path/to/AU/AppNavi /absolute/new/path/AppNavi-AU-country12
```

Run both focused harnesses from this directory:

```sh
python3 -m unittest -v test_appnavi_country12_candidate.py
sh test_appnavi_country12_target_build.sh
sh test_appnavi_country12_deploy.sh
```

On the head unit, the target-side POSIX/BusyBox builder reads only the pinned
`/app/bin/AppNavi` stock path. Run it as root and choose a new destination under
`/rw_data`:

```sh
appnavi_country12_target_build.sh --output /rw_data/AppNavi-AU-country12
appnavi_country12_target_build.sh --profile au-260319 \
  --output /rw_data/AppNavi-AU-country12
```

It selects the EU offset `0x2beb570` or AU offset `0x2befbf0` from the exact
stock identity, verifies size, SHA-256 and the six-byte preimage, copies stock
to a private temporary file, patches those six bytes, and checks the
profile-specific candidate size and full SHA-256 before atomic publication. It
refuses existing outputs, symlinks, and paths outside `/rw_data`. It only
creates a candidate file: it does not install, mount, or launch it.

## Deployment helper interface

`appnavi_country12_deploy.sh` is intended to be copied to and invoked on the
head unit only after a future, separately authorized live session. It requires
root, the PID 1 mount namespace, the root filesystem mounted read-only, the
wired recovery listener at `10.42.0.1:22`, and an exact EU or AU stock and
profile-specific candidate. `stage` rejects a stock/candidate profile mix. The
generation manifest, receipt, journal and status identify the selected
profile. `apply`, `disable` and `restore` validate exactly one `profile`,
`stock`, `candidate` and `size` manifest entry against built-in pins, then use
that checked manifest profile. Legacy or malformed profile-less manifests are
refused.

```sh
appnavi_country12_deploy.sh stage --candidate /path/to/AppNavi-AU-country12
appnavi_country12_deploy.sh status
appnavi_country12_deploy.sh apply --generation GEN
appnavi_country12_deploy.sh status
appnavi_country12_deploy.sh disable --generation GEN
appnavi_country12_deploy.sh restore --generation GEN
```

Use the generation printed by `stage`. `disable` removes only a bind mount
whose mount identity, read-only state, candidate inode and hash match the
helper's journal. A foreign or changed mount fails closed. `restore` performs
the same disable, then verifies the visible executable and versioned stock copy
against the exact stock pin. After reboot, the helper can reconcile a missing
bind only when the exact stock executable is visible. It does not overwrite an
unexpected executable. If any identity check fails, stop and reconcile through
wired recovery rather than forcing an unmount or replacement.

## Qualification boundary

These sources and fake-root tests have been checked locally only. Nothing in
this bundle has been copied to or installed on the head unit. The modified
postimages are not covered by the original vendor signatures; runtime
acceptance, SMACK behavior, AppNavi launch, Australian map/config availability
and routing remain unverified. A successful country-12 return alone does not
prove AU maps or navigation work. Do not describe this as a full Australian
region change or as a modem/APN implementation.
