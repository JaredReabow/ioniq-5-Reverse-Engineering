#!/usr/bin/env python3
"""Prepare an inactive, offline software-region profile; never access a vehicle.

The esinit country numbers are observations, not proven AppLauncher -cv values.
Consequently this module cannot activate an override or modify startup scripts.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import stat

VERSION = "1.0.0"
SCHEMA = "ioniq5-owner-region/1"
REGIONS = {"factory": None, "EU": 5, "AU": 12}
LAUNCHER_SHA256 = "c8d6d56bc254ad0731e81f40bd83aa9b3be6b49bcbd8efb291157a06c4a84268"
DEFAULT = {"schema": SCHEMA, "enabled": False, "region": "factory"}
GATES = ["native -cv enum mapping unproven", "region assets and compatibility unverified",
         "exact AppLauncher child exec route unverified", "native and late region notification coverage unverified",
         "hash-bound startup integration and recovery not validated"]


def ioniq5_region_profile_validate(config: object) -> dict:
    """Validate exact schema and reject activation until every gate is resolved."""
    if not isinstance(config, dict) or set(config) != set(DEFAULT):
        raise ValueError("invalid configuration fields")
    if config["schema"] != SCHEMA or type(config["enabled"]) is not bool:
        raise ValueError("invalid schema or enabled value")
    if not isinstance(config["region"], str) or config["region"] not in REGIONS:
        raise ValueError("invalid region")
    if config["enabled"] or config["region"] != "factory":
        raise ValueError("activation unavailable: " + GATES[0])
    return dict(config)


def ioniq5_region_profile_descriptor() -> dict:
    """Return the public installer contract, including its non-activation gate."""
    return {"schema": SCHEMA, "version": VERSION, "default": dict(DEFAULT),
            "factory_country_observations": dict(REGIONS),
            "config_path": "/rw_data/ioniq-owner-region/config.json",
            "runtime_directory": "/opt/ioniq-owner-region",
            "launcher_sha256": LAUNCHER_SHA256, "installable": False,
            "startup_fragment": None, "activation_available": False,
            "coverage": {"startup_argv": "unverified", "native_getters": "unverified",
                         "late_notifications": "unverified", "raw_micom": "untouched"},
            "gates": list(GATES)}


def ioniq5_region_profile_plan(region: str) -> dict:
    """Return a pure plan; country numbers are esinit observations only."""
    if region not in REGIONS:
        raise ValueError("unsupported region")
    return {"requested_region": region, "esinit_country_observation": REGIONS[region],
            "activation_available": False, "effective_region": "factory",
            "gates": list(GATES), "writes_to_vehicle": False}


def _secure_dir(path: Path) -> int:
    """Open an owned private directory without following its final symlink."""
    fd = os.open(path, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW)
    st = os.fstat(fd)
    if st.st_uid != os.geteuid() or st.st_mode & 0o022:
        os.close(fd)
        raise ValueError("directory must be owned by current user and not group/world writable")
    return fd


def ioniq5_region_profile_set(directory: Path, config: object) -> None:
    """Atomically write a validated inactive config into an existing private directory."""
    value = ioniq5_region_profile_validate(config)
    fd = _secure_dir(Path(directory))
    name = None
    try:
        try:
            st = os.stat("config.json", dir_fd=fd, follow_symlinks=False)
            if not stat.S_ISREG(st.st_mode) or st.st_uid != os.geteuid() or st.st_nlink != 1 or st.st_mode & 0o022:
                raise ValueError("unsafe existing configuration")
        except FileNotFoundError:
            pass
        # Exclusive creation and a directory fd prevent symlink-following on the temporary file.
        name = ".config-" + os.urandom(12).hex()
        out = os.open(name, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600, dir_fd=fd)
        with os.fdopen(out, "wb") as stream:
            stream.write((json.dumps(value, sort_keys=True, separators=(",", ":")) + "\n").encode())
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(name, "config.json", src_dir_fd=fd, dst_dir_fd=fd)
        name = None
        os.fsync(fd)
    finally:
        if name:
            try:
                os.unlink(name, dir_fd=fd)
            except FileNotFoundError:
                pass
        os.close(fd)


def ioniq5_region_profile_status(directory: Path) -> dict:
    """Report bounded failure reasons while retaining factory effective behavior."""
    result = {"factory_region": "unknown", "effective_region": "factory", "config_valid": False,
              "coverage": ioniq5_region_profile_descriptor()["coverage"]}
    try:
        fd = _secure_dir(Path(directory))
        try:
            filefd = os.open("config.json", os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK, dir_fd=fd)
            try:
                st = os.fstat(filefd)
                if not stat.S_ISREG(st.st_mode) or st.st_uid != os.geteuid() or st.st_nlink != 1 or st.st_mode & 0o022 or st.st_size > 512:
                    raise ValueError("unsafe configuration")
                data = os.read(filefd, 513)
                def pairs(items):
                    result = {}
                    for key, value in items:
                        if key in result:
                            raise ValueError("duplicate configuration key")
                        result[key] = value
                    return result
                ioniq5_region_profile_validate(json.loads(data.decode("utf-8"), object_pairs_hook=pairs))
            finally:
                os.close(filefd)
        finally:
            os.close(fd)
        result.update(config_valid=True, reason="factory profile")
    except (OSError, ValueError, UnicodeError, json.JSONDecodeError):
        result["reason"] = "missing, invalid, or unsafe configuration"
    return result


def ioniq5_region_profile_prepare(destination: Path) -> dict:
    """Create an inspectable inactive candidate in an existing private directory."""
    destination = Path(destination)
    fd = _secure_dir(destination)
    try:
        try:
            os.stat("config.json", dir_fd=fd, follow_symlinks=False)
        except FileNotFoundError:
            ioniq5_region_profile_set(destination, DEFAULT)
        else:
            if not ioniq5_region_profile_status(destination)["config_valid"]:
                raise ValueError("existing configuration is invalid or unsafe; preserve it")
    finally:
        os.close(fd)
    return {"descriptor": ioniq5_region_profile_descriptor(), "status": ioniq5_region_profile_status(destination)}


def ioniq5_region_profile_main(argv=None) -> int:
    """Print a descriptor, plan, status, or prepare an offline candidate."""
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("descriptor")
    plan = sub.add_parser("plan"); plan.add_argument("region", choices=list(REGIONS))
    for command in ("prepare", "status"):
        item = sub.add_parser(command); item.add_argument("directory", type=Path)
    args = parser.parse_args(argv)
    try:
        if args.command == "descriptor": result = ioniq5_region_profile_descriptor()
        elif args.command == "plan": result = ioniq5_region_profile_plan(args.region)
        elif args.command == "prepare": result = ioniq5_region_profile_prepare(args.directory)
        else: result = ioniq5_region_profile_status(args.directory)
        print(json.dumps(result, indent=2, sort_keys=True))
        return 0
    except (ValueError, OSError) as error:
        parser.exit(2, f"region profile: {error}\n")


if __name__ == "__main__":
    raise SystemExit(ioniq5_region_profile_main())
