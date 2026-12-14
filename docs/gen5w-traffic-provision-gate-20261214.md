# Gen5W live-traffic provisioning evidence

On the tested head unit, AppNavi reported `IsOnline=1` and
`MCSStatus=1` but `TISStatus=0`. Its traffic manager then set both observed
traffic values to 0. The `TIS` value came from a runtime
`ID_PROVISION_SERVICE_STATUS` map containing `"TIS":false`; changing the
WiFi route alone does not change that gate.

Read-only analysis of the stock AppNavi binary found a direct HTTPS
`serviceInformation` endpoint on `cpx-global.vehicle.ccs-hmg.net`, but
the retained log does not show it being used for the captured response.
Public DNS and head-unit DNS resolve that host, and an unauthenticated
request returns HTTP 401. Network reachability is present; authenticated
provisioning and traffic retrieval are not yet proven. No vehicle
identifier or credential was sent in this check.

A synthetic local provision fixture and the endpoint's request preparation
are being traced offline. No provision map, AppNavi binary, stock route,
WiFi setting, or traffic service was changed on the head unit. The private
Ioniq-5 repository records the binary hash, offsets, log chain and
remaining test in `docs/firmware/TRAFFIC_PROVISION_GATE_20261214.md`.

Offline AppNavi analysis also found a Bearer-JWT request builder for the
public `serviceInformation` endpoint. In the retained live trace, seven
attempts to obtain the vehicle's JWT reported an invalid token; no
successful request to that host was observed. The unauthenticated HTTP
401 response is therefore a reachability result, not a working provision
response. A local `TIS=true` fixture can test the UI gate, but actual live
traffic still requires a working data source. No real token or vehicle
identifier was transmitted for this analysis.

An offline fixture now reproduces the captured 37-boolean provision body
with only `TIS` changed to true. Twelve tests pass, including a comparison
to the retained DLT capture. Binary tracing identifies the AppNavi
response receiver and traffic manager as its consumers. This may enable
the traffic poller, but it does not provide a valid Bearer token or traffic
data. The fixture has not been injected into the live unit.
