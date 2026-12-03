# AU region live checkpoint - 2026-12-02

## Result

The AU country-12 AppSetup candidate is installed and running on the owned
Gen5W test unit. This is a live installation/process qualification, not yet a
claim that every product-visible region consumer reports Australia.

## Exact live evidence

- Boot: `REDACTED-PREPARATION-BOOT`
- Generation: `gen-20261201T175519Z-24955`
- AppSetup stock SHA-256:
  `5221ed11a7945eee448c39f8c0a6b52ee2e3130ff8df5fb8b0a9d1c2343200b3`
- AppSetup AU country-12 candidate SHA-256:
  `e54af1104d34b9d530567e730525494cc5b021147e8ab5949a4a09c6e9bc646e`
- Running PID: `25324`
- Preserved critical-argument SHA-256:
  `2c1bf833a5132ac23f96dcc5443a5dedff997b8dce7d3a4fed93a11c5af52f90`
- One read-only bind is visible at `/app/bin/AppSetup`.
- `/dev/root` remains read-only.
- Wired root SSH remains listening on `10.42.0.1:22` and an established
  recovery session was observed.
- oFono remained active while modem properties stayed `Powered=false` and
  `Online=false`; no modem/APN/radio write was made.
- Deployment and reload receipts both report version `0.7.1`, with deployment
  `state=applied` and reload `state=complete`, `phase=verify`.
- The eight newest DLT files after reload were checked for AppSetup's
  `currentRegion:` model-field dump. No such line was present, so the native
  country value was not independently observed in this session.

## AU modem/APN evidence

The official AU `au_le22` modem archive with SHA-256
`3c475fbfe4d8aa8ad2746dc83e577ef7ca010b28679529d97e90f783dad21fdd`
was decrypted offline with the existing Gen5W TE2 tool. TE2 metadata, gzip,
tar and all 22 inner MD5 entries verified. The decrypted tar SHA-256 was
`1ecc8930c626367bad2fabed3d114d8a998e9edb881e3a29bd50919850f0903c`.
Its 39 members contain modem UBI images, including `NON-HLOS.ubi`,
`mdm9607-sysfs.ubi` and `persist.ubi`, but no plain APN/profile/config member
or printable APN value. Read-only UBI extraction subsequently completed for
all three images. The extracted modem rootfs contained `etc/qmi_ip_cfg.xml`,
`etc/data/qmi_config.xml`, `etc/data/qmi_ip_cfg.xml`,
`etc/data/netmgr_config.xml` and `etc/data/dsi_config.xml`; none contained an
APN field value, profile ID or profile path. The extractor emitted only
expected device-node permission warnings and no CRC, corruption or block-read
error. Private plaintext and the temporary extraction environment were
removed after inspection.

The authentic AU APN remains unresolved. The missing source is an authentic
AU `mofgen2.conf` or MOFManager's actual default/template entry for
`APN.address`. No consumer APN has been guessed or installed.

## Remaining acceptance

- Find a native AppSetup/Settings/Home getter, state file or visible UI result
  that reports country 12/Australia.
- Determine whether the bind is intentionally made persistent or must be
  re-applied after a head-unit restart.
- Recover an authentic AU `mofgen2.conf` or MOFManager default/template entry
  before any APN/modem activation attempt.

## AU navigation inactive-slot preparation - 2026-12-03

Version 1.0.6 completed a fresh physical preparation transaction on boot
`REDACTED-PREPARATION-BOOT`. The transaction captured all 181,179
inactive-slot paths before mutation, admitted 4,271,680,096 bytes of required
extra payload against 4,343,230,464 available bytes, and required no stock-file
pruning. It installed and journaled the complete pinned Australian map and
AppNavi inventories into inactive `/navi`.

Live completion evidence:

- launcher PID `25944` exited;
- state and transaction status are both `prepared`;
- `installed.tsv` SHA-256 is
  `1aa27432b5b426f6ad20e289dd4f4fd0041c4e7d48876d79b148d9d0a2ea6a23`;
- inactive preimage manifest SHA-256 is
  `9c6843d83319208221d6111e67c916dcc59c7c32e7889d7b81367bc6230894e4`;
- pointer preimage SHA-256 is
  `aaa07e84486666083939c04554cab49dc672df6a1d5c4d10a0d29ecbd407201b`;
- `/update/activeNaviPath` still contains `/navi2/Bin/AppNavi`;
- inactive `/navi/Bin/AppNavi` has the pinned AU SHA-256
  `c3f604730b398f6b338684094d88e9842dda11d66662b253d00fe4fe046ff3c4`;
- active `/navi2/Bin/AppNavi` retains stock SHA-256
  `62d6e0b3119b99b3fe322ec3bbe03366e9f71ed40dc18b0323d2a9da0e7fa1a3`;
- both `/navi` and `/navi2` returned to read-only mounts; and
- the independently relaunched read-only verifier exited `0` with
  `VERIFIED: full payload inventory and hashes match`.

The first foreground verifier outlived the Global SSH 60-second command window,
so its terminal output was lost. It was allowed to finish, confirmed gone, and
then rerun once as a detached read-only check with an explicit exit receipt.
No activation, AppNavi restart, service restart or reboot occurred.

The private Radxa receipt is outside Git at
`REDACTED-PRIVATE-RADXA-RECEIPT-PATH`.
Its `headunit-state.txt` SHA-256 is
`88d60bfd64baae024da793b8ddc1b79f4d6c8bd7f867ee234da48ee9f05a85e5`
and its `verify.txt` SHA-256 is
`9106159cc9c6703bd90e7f6f95fe2d5a24d0f5329ce8919eaefe446140638140`.

Activation remains a separate consequential checkpoint. Until activation is
explicitly authorized, the vehicle continues to run the stock `/navi2` slot.
