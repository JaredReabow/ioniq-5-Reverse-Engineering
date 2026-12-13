# Connect 0.76.32 signed climate dispatch, 2026-12-14

The physical Gen5W head unit already ran Connect agent 0.76.32. Its
M1-hosted relay was still 0.76.18, outside the new live-climate allowlist.
Darwin arm64 relay and web binaries were built twice from pinned
`gen5w-connect` source commit
`cd26abdbe4feb764c64a206a28ab8b35ddbdb7be`; both pairs were
byte-identical. The full Go suite and focused web tests passed. The relay
binary SHA-256 is
`325279d19f6efbdcb4b2ce28e2fb942d0b998d95659a691c6b63c3ab0169446e`,
and the web binary SHA-256 is
`0f6514cd787e2f67baa815d5e3ca49ae647b9955a1071d76bac88e503dc01ffd`.

Before changing the live service, the new relay accepted a copy of the
existing version-3 state and credentials on a localhost test port. A new
client credential was added to the **copy**; the web client signed a
`climate.fan_up` request that the temporary relay queued with
`simulation_only=false`. No physical agent polled that relay. Both
temporary processes were stopped.

The old M1 binary and private service inputs were backed up outside Git.
Only the managed M1 relay job was stopped. Its new binary and a credential
file retaining the exact old agent identity plus one scoped client were
installed, then the unchanged launchd job restarted. It returned as one
process on the same private wired address with the same TLS certificate;
the HTTPS health check passed. The head-unit agent made a fresh successful
status upload after the restart. Home, Australian AppNavi, the head-unit
boot ID and read-only root remained stable.

A localhost-only web client then sent one signed live `climate.fan_up`
and one `climate.fan_down` to the **real** M1 relay. Each returned HTTP
202 queued with `simulation_only=false`, then HTTP 200 completed in live
mode. Both IDs appeared in the head-unit durable command journal with
fingerprints and terminal completed results. This proves client signing,
relay acceptance, polling and local adapter dispatch. The web result
reported `vehicle_changed=false`; no observer at the vehicle confirmed a
new physical blower step during this test. Earlier attended tests had
physically qualified the same relative adapter on a prior Connect build.
The temporary web server was stopped and its listener removed.
The 16-check stack acceptance passed again after the command pair, and a
new compositor frame showed a normal Home dashboard. That frame does not
show the blower level.

The relay still listens on the private M1-to-head-unit wired address.
This test did not expose an independent public WAN endpoint or demonstrate
climate start with the vehicle off. `climate.start` and `climate.stop`
are not live WAN actions in 0.76.32; the experimental stock climate-start
adapter remains unwired. The private
`docs/firmware/CONNECT_07632_M1_RELAY_WAN_DISPATCH_20261214.md` retains
the exact backup, hashes, request IDs, verification and rollback sequence
without publishing credentials.

An offline audit of retained stock `TmsRemoteApp` and `MOFManager` binaries
identifies the `/evc/startFATC` queue route and a body parser that checks
individual keys before applying defaults. The request header's `+0x40`
word passes its static check as `0xc8` or `0xcc`; the producer copies this
word from its caller. No retained factory climate-start request supplies
the actual header value or payload. Public cloud API examples cannot
validate that in-unit frame. Vehicle-off climate start therefore remains
unimplemented pending a genuine request capture and matched response.
