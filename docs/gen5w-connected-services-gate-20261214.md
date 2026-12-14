# Gen5W connected-service state over WiFi (2026-12-14)

Read-only inspection of a rooted Gen5W unit found ordinary WiFi internet working while the stock connected-service path remained offline. The root filesystem stayed read only. No modem context, route, binary, service, or vehicle control was changed.

The stock MOFManager binary (SHA-256 `84e3fd380feda27a6bd9971b2e24589900d1bef9d7729ce591181373b9323872`) checks its own cached TelephonyManager data-connection state before sending service requests. A getter used at `0x1b5080` reads the field at `TelephonyManager+0x10` and returns true only for value 2. The caller at `0x1b5eb2` skips the send path when false. `NotifyDataConnectionState` writes that field. This is an internal cached state, not a direct check of WiFi routing, a socket, or oFono's `Active` property. Both observed oFono data contexts were inactive although the modem itself reported powered and online.

The stock online voice client received an invalid MOF session token and produced no online ASR response. Internet traffic provision reported `TIS=false` and `TISStatus(0)`. Broadcast DAB/RDS TMC reception is a separate traffic source. A diagnostic log contained an authorization header; it was not copied into this repository.

Changing the local MOF predicate or the earlier interface-filter branches would not by itself establish an authenticated backend, make a withdrawn/private service endpoint reachable, or switch traffic provision on. The stock binary remains in place. Acceptance for OEM online voice or traffic requires a real service response, not a queued token request or DNS lookup.

A separate public traffic hostname previously returned HTTP 401. The later AppNavi trace below shows a MOF token dependency, so that HTTP response is not an independent working feed. No recovered credential has been transmitted or published.

See the private replay branch for the device-specific evidence, source offsets, and repeatable read-only checks.

## AU AppNavi public traffic endpoint

The retained AU AppNavi binary contains the public cpx service-information and traffic paths. Its traffic bootstrap also calls the local MOF D-Bus `getAccessToken` method, and the AU navigation ServerURL JSON leaves TIS URL empty for runtime discovery. An anonymous HTTP 401 from cpx establishes reachability, not an independent working traffic feed. No token or credential was used in this static review. The private replay document records the pinned binary and archive hashes and the relevant offsets.

## Broadcast TMC check

Read-only introspection of the physical head unit's `com.lge.car.micom` `/Tmc` object found RDS/DAB settings and an outgoing `NotifyTMCInfoUpdateEvent` signal. It did not reveal an API for ingesting WiFi-sourced traffic into AppNavi, and no payload schema or AppNavi subscription was proven. No TMC method or signal was invoked. This route remains a broadcast-radio carrier, not a qualified replacement for authenticated internet traffic.
