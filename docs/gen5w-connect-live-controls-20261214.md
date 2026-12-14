# Gen5W Connect live-control coverage (2026-12-14)

The physical test unit was running Connect 0.76.37-r1 with its matching Qt 5.4 page. The catalogue displayed 60 one-tap rows: 33 mapped to live local actions and 27 visibly unavailable. Earlier attended tests observed door, climate and charge-flap effects. The current release still needs a physical receipt for every seat and vent-mode row; a live flag alone is not proof of motion.

Tailgate Open was demonstrated, but Close is not implemented. Candidate Close values did not move it, and the OBD-side `0x3A6` frame from a stock physical close was state feedback. A receive-only capture upstream of the vehicle gateway is needed before a Close command can be implemented. Window Open/Close/Ventilate are shown as unavailable; their only existing generic handler is simulation, and no working hardware frame was established. The installed agent rejects these actions rather than reporting a false success.

The live agent uses a local command journal and loopback control listener. Installed release and source hashes, the full live/unavailable matrix, and the door interior-Unlock caveat are recorded in the private repository. No actuation or device edit was performed for this inventory.

## Steering-wheel heat clarification

The visible steering-wheel heat row is a dry-run candidate in Connect 0.76.37, with no live dispatcher. The earlier remote attempt therefore sent no hardware command. Stock QML uses a press and release through its climate model, while retained CAN samples do not identify the command bytes or counter/checksum. This row remains unavailable pending a synchronized stock On/Off capture and observed indicator response.

## Steering heat stock sender, 2026-12-14

A retained stock AppHomeScreen binary shows `AppClimateModel::ClimateAskCANMMCANMicomReq(QByteArray)` calling `com.lge.car.micom.can.AskCANMMCANMicomReq(ay)` at `/Can` for the stock climate path. The QML steering control makes an assert/release pair through `setCANValueControl(E_SETTING_STEERING_WHEEL_HEATING, 1/0)`. The enum name is string-table entry 40. A runtime value of 40 (`0x28`) is only a sequential-value candidate because the parallel Qt metadata value array was not confirmed; an earlier estimate of 39 was an off-by-one count and must not be used. The exact press and release byte arrays remain unknown. Connect 0.76.37 has no live steering dispatcher and previously returned only a local acknowledgement for this row. Keep it unavailable until a stock `/Can` capture and physical indicator response establish the two payloads.

## Charging controls, 2026-12-14

Connect 0.76.37 does not have live charging Start, Stop or target SoC commands. Its matching action names are implemented only by a simulation adapter, and its stock battery-status adapter is read-only. Charge-flap Open/Close is a separate working function. Retained captures do not establish a charging request payload and state readback, so these rows remain visibly unavailable rather than returning a simulated success.

## Defrost control distinction, 2026-12-14

The stock front defrost button uses a climate-mode state, while `E_SETTING_DEFROST` in retained code refers to scheduled climate. The available rear `setDefoggingLogicOnOff` name describes auto-defog settings, not a proven rear heater command. No retained stock press capture establishes complete front or rear assert/release bytes. Connect keeps these rows unavailable pending a synchronized stock-button D-Bus/CAN capture and physical indicator readback.

## Door Lock interior Unlock caveat

The live door adapter sends a 200 ms HIGH pulse followed by a LOW release through the head-unit MICOM D-Bus path. The retained software receipts show release attempts, but they cannot prove delivery to MICOM or the vehicle body controller. After a clone remote Lock, the owner observed the interior Unlock button fail until an OFF/key cycle. The adapter uses a lower-level route than the full stock remote-door handler, so the cause is unresolved. A same-car stock-versus-clone Lock capture with MICOM/body CAN and interior-button readback is needed before changing the pulse; no guessed release has been installed. The private 0.76.37 coverage record holds the exact bytes and evidence boundary.

## Installed source provenance

The complete source tree for the installed Connect 0.76.37-r1 binary is preserved in a private `gen5w-connect` branch, `codex/connect-07637-source-snapshot-20261214`, under `snapshots/0.76.37/`. Its nested Git tree SHA is `549417af5007e5e44353897306da7a6828a4973c`, matching local source commit `a91df84da1ed522d3512c886268469eabc734ca0` and the release archive receipt. The archived source tar SHA-256 is `708566598ba31e6a5571d7d0881aa4c14dc3dca63bf51e2a171ca44b06e9c2d6`; installed agent binary SHA-256 is `9bda01086f838ab9ab20e07ea3d8e403ffad91e1e38507ed5d872b2247513059`. This is an archival snapshot of the installed release, not a new deployment. The source remains private pending authentication-default and licensing work.

## Tailgate Close evidence boundary

The saved voice Close attempt stopped at the stock support check and did not transmit. The Connect Close capture likewise has no command frame. Frames `0x3A6` and `0x318` seen during a successful physical press-and-hold are received tailgate status, not a close actuator. The proven `0x04A1` payload is Open-only. Close remains unavailable until a synchronized stock-only capture identifies a transmitted command and final latched state; replaying status frames would be unsupported.

## Vehicle-off climate wake boundary

A bounded offline review of the stock `TmsRemoteApp` binary found the shared send primitive, two fixed three-byte wake-frame prefixes (`05 87 08` and `03 9B 08`), and the `SetCCANMicomRecv` call site. The remaining request bytes are built from live fields, state and time values; the prefixes are not complete commands. No genuine accepted `/evc/startFATC` request, response acknowledgement or vehicle-off climate transition has been captured. The clone therefore does not claim vehicle-off climate actuation. Exact offsets and the missing capture fields are in the private `STARTFATC_REMOTE_CLIMATE_GATE_20261214.md` receipt.
