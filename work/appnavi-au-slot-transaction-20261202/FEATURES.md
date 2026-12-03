# Features

| Feature | Acceptance coverage |
| --- | --- |
| Version printed at every startup | `tests/run.sh` captures normal output; manual smoke |
| Bounded country-12 live handover | `tests/live-handover.sh` covers success, transient bus registration and recovery paths; physical `LIVE_OK` receipt |
| Runtime patch always restored | focused byte-preimage/write/cleanup tests and physical `410fb65d42` postcheck |
| Australian data is actually consumed | physical AppNavi `-cv:12` command line plus AUS map/search/skin open-file evidence |
| Same-inode pointer activation and rollback | `tests/run.sh` verifies inode stability and partial-write recovery |
| Bounded Radxa reconnect, staging and dry-run | `tests/stage-dryrun.sh` covers seven success/refusal paths and forbids apply/rollback |
| Default invocation is read-only | default fixture tree and pointer comparison |
| Prepare requires exact stock pointer and hashes | prepare success and foreign-state tests |
| Prepare requires both navigation slots read-only | active-rw and inactive-rw refusal tests, no source/snapshot/remount |
| Prepare ignores `/navi2` and `/update` for writes | active tree and pointer byte comparisons |
| Full source inventory is exact | extra AppNavi archive member refusal |
| AU executable hash is fixed in production | source verifier `AU_APPSHA` |
| Map ZIP hash is fixed in production | source verifier `MAP_ZIPSHA` |
| Map and AppNavi inventories are normalized runtime TSVs | `inventory/au-map.tsv`, `inventory/au-appnavi.tsv` |
| Metadata snapshot precedes inactive changes | `inactive-preimage.manifest` |
| Fresh snapshot only; no resume state | every prepare snapshots again; no resume path |
| Snapshot row append failures stop publication | injected row-write failure leaves no manifest and no remount |
| Space pruning is inactive and regional-only | simulated low-space test checks EUR-only plan |
| Per-file temporary extraction and atomic install | hidden `payload.N` temp and rename |
| Case-preserved extraction | AUS config and map fixture paths |
| Ownership, mode and SMACK from stock analogs | AppNavi mode, AUS directory mode and recorded SMACK verifier |
| Exact SMACK labels skip writes | same-label fake root with EPERM `setfattr` succeeds without invoking it |
| Differing SMACK labels fail closed | EPERM test attempts the write, removes temp state and restores `/navi` read-only |
| Full installed inventory and hash verification | tampered payload blocks verify and activation |
| Interrupted extraction cleanup | tar stub fails mid-extract; temp absent and FAILED recorded |
| Pointer preimage captured exactly | activation and rollback hash/byte comparison |
| Activation is separately explicit | `activate` command only |
| Activation changes only the pointer and performs no restart | fixture tree comparisons |
| Rollback restores exact pointer bytes | no-newline preimage test |
| Radxa controller defaults to dry-run | controller harness verifies no activate call |
| Controller pins boot, script, state and live hashes | wrong boot, script SHA, state, pointer and mount refusals |
| Controller admits only two prepared-state versions | 1.0.6 and 1.1.1 pass; 1.1.0 and arbitrary versions stop before verify |
| Controller uses target-only inspection | wrapper receives every target shell snippet |
| Controller records atomic receipts | 0700 run directory, stdout/stderr/rc and no pending residue |
| Controller activates once and recovers once | stock-failure, AU-failure and postcheck recovery cases |
| Controller checks both AppNavi hashes and mounts | post-activation and post-rollback assertions |
| SSH wrapper uses one fixed target | exact argv test requires `root@10.42.0.1` and `/bin/sh -s` |
| SSH wrapper preserves remote result | stub stdout, stderr and rc 37 pass through unchanged |
| SSH wrapper rejects unsafe key material | symlink, directory, empty and insecure-mode cases fail before ssh |
| SSH wrapper excludes fallback authentication | exact options require BatchMode, IdentitiesOnly, strict host key and public key |
| Stock reclone is separately explicit | `recover-reclone --confirm` test |
| Foreign state refusal | foreign active hash and foreign pointer tests |
