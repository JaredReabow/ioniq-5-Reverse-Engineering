# Gen5W Connect interior Unlock regression — 2026-12-14

After a remote Connect Lock, the interior Unlock button was reported unresponsive even though interior Lock still actuated. Switching the vehicle off and using its key restored interior Unlock. The exact body-controller state responsible has not been captured.

Read-only review of the installed Connect 0.76.37 door path found that it feeds a type `0x0b` stock response packet into the MOF receive queue and bypasses stock ignition/status checks. Historical receipts also show successful D-Bus replies with no physical lock-state transition. These facts do **not** prove the cause of the interior-button issue. Static stock analysis found the expected lock pulse and release timing in a historical direct adapter, so a simple missing release pulse is not supported by current evidence.

The next decisive check is an attended, synchronized capture of the interior Unlock button, BCM/IBU acknowledgement, stock door status, and one Connect Lock transition, followed by the known off/key recovery if needed. No door command or head-unit change was made for this review. Connect door actions remain in their installed 0.76.37 state.

The private `docs/firmware/CONNECT_DOOR_INTERIOR_UNLOCK_REGRESSION_20261214.md` records the exact artifacts and qualification procedure.