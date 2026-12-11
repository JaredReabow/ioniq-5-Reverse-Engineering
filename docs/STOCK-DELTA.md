# Gen5W bench-unit changes from stock

Status: observed on a privately owned EU 260128 Standard Gen5W bench unit in
December 2026. This is a sanitized component inventory. It does not publish
operator credentials, network identifiers, raw device images, vendor payloads
or private recovery manifests. The privately retained repository holds the
exact install receipts, pins, preimages and rollback procedures.

## How to read this inventory

“Boot verified” means the component worked after a distinct controlled boot.
“Installed” means files or a service were present, without a fresh feature
test. “Recorded earlier” means an older receipt exists but this audit did not
requalify it. A stock-versus-current **byte comparison of the full root image
has not been completed**. The device's firmware version text still identifies
the EU 260128 build; unchanged text does not prove unchanged binaries.

| Area | Stock baseline or prior state | Current project change | Evidence level |
| --- | --- | --- | --- |
| Root slot | Earlier physical preimage used the other A/B root slot, read-only. | A later firmware update selected the alternate root slot, also read-only. File-level lineage remains unproved. | Live mount and dated preimage; exact image delta unknown. |
| Navigation | EU AppNavi in the previously active navigation slot. | Official Australian navigation files were prepared on the inactive slot, with the stock slot retained. The active navigation pointer now selects the AU slot, and a boot timer performs a bounded country-12 handover. | Boot verified: one AU AppNavi process and open Australian map assets. |
| SCOURGE foundation | No SCOURGE post-Stage-1 state in the stock baseline. | Six project stages are recorded: Battery, Wi-Fi, Tweaks, button gate, AppLauncher gate and DMClient gate. Versioned preimages and repair receipts are retained privately. | Boot verified six-stage completion; individual controls require separate checks. |
| Battery | Vendor HomeScreen and battery behaviour. | Battery daemon and related display integration. | Service active; visual behaviour not tested in this audit. |
| Tweaks | Vendor HomeScreen without SCOURGE Tweaks/Reboot pages. | Tweaks daemon, configuration and display payload. The daemon survived the later flash. A scoped repair restored the missing display files and relaunched HomeScreen. | File markers, daemon and process verified; owner confirmed the tile appears and opens on the physical display. |
| Wi-Fi | Vendor Wi-Fi components. | An independent station, DHCP process and reconnect observer own the radio. The earlier SCOURGE Wi-Fi daemon remains installed but is disabled so only one supplicant owns the interface. A scoped display adapter restores a Wi-Fi status and safe reconnect page without changing radio ownership. | Association, address, DNS and public reachability boot verified. Adapter health, live status and connected-state no-op reconnect passed after installation; adapter and station returned after a controlled reboot. Physical page interaction awaits observation. |
| Local recovery SSH | Stock system did not supply the project's recovery services. | Project-owned wired link and key-only root SSH, with an independent alternate listener and narrow firewall admission. | Both listeners returned root after a distinct boot. |
| Remote command relay | No project Global SSH service in the stock baseline. | An enrolled Node client with a service-local working-directory correction. | Remote MCP command execution returned root after the same boot. |
| AU Settings/Home region | EU presentation remains the known baseline. | A separate AU region-presentation package has been recovered but was not qualified as installed by the navigation result. | Open; do not infer AU Settings/Home from AU maps. |
| Connected services | Vendor oFono and MOF components. | Earlier Wi-Fi uplink, eligibility and egress experiments have private receipts and rollback data. | Services were active; end-to-end Hyundai service access was not requalified. |
| Connect UI agent | No equivalent project agent in stock. | A prior project agent and data remain installed. | Its service was inactive on the observed boot; no live UI claim. |

The root and both navigation slots were read-only at the end of the observed
boot. Project services retain their state on writable data partitions; a
separate offline backup retains the AU source image. The active navigation
slot, radio ownership and recovery listeners were verified without removing
the stock navigation slot or the primary recovery connection.
After a later controlled reboot, the restored Wi-Fi display adapter, Tweaks,
one HomeScreen process, AU country-12 navigation, station Wi-Fi, both wired
root SSH listeners and the remote command relay returned. Root remained
read-only. Physical Wi-Fi page interaction remains to be observed.

## Reproduction and evidence limits

The private runbooks identify the exact OEM AU package members, hashes,
transaction state, installer versions, service units and rollback preimages.
Those inputs are deliberately absent here. A fresh installation must use
its own authorized OEM package and independently verify all prerequisites;
the public repository is not a firmware image or a one-command installer.
The private source now includes bounded POSIX-shell phases for alternate SSH,
Wi-Fi station package preparation and AU navigation. A truly stock unit still
needs a qualified primary owner-SSH installation and externally supplied
packages and identity; the source does not claim a full stock bootstrap.

The current inventory is complete for the **known intentional project
components above**. It is not an exhaustive attribution of every vendor data
file or every root-image byte. In particular, active-root provenance, a full
recursive data-partition comparison, AU Settings/Home presentation, a
separate-device Wi-Fi SSH login and long-duration connection behaviour remain
open. Later firmware flashes can replace display QML while leaving stage
receipts and daemons in place; display presence must be checked separately.
The restored Wi-Fi page uses a separate loopback adapter over the existing
station. Radio off, disconnect, CarPlay AP and SSH configuration actions are
refused by this bounded adapter to preserve recovery access.
