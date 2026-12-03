#!/usr/bin/env python3
"""Read-only Gen5W AU package and navigation-content inspection.

This tool inventories local official packages; it cannot connect to a unit,
patch identity, install an update, or establish navigation compatibility.
Example: python3 ioniq5_au_navigation.py --package ~/Downloads/NaU/2021_22_IONIQ_5_AU
Optional --appnavi takes an already decrypted local tar, never a vendor program.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import tarfile
import zipfile
import zlib

VERSION = "1.0.0"


def ioniq5_au_navigation_relative(value: str) -> str:
    """Validate archive/manifest names without normalising case or extracting."""
    value = value.replace("\\", "/")
    path = PurePosixPath(value)
    if not value or path.is_absolute() or any(p in ("..", "") for p in value.split("/")) or ":" in value:
        raise ValueError(f"unsafe relative path: {value!r}")
    return str(path)


def ioniq5_au_navigation_digest(path: Path) -> dict:
    """Stream independent content digests; CRC/MD5 are integrity, not authenticity."""
    sha, md5, crc, size = hashlib.sha256(), hashlib.md5(), 0, 0
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(4 * 1024 * 1024), b""):
            sha.update(block)
            md5.update(block)
            crc = zlib.crc32(block, crc)
            size += len(block)
    return {"size": size, "sha256": sha.hexdigest(), "md5": md5.hexdigest(), "crc32": crc & 0xFFFFFFFF}


def ioniq5_au_navigation_manifest(path: Path) -> dict:
    """Parse every .ver record strictly, refusing traversal and duplicates."""
    lines = path.read_text(encoding="utf-8").splitlines()
    if not lines:
        raise ValueError("empty manifest")
    header = lines[0].split("|")
    if len(header) != 7 or header[0] != "+":
        raise ValueError("invalid manifest header")
    package = ioniq5_au_navigation_relative(header[4])
    if "/" in package:
        raise ValueError("package ID must be one directory")
    records, seen = [], set()
    for line in lines[1:]:
        if not line.strip():
            continue
        fields = line.split("|")
        if len(fields) != 6:
            raise ValueError("malformed manifest payload row")
        folder, name, record_id, crc, size, flag = fields
        folder = folder.replace("\\", "/")
        if folder != package and not folder.startswith(package + "/"):
            raise ValueError("payload outside declared package")
        if "/" in name or "\\" in name:
            raise ValueError("payload name contains a directory")
        relative = ioniq5_au_navigation_relative((folder + "/" + name)[len(package) + 1:])
        if relative in seen:
            raise ValueError("duplicate payload path")
        seen.add(relative)
        size, crc, record_id, flag = int(size), int(crc), int(record_id), int(flag)
        if size < 0 or not -(1 << 31) <= crc < (1 << 31):
            raise ValueError("invalid size or signed CRC-32")
        records.append({"path": relative, "size": size, "crc32": crc & 0xFFFFFFFF, "record_id": record_id, "flag": flag})
    if not records:
        raise ValueError("manifest has no payloads")
    return {"version": header[2], "package_id": package, "model_code": header[5], "records": records}


def ioniq5_au_navigation_map(path: Path) -> dict:
    """Inspect a ZIP central directory, preserving map path case and nation roots.

    Entry data is not decompressed here. Package digest verification is separate;
    this inventory does not prove proprietary map semantics or map licensing.
    """
    entries, nations, seen = [], set(), set()
    with zipfile.ZipFile(path) as archive:
        for member in archive.infolist():
            name = ioniq5_au_navigation_relative(member.filename.rstrip("/"))
            if name in seen:
                raise ValueError("duplicate map archive member")
            seen.add(name)
            parts = name.split("/")
            if len(parts) >= 3 and [p.lower() for p in parts[:2]] == ["data", "nation"]:
                nations.add("/".join(parts[:3]))
            entries.append({"path": member.filename, "size": member.file_size, "compressed_size": member.compress_size, "crc32": f"{member.CRC:08x}", "method": member.compress_type, "directory": member.is_dir()})
    return {"nation_roots": sorted(nations), "files": sum(not row["directory"] for row in entries), "uncompressed_bytes": sum(row["size"] for row in entries), "entries": entries, "member_crc_verified": False}


def ioniq5_au_navigation_tar(path: Path) -> dict:
    """Hash regular members of an already decrypted AppNavi tar without extraction."""
    rows, seen = [], set()
    with tarfile.open(path, "r:*") as archive:
        for member in archive:
            relative = ioniq5_au_navigation_relative(member.name.rstrip("/"))
            if relative in seen:
                raise ValueError("duplicate AppNavi member")
            seen.add(relative)
            if not member.isfile():
                continue
            digest = hashlib.sha256()
            with archive.extractfile(member) as handle:
                for block in iter(lambda: handle.read(4 * 1024 * 1024), b""):
                    digest.update(block)
            rows.append({"path": member.name, "size": member.size, "sha256": digest.hexdigest()})
    return {"regular_files": len(rows), "members": rows}


def ioniq5_au_navigation_inspect(root: Path) -> dict:
    """Verify all declared package bytes before exposing a static candidate report."""
    root = root.resolve(strict=True)
    manifests = list(root.glob("*.ver"))
    if len(manifests) != 1:
        raise ValueError("expected exactly one .ver manifest")
    parsed = ioniq5_au_navigation_manifest(manifests[0])
    rows, maps = [], []
    for record in parsed["records"]:
        target = root / record["path"]
        resolved = target.resolve(strict=True)
        if root not in resolved.parents:
            raise ValueError("payload resolves outside package root")
        actual = ioniq5_au_navigation_digest(resolved)
        good = actual["size"] == record["size"] and actual["crc32"] == record["crc32"]
        rows.append({**record, "observed": actual, "verified": good})
        if good and target.name.startswith("S5W_MAP_ALL_") and target.suffix == ".zip":
            maps.append({"path": record["path"], **ioniq5_au_navigation_map(target)})
    return {"schema": "ioniq5-au-navigation/1", "tool_version": VERSION, "package": {key: value for key, value in parsed.items() if key != "records"}, "manifest": ioniq5_au_navigation_digest(manifests[0]), "payloads": rows, "all_payloads_verified": all(row["verified"] for row in rows), "declared_bytes": sum(row["size"] for row in rows), "maps": maps, "cross_region_install_approved": False, "navigation_operation_proven": False}


def ioniq5_au_navigation_main(argv=None) -> int:
    """Print JSON to stdout only, allowing callers to select a private report path."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--package", type=Path, required=True)
    parser.add_argument("--appnavi", type=Path)
    args = parser.parse_args(argv)
    try:
        result = ioniq5_au_navigation_inspect(args.package)
        if args.appnavi:
            result["appnavi"] = ioniq5_au_navigation_tar(args.appnavi)
    except (OSError, ValueError, tarfile.TarError, zipfile.BadZipFile) as error:
        parser.exit(2, f"error: {error}\n")
    print(json.dumps(result, indent=2))
    return 0 if result["all_payloads_verified"] else 1


if __name__ == "__main__":
    raise SystemExit(ioniq5_au_navigation_main())
