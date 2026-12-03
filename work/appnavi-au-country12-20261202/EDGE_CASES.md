# Edge cases

- The candidate changes AppNavi's product-country result, not GPS position,
  map entitlement, MICOM identity, MOF configuration or carrier provisioning.
- The retained AppNavi signature does not cover this modified postimage; a
  reversible loader/bind path and target launch behavior remain unqualified.
- Australian map/config resources must be paired and verified separately.
- Do not deploy if the live AppNavi hash differs from the pinned source.
- This bundle does not configure the Australian modem APN, MOF network policy,
  BlueLink backend access, or global vehicle region identity; those remain
  separate engineering work.
- The deployment helper's guards and fake-root tests do not establish that the
  target image accepts the modified executable, that its SMACK label is
  appropriate, or that AppNavi can select and use Australian maps.
- The target-side builder creates a candidate file only. It does not install,
  mount, launch, alter permissions on the live AppNavi path, or configure APN.
