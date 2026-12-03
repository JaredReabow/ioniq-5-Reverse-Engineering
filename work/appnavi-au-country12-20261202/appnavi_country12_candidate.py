#!/usr/bin/env python3
"""Build an exact pinned AppNavi country-12 research candidate.

The candidate changes only ``CAppManagerComm::getCountryVariant``.  The stock
function parses the ``-cv:`` process argument.  The six-byte replacement
returns country value 12 (Australia) immediately.  EU 260128 and AU 260319
inputs have separate size, hash and function-entry pins.  The input's exact
size and SHA-256 select one profile before any output is written.

This builder does not install, execute, sign, label, mount or launch AppNavi.
"""

from __future__ import annotations

import argparse
import hashlib
import os
from pathlib import Path
import stat
import tempfile
from typing import NamedTuple, Optional


PATCH_PREIMAGE = bytes.fromhex("41 57 41 56 41 55")
PATCH_POSTIMAGE = bytes.fromhex("b8 0c 00 00 00 c3")  # mov eax,12; ret


class AppNaviCountry12Profile(NamedTuple):
    """One separately pinned AppNavi source and candidate identity."""

    name: str
    source_size: int
    source_sha256: str
    patch_offset: int
    preimage: bytes
    postimage: bytes
    postimage_sha256: str


PROFILE_EU = AppNaviCountry12Profile(
    name="eu-260128",
    source_size=143_718_392,
    source_sha256="62d6e0b3119b99b3fe322ec3bbe03366e9f71ed40dc18b0323d2a9da0e7fa1a3",
    patch_offset=0x2BEB570,
    preimage=PATCH_PREIMAGE,
    postimage=PATCH_POSTIMAGE,
    postimage_sha256="504e7bdd20a6f7c89d3821f089762bf3f2e10e98c80611d646cb8bf522fa90cf",
)

PROFILE_AU = AppNaviCountry12Profile(
    name="au-260319",
    source_size=143_903_376,
    source_sha256="c3f604730b398f6b338684094d88e9842dda11d66662b253d00fe4fe046ff3c4",
    patch_offset=0x2BEFBF0,
    preimage=PATCH_PREIMAGE,
    postimage=PATCH_POSTIMAGE,
    postimage_sha256="7585c9bb092c2626a0af1fc3d4103876155829f7fcb3a8d2883b4ba4bf015181",
)

PROFILES = {profile.name: profile for profile in (PROFILE_EU, PROFILE_AU)}

# Retained EU names keep existing callers and pins source-compatible.
VERSION = "0.4.0"
SOURCE_SIZE = PROFILE_EU.source_size
SOURCE_SHA256 = PROFILE_EU.source_sha256
PATCH_OFFSET = PROFILE_EU.patch_offset
POSTIMAGE_SHA256 = PROFILE_EU.postimage_sha256


class AppNaviCountry12Refused(RuntimeError):
    """The source, destination or candidate did not satisfy the exact policy."""


def appnavi_country12_digest(data: bytes) -> str:
    """Return the SHA-256 digest of *data*."""

    return hashlib.sha256(data).hexdigest()


def _appnavi_country12_profile_for_identity(
    size: int, digest: str
) -> AppNaviCountry12Profile:
    """Select exactly one profile for an already measured source identity."""

    matching = [
        profile
        for profile in PROFILES.values()
        if profile.source_size == size and profile.source_sha256 == digest
    ]
    if len(matching) == 1:
        return matching[0]
    if not matching:
        raise AppNaviCountry12Refused(
            "source identity matches no pinned profile: "
            f"size={size}, sha256={digest}"
        )
    names = ", ".join(profile.name for profile in matching)
    raise AppNaviCountry12Refused(f"source identity matches multiple profiles: {names}")


def appnavi_country12_select_profile(data: bytes) -> AppNaviCountry12Profile:
    """Select the one profile whose size and SHA-256 exactly match *data*."""

    return _appnavi_country12_profile_for_identity(
        len(data), appnavi_country12_digest(data)
    )


def _appnavi_country12_profile_named(
    profile: Optional[str | AppNaviCountry12Profile],
) -> AppNaviCountry12Profile:
    """Resolve a profile name without inferring a different pinned input."""

    if profile is None:
        raise AppNaviCountry12Refused("profile name is required")
    if isinstance(profile, AppNaviCountry12Profile):
        return profile
    try:
        return PROFILES[profile]
    except KeyError as exc:
        raise AppNaviCountry12Refused(f"unknown profile: {profile}") from exc


def _appnavi_country12_patch_admitted(
    data: bytes,
    *,
    source_size: int,
    source_sha256: str,
    patch_offset: int,
    preimage: bytes,
    postimage: bytes,
) -> bytes:
    """Apply one same-length patch after validating an explicit policy.

    Tests use this internal helper with a small synthetic fixture.  Production
    callers use :func:`appnavi_country12_patch`, whose policy is fixed above.
    """

    if len(data) != source_size:
        raise AppNaviCountry12Refused(
            f"source size mismatch: expected {source_size}, observed {len(data)}"
        )
    observed = appnavi_country12_digest(data)
    if observed != source_sha256:
        raise AppNaviCountry12Refused(
            f"source hash mismatch: expected {source_sha256}, observed {observed}"
        )
    if not preimage or len(preimage) != len(postimage):
        raise AppNaviCountry12Refused("patch must be nonempty and same-length")
    end = patch_offset + len(preimage)
    if patch_offset < 0 or end > len(data):
        raise AppNaviCountry12Refused("patch offset is outside the admitted source")
    if data[patch_offset:end] != preimage:
        raise AppNaviCountry12Refused("function-entry preimage mismatch")
    candidate = bytearray(data)
    candidate[patch_offset:end] = postimage
    return bytes(candidate)


def appnavi_country12_patch(
    data: bytes,
    profile: Optional[str | AppNaviCountry12Profile] = None,
) -> bytes:
    """Return the candidate for a pinned profile or refuse an unknown input.

    With no requested profile, exact size and SHA-256 select the profile.  A
    requested profile must match the same exact identity; it never changes the
    EU or AU offset and pins used for an input.
    """

    selected = appnavi_country12_select_profile(data)
    if profile is not None:
        requested = _appnavi_country12_profile_named(profile)
        if selected != requested:
            raise AppNaviCountry12Refused(
                f"source is {selected.name}, requested profile is {requested.name}"
            )

    return _appnavi_country12_patch_admitted(
        data,
        source_size=selected.source_size,
        source_sha256=selected.source_sha256,
        patch_offset=selected.patch_offset,
        preimage=selected.preimage,
        postimage=selected.postimage,
    )


def _appnavi_country12_read_source(path: Path) -> bytes:
    """Read one bounded regular non-symlink source with stable metadata."""

    if path.is_symlink():
        raise AppNaviCountry12Refused("source must not be a symlink")
    try:
        before = path.stat()
    except OSError as exc:
        raise AppNaviCountry12Refused(f"source unavailable: {exc}") from exc
    pinned_sizes = {profile.source_size for profile in PROFILES.values()}
    if not stat.S_ISREG(before.st_mode) or before.st_size not in pinned_sizes:
        raise AppNaviCountry12Refused(
            "source must be a regular pinned AppNavi image"
        )
    try:
        data = path.read_bytes()
        after = path.stat()
    except OSError as exc:
        raise AppNaviCountry12Refused(f"source read failed: {exc}") from exc
    identity_before = (before.st_dev, before.st_ino, before.st_size, before.st_mtime_ns)
    identity_after = (after.st_dev, after.st_ino, after.st_size, after.st_mtime_ns)
    if identity_before != identity_after:
        raise AppNaviCountry12Refused("source changed while reading")
    return data


def _appnavi_country12_publish(destination: Path, data: bytes) -> None:
    """Publish *data* once using a same-directory temporary and hard link."""

    parent = destination.parent.resolve(strict=True)
    if destination.is_symlink() or destination.exists():
        raise AppNaviCountry12Refused("destination already exists")
    fd, temporary_name = tempfile.mkstemp(prefix=f".{destination.name}.", dir=parent)
    temporary = Path(temporary_name)
    try:
        with os.fdopen(fd, "wb") as handle:
            os.fchmod(handle.fileno(), 0o755)
            handle.write(data)
            handle.flush()
            os.fsync(handle.fileno())
        os.link(temporary, destination, follow_symlinks=False)
        directory_fd = os.open(parent, os.O_RDONLY)
        try:
            os.fsync(directory_fd)
        finally:
            os.close(directory_fd)
    except FileExistsError as exc:
        raise AppNaviCountry12Refused("destination appeared during publication") from exc
    except OSError as exc:
        raise AppNaviCountry12Refused(f"candidate publication failed: {exc}") from exc
    finally:
        try:
            temporary.unlink()
        except FileNotFoundError:
            pass


def appnavi_country12_prepare(
    source: Path,
    destination: Path,
    profile: Optional[str | AppNaviCountry12Profile] = None,
) -> str:
    """Build, verify and atomically publish the exact candidate.

    Returns the candidate SHA-256.  The source remains unchanged and an
    existing destination is never replaced.
    """

    data = _appnavi_country12_read_source(source)
    selected = appnavi_country12_select_profile(data)
    if profile is not None and selected != _appnavi_country12_profile_named(profile):
        requested = _appnavi_country12_profile_named(profile)
        raise AppNaviCountry12Refused(
            f"source is {selected.name}, requested profile is {requested.name}"
        )
    candidate = appnavi_country12_patch(data, selected)
    candidate_sha256 = appnavi_country12_digest(candidate)
    if candidate_sha256 != selected.postimage_sha256:
        raise AppNaviCountry12Refused(
            "candidate hash mismatch: "
            f"expected {selected.postimage_sha256}, observed {candidate_sha256}"
        )
    _appnavi_country12_publish(destination, candidate)
    if appnavi_country12_digest(destination.read_bytes()) != candidate_sha256:
        raise AppNaviCountry12Refused("published candidate verification failed")
    return candidate_sha256


def appnavi_country12_main() -> int:
    """Command-line entry point."""

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    parser.add_argument("--profile", choices=tuple(PROFILES), default=None)
    parser.add_argument("--version", action="version", version=VERSION)
    args = parser.parse_args()
    try:
        digest = appnavi_country12_prepare(
            args.source, args.destination, args.profile
        )
    except (AppNaviCountry12Refused, OSError) as exc:
        parser.exit(2, f"appnavi-country12: refused: {exc}\n")
    print(digest)
    return 0


if __name__ == "__main__":
    raise SystemExit(appnavi_country12_main())
