# Gen5W voice cloud timeout and local window gate

An attended 14 December 2026 test separated two voice paths on the rooted
EU 260128 Gen5W head unit with Australian maps. The owner observed that
“Open driver window” and “Open window” were recognised but returned “This
feature is not supported.” A spoken place search returned “The requested
service is temporarily not available.”

The passive DLT trace shows embedded window intents 303100 and 303000.
The local precondition check read
`VEHICLE_CONTROL_SAFETY_WINDOW_SUPPORTED=0` and front/rear window vendor
flags 0, then rejected both. No window MICOM/CAN command was sent. This is a
feature gate, not a speech-recognition failure.

For the place search, AppSDS selected
`wss://prd.eu-voice.hyundai.com:8004/vars_onecloud` and waited for an
online category result. The server result fields stayed empty and the flow
timed out twice. This corrects the earlier static classification of AppSDS
as local-only: it has both embedded vehicle recognition and a cloud voice
call site. The capture does not establish whether the failure occurred at
DNS, TCP, TLS or authentication. The configured host did not resolve in the
separate public-DNS checks. The raw log is not published because it contains
personal recognition candidates and an authorization header.

With FM open, passive monitors of 15 and 45 seconds on
`com.lge.car.micom.tmc` saw no traffic signal. This does not yet qualify or
rule out RDS-TMC. The next checks are a bounded socket/DNS trace during a
cloud-only voice query and a longer FM/TMC capture with station and country
decoder state recorded. No head-unit route, AppNavi, MOF binary or SSH path
was changed for these observations.
