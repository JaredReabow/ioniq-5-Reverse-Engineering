# Inventory provenance

The normalized TSV files are metadata derived from:

- `ioniq research/work/AU-preparation-20261114/au-map-inventory.json`
  - 374 entries, 4,267,615,968 uncompressed payload bytes
  - Fields retained: path, size, CRC32, compression method
  - TSV SHA256: `e7b191f0c456119172e5bec1edfa7b6c1427da13950c596e62c2fe307bf27513`
- `ioniq research/work/AU-preparation-20261114/au-appnavi-inventory.json`
  - 214 file entries, 513,210,466 uncompressed payload bytes
  - Fields retained: path, size, SHA256
  - TSV SHA256: `3206f81168431ffb947e34132384d3cb7fe8ca41131a8e22a0a84f290a49cc04`

Generation:

```sh
jq -r '.[] | [.path,.size,.crc32,.method] | @tsv' \
  au-map-inventory.json > au-map.tsv
jq -r '.[] | [.path,.size,.sha256] | @tsv' \
  au-appnavi-inventory.json > au-appnavi.tsv
```

No vendor, map or executable bytes are included.
