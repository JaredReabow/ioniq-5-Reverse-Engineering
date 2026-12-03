# Live AU region and telematics checkpoint

## Installed and verified live

- Head-unit boot: `REDACTED-PREPARATION-BOOT`.
- AU generation: `gen-20261201T175519Z-24955`.
- AppSetup candidate SHA-256:
  `e54af1104d34b9d530567e730525494cc5b021147e8ab5949a4a09c6e9bc646e`.
- Persistence unit SHA-256:
  `c298929c710a19647caff08cad79b62160e66be12c8e588f7e3ef9ee777648cc`.
- POSIX installer SHA-256:
  `1c73c91cc33b08bf136ff9087f854d1266c9b7b8d24d5b79004e22446895e33a`.
- The unit is installed, enabled and `active (exited)` with `Result=success`.
- The boot receipt reports `state=already-au`, `action=already-au`.
- PID1 and AppSetup share mount namespace `mnt:[4026531840]`.
- PID1 sees exactly one read-only `/app/bin/AppSetup` bind with the candidate
  digest above.
- `/dev/mmcblk0p3` remains mounted read-only at `/`.
- `ioniq-owner-ethernet.service`, `ioniq-owner-auth.service` and
  `ioniq-owner-web.service` are active.

No reboot has qualified cold-start ordering or persistence. Do not describe
the region conversion as complete until a fresh boot proves the unit runs
before the first AppSetup process and the same candidate/recovery/root gates
still pass.

## Australian APN decision

No Australian APN was installed.

- Live oFono contains only `hmg.eu` and `hmg.ota.eu`.
- Live MOF data contains only `Mofgen2/EUROPE`; no `AUS` directory or
  authentic Australian `mofgen2.conf` exists.
- Retained AU and EU modem payload bodies are byte-identical before their
  signed TE2 trailers.
- Neither retained AU firmware nor read-only live modem inventory exposes an
  authentic AU APN, QMI profile or eSIM carrier-provisioning object.

The missing prerequisite is authentic Australian eSIM/carrier provisioning
and Hyundai backend enrollment. A guessed Optus consumer APN would not supply
that identity and must not be represented as an AU BlueLink implementation.

## Changes deliberately not made

No modem profile, modem power state, context activation, MOF configuration,
MICOM, CAN, HVAC, lights, music, media, audio, firmware, update or reboot was
changed. The original failed systemd receipt is preserved as
`REDACTED-PRIVATE-FAILED-RECEIPT` and the tested shell installer
receipt records the successful exact unit installation.
