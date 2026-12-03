#!/usr/bin/env python3
"""Create a hash-bound, offline AppSetup region-notification research candidate.

This is not an installer. The candidate's vendor signature changes, the launch
route and target policy are unqualified, and startup arguments are unaffected.
"""
from __future__ import annotations

import argparse
import hashlib
import os
from pathlib import Path
import stat

VERSION = "0.1.0"
APPS_SETUP_SHA256 = "5221ed11a7945eee448c39f8c0a6b52ee2e3130ff8df5fb8b0a9d1c2343200b3"
# The handler logs gettid before writing incoming ESI to its region state. We
# set ESI to the constant and remove gettid (the log then reports 0). The
# existing push of RBX must occur before its original ESI->EBX assignment.
# Lengths and the stack/register convention of the surrounding code stay fixed.
PATCHES = (
    (0x29D7F7, bytes.fromhex("bf ba 00 00 00"), bytes.fromhex("be 0c 00 00 00")),
    (0x29D819, bytes.fromhex("e8 02 7c e3 ff"), bytes.fromhex("31 c0 90 90 90")),
)


def owner_region_appsetup_patch(data: bytes) -> bytes:
    """Patch only the captured EU AppSetup bytes or raise before any write."""
    if hashlib.sha256(data).hexdigest() != APPS_SETUP_SHA256:
        raise ValueError("unsupported AppSetup digest")
    result = bytearray(data)
    for offset, before, after in PATCHES:
        if len(before) != len(after) or result[offset:offset + len(before)] != before:
            raise ValueError("AppSetup instruction mismatch")
        result[offset:offset + len(before)] = after
    return bytes(result)


def owner_region_appsetup_prepare(source: Path, destination: Path) -> str:
    """Write a new private candidate, preserving the input and all existing files."""
    in_fd = os.open(source, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    try:
        info = os.fstat(in_fd)
        if not stat.S_ISREG(info.st_mode) or not 1 <= info.st_size <= 32 * 1024 * 1024:
            raise ValueError("invalid input file")
        with os.fdopen(in_fd, "rb", closefd=False) as stream:
            source_bytes = stream.read(32 * 1024 * 1024 + 1)
        after = os.fstat(in_fd)
        if (info.st_dev, info.st_ino, info.st_size, info.st_mtime_ns) != (after.st_dev, after.st_ino, after.st_size, after.st_mtime_ns):
            raise ValueError("input changed during read")
        patched = owner_region_appsetup_patch(source_bytes)
    finally:
        os.close(in_fd)
    fd = os.open(destination, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600)
    try:
        with os.fdopen(fd, "wb", closefd=False) as out:
            out.write(patched)
            out.flush()
            os.fsync(out.fileno())
    finally:
        os.close(fd)
    return hashlib.sha256(patched).hexdigest()


def owner_region_appsetup_main() -> int:
    """Create a private research copy; print its digest for independent review."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--version", action="version", version=VERSION)
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    try:
        digest = owner_region_appsetup_prepare(args.source, args.destination)
    except (OSError, ValueError) as error:
        parser.exit(2, f"AppSetup candidate: {error}\n")
    print(f"candidate sha256={digest}; offline research only")
    return 0


if __name__ == "__main__":
    raise SystemExit(owner_region_appsetup_main())
