# UK Gen5W to Australian navigation: offline preparation

Prepared 2026-11-14 (Australia/Sydney). **The Australian package is already
complete and now independently verified. Australian navigation on this UK unit
remains unproven.** No head unit, Radxa, SSH, flashing, reboot, update medium,
network setting or vehicle was accessed or changed during this preparation.

Acceptance boundary:

1. Reuse or acquire the correct official AU Gen5W package: complete.
2. Verify every declared payload and identify map/application content: complete.
3. Compare the AU content with the installed EU family and identify concrete
   conversion dependencies: complete within the static scope below.
4. Supply reproducible offline inspection and negative-path tests: complete.
5. Identify what must be checked on an authorised bench before claiming AU
   navigation works: checklist supplied; device checks deliberately unperformed.

## Official source and download state

Live manufacturer sources accessed 2026-11-14:

- [Hyundai AU current version table](https://update.hyundai.com/AU/EN/updateNoticePopup/OYE7ct)
  lists 2021–23 IONIQ 5, Standard Gen5W, software
  `NE_E.AUS.S5W_L.001.001.260319`, map `AUS.19.41.47.011.611.0`,
  model `NEAE.S5BLN.AAU`.
- [Official Navigation Updater](https://update.hyundai.com/AU/EN/navigationUpdate)
  is the manufacturer acquisition route. The
  [model selection FAQ](https://update.hyundai.com/AU/EN/faqView/1628)
  instructs matching the unit's software version, so an AU catalogue row does
  not certify a European unit for AU installation.
- [June 2026 notice](https://update.hyundai.com/AU/EN/updateNoticeView/yNDC3y)
  describes map changes and says model/year must match. It distinguishes local
  content from features requiring an active Bluelink subscription and states
  the normal update process does not provide a downgrade.

The existing package was reused at the private local path
`~/Downloads/NaU/2021_22_IONIQ_5_AU`.
There was 262 GiB free before preparation. No duplicate download was needed.
Historical official Navigation Updater log
`~/Applications/Navigation Updater/log/Navigation Updater 2026_10_19-07.log`
records AU/EN selection, model code `1227`, the official provider endpoint
`https://api.map-care.com/api/v3/car/spec/HM/AU/EN/1227`, and retrieval of
`nsum_data/1032/AU/GEN5_WIDE_ECO/system/AUS_GEN5W_ECO_INTFG_Data/...`.
This is historical acquisition provenance, not a claim of a new download or
current CDN URL stability. No credentials or private request headers are copied.

The manifest header is
`+|22389|NE_E.AUS.S5W_L.001.001.260319|HM|2021_22_IONIQ_5_AU|1227|1`.
All **35 payloads**, totalling **9,514,828,145 bytes**, match their declared
size and signed CRC-32, with zero missing, mismatch or skipped files. The
manifest itself is 2,785 bytes, SHA-256
`a961b564ed4074c6a9bb4624f59c4aa48c73d4986ac20300d9b3a7163b3e3f99`.
CRC, MD5 and locally recorded hashes establish consistency and identity; they
do not establish device signature acceptance or cross-region entitlement.

Key encrypted package artifacts:

| Component | Bytes | SHA-256 |
|---|---:|---|
| AU map ZIP | 2,176,363,209 | `f5414e71d4e81a4b6cd85d1d41eda5edcc0833e0743e7b1a29178bc93d576c1c` |
| AU AppNavi envelope | 513,398,820 | `440f32546cc991bb767bb2b5ef6e01ea010eebfdf41af39b22b264889cc68e69` |
| AU rootfs envelope | 879,081,099 | `717690669c56b78085945e84240cbd65dc6a08c84bc693f8a0f33e7e390db415` |
| AU rwdata envelope | 16,613,716 | `de090c04b2d16e45c335136b2cc61b6a01dffcdce7e27f2f8024f1a5060ac976` |

The map's supplied MD5 sidecar is
`6b0b80623b56581cae994b49c02660ce`, matching the independently read ZIP.

## What the contents actually change

Existing `eu-aus-transition.md` and `eu-package-metadata/eu-aus-comparison.json`
compare 36 files per package: 32 common relative paths, six identical and 26
changed; four region-specific paths per package. Rootfs, rwdata, GUI, updater,
modem envelopes and signed kernels differ. Equal architecture does not prove
signed image interchangeability. These are different build dates as well as
regions, so every changed byte cannot be attributed solely to regional policy.

New offline observations:

| Item | EU 260128 | AU 260319 |
|---|---|---|
| Map package | `S5W_MAP_ALL_EUR_18_52_70_012_632_5.zip` | `S5W_MAP_ALL_AUS_19_41_47_011_611_0.zip` |
| Map regular files | 1,236 | 335 |
| Uncompressed map bytes | 34,755,920,931 | 4,267,615,968 |
| Exact nation directory | `Data/Nation/EUR` | `DATA/NATION/AUS` |
| MAPVERSION.bin prefix | `EUR.18.52.70.012` | `AUS.19.41.47.011` |
| Navigation app version | `STD5W.XXX.HMC.260127.60f026f` | `STD5W.XXX.HMC.260319.27dfad9` |
| AppNavi executable size | 143,718,392 | 143,903,376 |
| AppNavi executable SHA-256 | `62d6e0b3119b99b3fe322ec3bbe03366e9f71ed40dc18b0323d2a9da0e7fa1a3` | `c3f604730b398f6b338684094d88e9842dda11d66662b253d00fe4fe046ff3c4` |
| Decrypted AppNavi tar regular files | 128 | 214 |

The AU map is a real ZIP; it contains proprietary map/search/resource files
(`VIT_AUS.haf*`, `.mpd`, `.sgt`, `.scr`, map version files), shared fonts,
AU voice banks and copyright notices. This is not a generic map format such as
OSM/MBTiles. Filenames alone do not document its internal schema or license checks.
Map paths differ in letter case; retain exact case on the target Linux filesystem.

Decrypted AU AppNavi contains `Bin/Config/PRM6/AUS/*` configuration including
`ApplicationConfig.bin`, `MD_Paths.bin`, rendering, search and traffic resources,
plus `AppNavi.sign` and region-specific `.npkg` resources. Of 15 identical member
paths shared between EU and AU AppNavi tars, only four have identical content;
11 differ, including the executable, its signature and all inspected OEM `.npkg`
files. AU has 199 paths absent from EU; EU has 113 absent from AU.
A map ZIP alone therefore omits substantial matching application content.

Both navigation settings databases contain 298 rows and have both ENAU and ENEU
language columns, but their hashes differ. Those columns show included resources,
not that selecting English changes region, unlocks maps or provisions services.
`vrau` and `vreu` fixed voice archives are already common to both whole packages;
regional voice use still needs the matching navigation/configuration selection.

The AU XML, rootfs, rwdata and AppNavi envelopes were decrypted on the Mac using
existing TE2 metadata validation and macOS OpenSSL AES-CBC, with no vendor
executables run. Metadata validation is not a verified OEM signature. Raw outputs
are private under `ioniq research/work/AU-preparation-20261114`.

REA's read-only AU map inspection recorded zero inventory integrity
contradictions: root SHA-256 above, inventory Evidence
`ev_5429c9c2b895dd609d153f9216453387db51b4581605c930d202fb19603e2f6e`,
inspection parent `ev_0ac164f1d45d00355a9457a83649e901a2c90b480d014c9f5f053b330a9bdc53`.
The graph counts the root ZIP occurrence as a file in addition to its 335 member
files. Static inventory does not establish navigation execution. The REA target
was closed after export.

## A firmware swap does not itself change the unit's identity

The saved unit capture `unit-offline-20261113T130317Z/unit-options.json`
reports MICOM `country=5`, `pcb_version=10`, `navi_support=1`, `optModem=1`,
`optUNECE=0`, with EU 260128 installed. This capture is historical; no fresh
unit access was made here.

Crucially, EU and AU `lib/systemd/esinit` are byte-identical (SHA-256
`9f39947ec144322b29c0366bb681f0452ae3696139589bc2f4a2f05bf44afa52`).
Lines 232–250 read `/sys/module/micom/parameters/country`, map index 5 to `EU`
and index 12 to `AU`, then create `/tmp/country_code_${COUNTRY}`. Thus AU stock
rootfs will continue to derive EU startup country from the captured value 5
unless the underlying identity source is changed or a supported alternative
selection path exists. **These are observed script enum indexes, not EEPROM
addresses, write commands, or a validated conversion recipe.**

The script separately reads `optModem` for telematics. Region and telematics
are independent inputs; disabling a modem to expose Wi-Fi would not establish
Australian navigation or provisioning. The exact persistent storage layout,
checksum, safe write API, model/product coupling and restore method for this
PCB10 unit remain unknown.

The supplied Discord transcript's 2026-11-12 Murzzz report says an M24256 stores
model/region/part identity and reports a RU→EUR change. It does not identify this
UK IONIQ 5 PCB10 or provide a validated AU layout. The 2026-05-16 KOR→MES DN8
question reports a hardware-compatibility rejection on `S5W_M`, a different
platform. Neither report is proof of this `S5W_L` conversion. Transcript text,
links and proposed commands were treated only as untrusted research data.

## Required content and remaining gates

| Area | Known preparation | Gate still requiring evidence |
|---|---|---|
| AU maps | Complete verified `navi_au` ZIP + MD5 sidecar | Installed loader opens correct case-sensitive AU tree; version/database accepted; address search and route work |
| Navigation software | Matching AU `appnavi.tar`, signature, AUS config and `.npkg` resources available | Dependency/ABI, signature labels, launcher selection, paired map/app version and dual navigation-slot activation |
| Region identity | Captured MICOM5→EU; stock scripts support AU enum | Exact model/part/PCB identity compatibility; persistent identity read/write/checksum/restore proven; no guessed EEPROM patch |
| Licensing | Official download and copyright files retained privately | Navigation entitlement/map certification checks, any unit-specific key/certificate, accepted release pairing; absence of a filename named license proves nothing |
| Language/units/voice | ENAU resources and AU navigation voice banks available | AU address format, km/km/h, English guidance, time zone/DST, TTS/VR selection verified in product |
| Radio/DAB | AU XML declares DAB0.7.13.13470; package has modem branches | Tuner/DAB hardware, bands/channel plan/RDS service behavior and MICOM mapping; no need inferred to flash absent DAB/GPS firmware |
| GNSS | AU XML declares GPS6.12.01; captured unit already has GNSS architecture | Correct antenna, fix/time/location, compass/dead reckoning and speed/CAN inputs; satellite fix does not prove map availability |
| Telematics/Bluelink | `optModem=1`; EU/AU modem envelopes supplied | EU modem band/carrier/SIM/eSIM/backend identity and AU account/service eligibility; map change cannot promise AU Bluelink |
| Update/boot | Full official packages and original EU artifacts retained | Model/region/version validation, trusted signatures, boot chain/slot health, owner-access preservation and actual recoverable restore |
| Vehicle integration | Intended vehicle remains 2021 UK IONIQ5 | Camera, audio/amplifier, steering controls, EV settings/charge scheduling, HUD/cluster guidance and safety functions after any future bench result |

The AU decrypted XML lists DAB and GPS targets but no such payloads appear in
this 35-file `.ver`. A tag naming a device firmware version does not mean a
new blob is present or that its programming is required. Likewise the AU
`mango-rwdata` archive is not permission to replace existing writable user data.

## Shortest next path, without inventing a patch

1. Keep the verified AU map/AppNavi/configuration set and original EU recovery
   artifacts together privately. Compare the exact AU loader/configuration paths
   against the captured EU launcher/update metadata before preparing any candidate.
2. Resolve the exact PCB10 persistent region/model identity mechanism offline
   from captured code or a matching AU donor identity dump; establish checksum
   and reversal. No byte/offset is proposed by this report.
3. Resolve AppNavi map/entitlement/selection checks and whether a supported AU
   content selection can work while preserving the UK firmware identity. If it
   can, this may avoid an unnecessary whole-firmware region transition. It is an
   investigation option, not an established working method.
4. Only after explicit bench authority, verify a fresh target identity, backup
   coverage and demonstrated restoration. Keep the vehicle out of this stage.
   Test one complete navigation workflow: Australian GPS position → address/POI
   search → offline route → map/guidance/voice → restart persistence. Record
   versions actually used and repeat after a cold boot when authorised.
5. Evaluate radio, telematics and vehicle integration independently. A successful
   local Australian route does not establish AU Bluelink or vehicle suitability.

## Reproduction and tests

Read-only tool `tools/uk_fw/ioniq5_au_navigation.py` v1.0.0 uses only Python's
standard library. It strictly validates every manifest row and relative path,
refuses package escape via symlinks, hashes every payload, preserves ZIP path
case, and optionally hashes a decrypted AppNavi tar without extraction. It
prints JSON only and deliberately never approves conversion. ZIP central-directory
inventory is separate from per-member CRC verification and runtime use.

```sh
/usr/bin/python3 tools/uk_fw/ioniq5_au_navigation.py \
  --package ~/Downloads/NaU/2021_22_IONIQ_5_AU \
  --appnavi '../ioniq research/work/AU-preparation-20261114/decrypted-appnavi.tar'
/usr/bin/python3 -m unittest discover -s tests -p test_ioniq5_au_navigation.py -v
```

Twelve focused tests passed: signed CRC, corruption, traversal, duplicate and
malformed manifest rows, incorrect package identity, external symlink, map case
and bounded claims, and tar member identity/traversal. The actual 35-payload
candidate inspection also completed successfully. The repository coordinator
owns integrated-suite validation and history/changelog updates. Existing installed
firmware and its boot-printed version were not changed.

Private outputs retained for continuing work: `au-integrity.json`,
`au-candidate-inventory.json`, `decryption-report.json`, `au/eu-map-inventory.json`,
`au/eu-appnavi-inventory.json`, selected AU script/DB copies, decrypted component
tars and `rea-map-inventory.json`, all under the authorised private preparation
folder. No temporary server, application, browser tab or device session was opened.

## Requested software region provider: architecture amendment (2026-11-14)

The owner subsequently requested a configurable software region instead of
MICOM-controlled region settings. This amendment is **offline architecture and
installer preparation guidance**, not a claim that the unit has been
reconfigured. Preserve the initial AU package findings above.

### Decision: do not overlay the global MICOM sysfs country file

A bind-mounted regular file over `/sys/module/micom/parameters/country` would
only replace one userspace input. It does not replace raw D-Bus boot replies,
shared memory, navigation content or country selected by application arguments.
It would also affect unrelated watchdog, updater, modem, Bluetooth and
location-policy readers. That is too broad for a UI/navigation region setting.
No kernel parameter, EEPROM byte, MCU protocol, whole boot-info reply or safety
flag should be altered by the software region module.

An ordinary early-systemd service cannot fix the pre-systemd bootstrap either:
actual `/proc/cmdline` uses `init=/lib/systemd/esinit`. That script mounts sysfs,
`/run` and `/tmp`, reads country at lines232–250, uses country for ECNR selection
at365/371, performs filesystem recovery, then **execs systemd at the end**.
`/rw_data` is a separate ext4 mount (mmcblk0p11) in fstab, not a demonstrated
persistent source available at country-read time. Mounting it early would add a
new boot/storage policy. Do not introduce that just to override region.
`/tmp/country_code_*` also gates remote/MOF services; these are not UI-only
markers. Leave them factory-derived in the first software-region profile.

### Consumer inventory and verified bypasses

An exhaustive exact-literal scan of **1,769 recovered ELF files** found these
consumers. Exact-literal coverage is not a proof that dynamically constructed
paths or indirect getters have all been found.

| Input path | Exact target observations | Required treatment |
|---|---|---|
| `/sys/module/micom/parameters/country` | Literal present in `watchdogd`, `MOFManager`, `supplicantmanager`, `vbtd-51`, `vbtd-63`, `AppUpgrade`, `TmsRemoteApp`, `LocationManager`, `TmsFgApp`; esinit reads it directly. | Keep factory view; exclude these services from an initial HMI-only override. Literal presence is a candidate read, not proof of every branch executing. |
| `AskSysBootinfo` | Compiled into TimeManager, ofonod, UserProfileManager, MOFManager, AppEngineerMode, ApplicationManager, AppVH, AppMediaPlayer, micom_fw_updater, AppStandbyClock, AppHomeScreen, AppMPAutoTest, AppSetup, AppLauncher, lightmediascannerd/liblightmediascanner, AppCamera and others. | A sysfs overlay cannot cover this route. Method presence alone does not prove that the consumer uses byte4 for region. Do not intercept generic MICOM transport. |
| Launcher boot decode | `AppLauncher` parses boot-info byte4 into its decoded country field (`0x2b8e5`, field+0x3f), separate from radio/RHD/modem/other packed flags. | Preserve raw data and global decoded vehicle identity. Narrow the presentation-region adapter to child argument construction, not the whole decoded object. |
| Launcher child arguments | Exact `-cv:%1` literal file offset`0x52561`; construction at`0x34567–0x345b8` reads byte`[r13+0x42]`, formats and appends it. | Candidate central HMI launch hook. `-cnt` is a launch counter (`0x17125` increments it), **not country**. Never patch `-cnt`. |
| Settings native startup | `AppSetup` references `-cv` at`0x2d6e76`/`0x2d6eb1`, parses its command-line argument structure and writes the value into engine field+0x98 at`0x2d6f01`. | Startup-argv override is supported by exact code; precedence against later native state must still be measured. |
| Settings/Home native state | `AppSettingModel.currentRegion` drives QML; eco3.0 language/keyboard/clock pages explicitly compare `E_CountryVariantAustralia`. Both Settings and Home connect `NotifyRegionChanged(int)`; Settings connection at`0x30d4bb–0x30d511`, interface`com.lge.hkmc.avn.appfunc.appInterface`. | A cosmetic QML constant is insufficient. Later native region notifications can bypass or replace startup state; exact publisher/precedence remains a coverage gate. Do not inject a global notification as a substitute for a provider. |
| Navigation native startup | EU `AppNavi` exports `CAppManagerComm::getCountryVariant(int,char**)` at`0x2beb570`; it finds the country argument prefix and uses strtol. Exact prefix literal`-cv:` at file offset`0x5fbdde6`. | Native navigation can consume software country through its existing startup API; not proof that all subsystems derive region from it. |
| Navigation shared state/config | `CAppManagerComm::ReadMicomBootDataFromSharedMemory()` at`0x2bff290` reads option data from shared memory; independent `CNaviConfig::GetCountryCode()` and map-region functions exist. | Keep the full shared boot structure unchanged. Its presence is a bypass candidate; inspect actual country-selection call chain before claiming override coverage. Geographic map country/GPS position is distinct from product-region selection. |
| Navigation outermost region | AppLauncher and AppSetup contain `AskNaviOutermostRegion`; launcher asks it before boot info (existing MICOM contract). | Distinct from `-cv`; no validated replacement value/semantics is supplied. Preserve it until specifically traced. |

Installed-capture identities bind AppLauncher SHA-256
`c8d6d56bc254ad0731e81f40bd83aa9b3be6b49bcbd8efb291157a06c4a84268`
and AppSetup
`5221ed11a7945eee448c39f8c0a6b52ee2e3130ff8df5fb8b0a9d1c2343200b3`.
The native addresses above are from these recovered files. AppNavi references
are the EU navigation executable identity recorded earlier, not a demonstrated
current installed AU executable.

### Narrow implementation boundary for the worker

Prepare a module-owned persistent software profile and a **disabled-by-default,
allowlisted HMI startup-argument adapter**. Prefer the existing `-cv` application
interface to changing MICOM state. An AppLauncher-only exec adapter is a
candidate: actual QtCore5.4.1 imports execv, execve and execvp. This establishes
available call surfaces, **not** that every launch flows through an interposable
symbol. The worker must bind and test the exact launch route before enabling
it; unknown launch paths must fail preparation rather than silently claim
coverage.

Keep generated runtime files under one owner-region directory and edit only an
exact-hash-bound startup integration point. `ApplicationLauncher.service` runs
`/app/bin/AppLauncher.sh` after Dbuslaunch/MICOM/pas-daemon. That script itself
sets `LD_PRELOAD=/usr/lib/libEGL.so.1`, so a drop-in that merely sets LD_PRELOAD
would be overwritten. Any integration must preserve the existing EGL preload,
Wayland environment, QV4 flags, working directory and launch semantics, and
support restoring the exact original script. Do not replace a signed stock
executable with a shell wrapper or modify global `/etc/ld.so.preload`.

Suggested worker ownership (coordinator assigns and integrates):
`tools/uk_fw/ioniq5_region_profile.py`, `tools/uk_fw/owner_region/*`, and
`tests/test_ioniq5_region_profile.py`. Existing Wi-Fi profiles, CAN code and raw
vendor artifacts are not part of this ownership. The module owns all allowed
regions, compatibility policy, defaults, config validation and runtime adapter
allowlists; orchestration must call its public API.

Provider contract:

- One strict versioned configuration with `enabled=false` and
  `region=factory` initially. Keep factory identity and effective presentation
  region separately observable. Store active config on existing writable
  `/rw_data` only for the post-systemd HMI stage; missing/unavailable config
  means factory behavior, without early mounts.
- Initial proven source mapping is the factory esinit enum:0KOREA,1USA,2CHINA,
  3GENERAL,4ME,5EU,6CANADA,7RUSSIA,8TURKEY,9NA,10BRAZIL,11JAPAN,12AU,
  13RUSSIA_UKRA,14NA,15PORTUGAL. Reserved/NA values must not be selectable.
  Native QML/AppSetting enum numbers must be bound independently; string order
  is not numeric enum proof. For the first candidate use explicit factory/EU/AU
  capabilities with AU activation gated on native mapping and matching assets,
  rather than accepting arbitrary integers as a region promise.
- `status` reports factory/effective/coverage/profile identity; `plan` is pure;
  `prepare` emits an inspectable inactive candidate. Explicit `apply`/`rollback`
  are separate operations and must refuse wrong target hashes, unknown adapter
  routes, conflicting live profiles, incomplete originals or unsafe config.
  No code path calls an OEM method or writes sysfs, EEPROM, CAN, MCU, power,
  modem, radio, regulatory, UNECE or driving-restriction state.
- Validate config as data, never source shell text. Atomically replace configs;
  reject symlinks/untrusted ownership, malformed/unknown fields, duplicate
  region arguments and ambiguous executable identity. Preserve original args
  and environment exactly when disabled/factory. Limit a supported adapter to
  identified Settings/Home/Navigation entry points; every other executable is
  passed through unchanged. No generic override of AskSysBootinfo or shared
  boot memory is included.
- Rollback restores the original startup integration and removes only owned
  runtime/config files, preserving user data and unrelated active profiles.
  Runtime disable must revert future starts to factory; already-running apps
  require a controlled, separately authorised restart. Do not describe a
  configuration save as immediate whole-unit reconfiguration.

Mandatory tests before delivery: factory byte-for-byte argv/environment
preservation; EU/AU mapping; wrong hash/unknown route refusal; all exec variants
actually used by the target fixture; no inherited adapter behavior in excluded
services; malformed/duplicate args; config missing/invalid fallback; apply and
rollback interruption/repetition; unchanged raw MICOM reply/shared data and
forbidden-write checks. Use actual native getters in an authorised product
session later to test Settings/Home/AppNavi startup and subsequent
NotifyRegionChanged behavior. A mock adapter passing tests is not proof of
native coverage.

### Completion limits and AU content gate

This profile can separate **presentation/navigation region policy** from
factory MICOM identity. It is not yet a universal unit-wide region provider:
normal native notifications, raw-D-Bus readers, navigation outermost-region
selection and map/config semantics remain explicit coverage gates. Do not
silently patch those broader consumers to force agreement.

The verified AU map/AppNavi/configuration set remains required. A software
region choice cannot produce missing map resources, change navigation licenses,
make signed AU software accepted, provision AU Bluelink or guarantee radio
behavior. AU content paths/case and map/application pairing above remain valid.
No firmware, installed startup script, MICOM byte or live process was modified
for this architecture amendment.

### AppSetup late-notification candidate (offline, 2026-11-14)

For the captured AppSetup SHA-256 `5221ed11a7945eee448c39f8c0a6b52ee2e3130ff8df5fb8b0a9d1c2343200b3`, the exact signal connection passes
`NotifyRegionChanged` and `1slotNotifyRegionChanged(int)` to
`QDBusConnection::connect` at `0x30d511`. The handler at `0x29d7f0`
preserves the incoming argument in EBX and stores it at engine offset `0x98`
at `0x29d931` before invoking the Settings-model update. These observations
identify an actual post-startup path rather than a guessed Qt interface.

`tools/uk_fw/owner_region/appsetup_candidate.py` version 0.1.0 can produce a
new private research copy with the handler receiving constant 12. It refuses
different binary hashes and instruction bytes, never overwrites its input or an
existing output, and does not alter MICOM traffic or other processes. The two
fixed-length patches replace a debug-only `gettid` setup/call with assignment
of ESI=12 and a zero return; that debug line therefore reports thread ID zero.
Its captured-EU output SHA-256 is
`557239b6b3627bcfdbcf058a13bfe38a1c4917d6896a2c9d3e2047fd79b0d286`.
The runtime effect and input-to-output mapping are **not yet tested in the
actual Qt application**; the code is an uninstalled research candidate, not a
release or an implementation of startup selection. Changing the ELF also
invalidates its original embedded signature and may affect target execution.

The native application's independent enum mapping, exact launch redirection,
asset compatibility, navigation shared-memory path, Home's separate handler,
and error-safe apply/rollback remain unproven. In particular, the candidate
cannot yet establish that native enum 12 means Australia, nor that startup or
map selection uses it. The existing profile therefore remains inactive and
must not be represented as a completed override. The original executable and
an earlier experimental candidate are preserved unchanged for diagnosis.

### AppSetup late-notification candidate (live qualification, 2026-12-02)

The exact postimage above is now installed as one read-only PID1 bind on EU
260128 boot `REDACTED-PREPARATION-BOOT`. The bounded reload uses
the factory AppLauncher terminate/launch methods rather than replacing the
running inode. Generation `gen-20261201T163408Z-22514` verifies exactly one new
AppSetup process, PID 27428, postimage SHA-256
`557239b6b3627bcfdbcf058a13bfe38a1c4917d6896a2c9d3e2047fd79b0d286`,
APPID 60, matching critical launch arguments and AppManager identity
`AppSetup`. Wired root recovery remains active and root remains read-only.

The first reload attempt preserved a failure receipt because its older stock
launch snapshot recorded `-ck:0`, while the factory relaunch generated
`-ck:4`. The coordinator disabled the owned bind after terminating only
AppSetup, relaunched and verified exact stock bytes, then created a fresh
generation. The freshly relaunched stock process also used `-ck:4`, so the
mismatch was a stale snapshot rather than candidate-specific behavior. The
second bounded reload passed without weakening the argument check.

This closes installation and process-identity evidence only. No direct getter
has yet proved the Settings model's visible current region, no operator-visible
AU screen was recorded, and navigation, Home, MOF, MICOM, maps and persistence
remain unchanged or unverified. The candidate must therefore still not be
described as a full Australian conversion.
