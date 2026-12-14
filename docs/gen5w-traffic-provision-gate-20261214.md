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

An offline fixture reproduces the 37-boolean provision body with only
`TIS` changed to true. Further binary and DLT analysis corrected the
ingress model: AppNavi builds that JSON internally from its local
provision map and passes it to the navigation engine. No external D-Bus
method accepting the body was found. The known `TMS_SERVICE_TABLE`
shared-memory keys omit TIS. In the traced AppNavi code, `ProvStatus` is
stored and logged without a TIS bit test; the actual TIS source remains
unidentified. A dry-run injector prints the proposed change but refuses
execution. The combined offline fixture suite has 40 passing tests.

The live `/app/data/provisionInformation.dat` is a 1,276-byte binary blob
with a byte-identical backup. AppNavi's identified file readers parse
UTF-8 JSON, so rewriting that file as a provision map is not a supported
route. The fixture has not been injected into the live unit. Even a proven
TIS change would only clear one gate; actual traffic still needs an
authenticated data source. A simple file or shared-memory spoof has no
identified TIS field to change on this build. No real token or vehicle
identifier was sent.

The stock token provider was also traced read-only. In the retained
capture it remained idle: its data-connection check failed 74 times and
seven token reads returned the built-in `0000000000` placeholder. The
modem reported no data connection, and the configured OAuth host did not
resolve on tested public DNS. The token lifecycle does not select the
head unit's WiFi route. A locally generated synthetic JWT therefore
cannot stand in for an issued stock token. The remaining useful check is
passive observation on a boot where the modem data connection is up.

## Australian broadcast traffic path

Hyundai's [Australian IONIQ 5 specification](https://www.hyundai.com/content/dam/hyundai/au/en/ecomm/ioniq5/IONIQ5_Specification_Guide.pdf)
lists RDS-TMC live traffic.
The installed AppNavi binary contains an RDS-TMC decoder and traffic cache
that do not use the MOF token path. This is a separate possible route to
traffic data, delivered over FM radio rather than WiFi. It has not produced
live traffic on this unit. The live MICOM `/Tmc` `AskRDSOptionSetting`
method timed out at both four and eight seconds; a 12-second read-only bus
monitor observed no TMC signal. The active radio band and station PI were
not established, so these results do not distinguish absent FM reception,
regional settings, and an unanswered method. No tuning or MICOM setting
was changed.

A later 20-second passive capture found 66 FM station-list signals and
one live RDS RadioText signal, but no TMC event. The live scan included
104.1 MHz / PI `0x2041` and 106.5 MHz / PI `0x2A1A`, matching a
[2016 Sydney TMC carrier capture](https://goughlui.com/2016/10/09/experiment-sydney-wfm-broadcast-rds-tmc-rt-acs-audio/).
That historical capture describes encrypted traffic on those carriers;
current TMC groups and decoder entitlement remain unverified. The saved
current station is ABC NEWS 90.9 MHz. No tuning was attempted because
the stock radio Set payload has not yet been recovered.

The user later changed the stock radio to 2ST. The saved station became
FM 91.7 MHz / PI `0x2917`; the recent DLT contained no tune method or
payload, so this change did not supply a replayable 104.1 MHz command.
We left 2ST selected and made no further tuning change.

The stock `AppEURadio` binary was copied read-only (2,750,920 bytes,
SHA-256 `3aa948f1deba3c0e159c7d0508992b87ddbe24dab7c49c6269e2ca88876a4c46`)
and its D-Bus call sites inspected offline. They did not reveal the byte
array for `SetRadioBandFreqChange`. A reversible 104.1 MHz test therefore
needs a passive capture of a normal station change to 104.1 and back to
90.9 before any remote tune attempt. No guessed payload was sent.
