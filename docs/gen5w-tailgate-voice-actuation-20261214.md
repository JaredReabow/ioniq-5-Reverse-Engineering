# Gen5W tailgate voice path: observed open, unsupported close

On 14 December 2026, the owner tested the stock voice command “Open
tailgate.” The tailgate physically opened. “Close tailgate” was recognised
but reported unsupported; the owner closed the tailgate with its normal
control and confirmed it fully shut.

A passive head-unit DLT capture at 21:02:47–49 UTC traces the open path:

- Embedded voice intent `VehicleTrunkOpen`, command ID 303800.
- AppVH `VH_BaseVehicleManager::getTrunkControl` selected `HU_CNTL_E_01`,
  CAN ID 0x04A1, with a two-bit command value 1 in payload byte 1.
- AppVH wrote MMUS packet `AA 04 00 0B 04 A1 08 FF FD FF FF FF FF FF FF 0A`
  to MICOM. It encapsulates CAN ID 0x04A1, DLC 8, payload
  `FF FD FF FF FF FF FF FF`.
- The logged 0x0318 tailgate-open feedback changed to open about one second
  later, matching the owner's physical observation.

The attempted close was embedded intent `VehicleTrunkClose`, ID 303900.
AppVH returned `CLIMATE_TRUNK_CLOSE_SUPPORTED=2`, and the voice script
reported unsupported before any MICOM write. The close payload is unknown;
reversing the open value is not evidence of a close command.

MOF separately logged that its data connection was unavailable during the
successful open voice command. Thus this test proves local voice control,
not online voice or Hyundai connected-service access. A cloud-only voice
query still needs a bounded network and DLT capture. Tailgate Open in an
independent Connect adapter also needs an attended physical test and a
verified serial write path before being called operational.
