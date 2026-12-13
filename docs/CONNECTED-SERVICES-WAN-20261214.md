# Gen5W stock voice and traffic WAN check — 2026-12-14

A read-only check of the EU 260128 head unit found ordinary WiFi Internet
routing but no demonstrated online stock voice or live traffic service.
`AppSDS` is configured with local speech resources. `AppNavi` is running with
AU maps; its route calculation does not prove live traffic. The installed
`MOFManager` and `mofgen2.conf` are the stock EU versions. No initialized AUS
MOF configuration was found in the installed app-data tree.

The WiFi default route was active. The protected wired Ethernet route covered
only the direct `10.42.0.0/24` recovery link, not Internet access. A public
DNS control resolved, while the configured EU voice, GIS and connected-service
hostnames yielded no IPv4 result; a bounded repeat returned `NXDOMAIN` for
the voice and GIS names. A Hyundai AU service-hub address in the
private `10.197.0.0/16` range would follow the WiFi gateway, which does not
establish access to the OEM private network.

The retained MOF interface patch only relaxes two interface checks. It does not provide DNS, an authorized
backend route, or service credentials. No route, binary, AppNavi, Home, SSH,
oFono context or vehicle state was changed for this check.

The next useful observations are one attended stock voice request and one
attended Traffic refresh, each with a bounded passive MOF/AppSDS/AppNavi and
MICOM trace. That will identify whether the function uses local resources,
MOF IP traffic or the `/Tmc` vehicle interface. A successful, attributable
backend transaction and visible physical result are required before claiming
either service works online.

Hyundai's [Australian update notice](https://update.hyundai.com/AU/EN/updateNoticeView/oTxv3R)
says some connected routing and weather features depend on vehicle support and
an active Bluelink subscription. Its newly announced online navigation is
identified as ccNC, so that notice is not evidence for this Gen5W unit.
