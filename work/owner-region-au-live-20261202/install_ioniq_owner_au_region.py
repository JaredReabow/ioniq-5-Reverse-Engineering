#!/usr/bin/env python3
"""Install or restore the deterministic owner AU one-shot systemd unit.

This is an offline target-root transaction. It never contacts a device. Install
accepts only an absent unit or the exact owned unit; any other unit or
enablement path is refused. Restore uses the exact backup recorded during
install.
"""

from __future__ import annotations

import argparse
import hashlib
import os
from pathlib import Path
import stat
import sys
import tempfile


VERSION = "0.7.3"
UNIT_SHA = "0fb446df6a1b86729902e8455404a997ad52fb576ac0f3a536430910098ee554"
UNIT_SIZE = 954
PREVIOUS_UNIT_SHA = "c298929c710a19647caff08cad79b62160e66be12c8e588f7e3ef9ee777648cc"
UNIT_REL = Path("etc/systemd/system/ioniq-owner-au-region.service")
WANTS_REL = Path("etc/systemd/system/multi-user.target.wants/ioniq-owner-au-region.service")
WANTS_TARGET = "../ioniq-owner-au-region.service"
STATE_REL = Path("rw_data/owner-region-au/persist/v0.7.3-systemd")
BACKUP_REL = STATE_REL / "ioniq-owner-au-region.service.preimage"
RECEIPT_REL = STATE_REL / "install.receipt"


class Refusal(Exception):
    """A deterministic safety refusal."""


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def check_root(root: Path) -> Path:
    if root.is_symlink():
        raise Refusal(f"root-symlink: {root}")
    if not root.is_dir():
        raise Refusal(f"root-not-directory: {root}")
    return root.resolve(strict=True)


def safe_relative(root: Path, relative: Path) -> Path:
    current = root
    for part in relative.parts[:-1]:
        current = current / part
        if current.is_symlink():
            raise Refusal(f"parent-symlink: {current}")
    return root / relative


def ensure_parent(root: Path, path: Path) -> None:
    current = root
    for part in path.relative_to(root).parts[:-1]:
        current = current / part
        if current.is_symlink():
            raise Refusal(f"parent-symlink: {current}")
        if not current.exists():
            current.mkdir(mode=0o755)
        elif not current.is_dir():
            raise Refusal(f"parent-not-directory: {current}")


def read_optional_regular(path: Path) -> tuple[bytes, int] | None:
    if path.is_symlink():
        raise Refusal(f"symlink: {path}")
    if not path.exists():
        return None
    flags = os.O_RDONLY | getattr(os, "O_NOFOLLOW", 0)
    try:
        fd = os.open(path, flags)
    except OSError as exc:
        raise Refusal(f"open: {path}: {exc}") from exc
    try:
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode):
            raise Refusal(f"not-regular: {path}")
        chunks = []
        while True:
            chunk = os.read(fd, 1024 * 1024)
            if not chunk:
                break
            chunks.append(chunk)
        return b"".join(chunks), stat.S_IMODE(info.st_mode)
    finally:
        os.close(fd)


def atomic_write(path: Path, data: bytes, mode: int) -> None:
    if path.is_symlink():
        raise Refusal(f"symlink: {path}")
    fd, name = tempfile.mkstemp(prefix=f".{path.name}.", dir=path.parent)
    temp = Path(name)
    try:
        with os.fdopen(fd, "wb") as stream:
            stream.write(data)
            stream.flush()
            os.fsync(stream.fileno())
        os.chmod(temp, mode)
        os.replace(temp, path)
        dirfd = os.open(path.parent, os.O_RDONLY)
        try:
            os.fsync(dirfd)
        finally:
            os.close(dirfd)
    finally:
        temp.unlink(missing_ok=True)


def ensure_symlink(path: Path, target: str) -> None:
    if path.is_symlink():
        if os.readlink(path) != target:
            raise Refusal(f"enablement-target: {path}")
        return
    if path.exists():
        raise Refusal(f"enablement-not-symlink: {path}")
    temp = path.with_name(f".{path.name}.{os.getpid()}.tmp")
    try:
        temp.symlink_to(target)
        os.replace(temp, path)
    finally:
        if temp.is_symlink():
            temp.unlink()


def remove_owned_symlink(path: Path, target: str) -> None:
    if not path.is_symlink():
        if path.exists():
            raise Refusal(f"enablement-not-symlink: {path}")
        return
    if os.readlink(path) != target:
        raise Refusal(f"enablement-target: {path}")
    path.unlink()


def parse_receipt(data: bytes) -> dict[str, str]:
    result: dict[str, str] = {}
    for line in data.decode("ascii").splitlines():
        if "=" in line:
            key, value = line.split("=", 1)
            result[key] = value
    return result


def receipt_text(fields: dict[str, str]) -> bytes:
    order = (
        "version",
        "state",
        "unit_sha256",
        "unit_size",
        "preimage",
        "preimage_sha256",
        "preimage_mode",
        "preimage_enablement",
    )
    return "".join(f"{key}={fields.get(key, '')}\n" for key in order).encode()


def load_source(path: Path) -> bytes:
    source = read_optional_regular(path)
    if source is None:
        raise Refusal(f"source-missing: {path}")
    data, _mode = source
    if len(data) != UNIT_SIZE:
        raise Refusal(f"source-size: {len(data)}")
    if sha256(data) != UNIT_SHA:
        raise Refusal(f"source-hash: {sha256(data)}")
    return data


def install(root: Path, source_path: Path) -> None:
    root = check_root(root)
    source = load_source(source_path)
    unit_path = safe_relative(root, UNIT_REL)
    wants_path = safe_relative(root, WANTS_REL)
    state_dir = safe_relative(root, STATE_REL)
    backup_path = safe_relative(root, BACKUP_REL)
    receipt_path = safe_relative(root, RECEIPT_REL)

    target = read_optional_regular(unit_path)
    if target is None:
        preimage = "absent"
        preimage_sha = ""
        preimage_mode = 0o644
        preimage_bytes = b""
    else:
        preimage_bytes, preimage_mode = target
        preimage_sha = sha256(preimage_bytes)
        if preimage_sha not in (UNIT_SHA, PREVIOUS_UNIT_SHA):
            raise Refusal(f"foreign-unit: {preimage_sha}")
        preimage = "present"

    if wants_path.is_symlink():
        if os.readlink(wants_path) != WANTS_TARGET:
            raise Refusal(f"foreign-enablement: {os.readlink(wants_path)}")
        preimage_enablement = "present"
    elif wants_path.exists():
        raise Refusal(f"foreign-enablement-file: {wants_path}")
    else:
        preimage_enablement = "absent"

    existing_receipt = read_optional_regular(receipt_path)
    if existing_receipt is not None:
        fields = parse_receipt(existing_receipt[0])
        if (
            fields.get("version") != "1"
            or fields.get("unit_sha256") != UNIT_SHA
            or fields.get("state") not in ("installed", "restored")
        ):
            raise Refusal("receipt-drift")
        if fields.get("state") == "installed":
            if target is None or sha256(target[0]) != UNIT_SHA:
                raise Refusal("installed-target-drift")
            if not wants_path.is_symlink() or os.readlink(wants_path) != WANTS_TARGET:
                raise Refusal("installed-enablement-drift")
            print(f"state=already-installed unit_sha256={UNIT_SHA}")
            return

    ensure_parent(root, unit_path)
    ensure_parent(root, wants_path)
    ensure_parent(root, receipt_path)
    if not state_dir.exists():
        state_dir.mkdir(mode=0o700)
    elif state_dir.is_symlink() or not state_dir.is_dir():
        raise Refusal(f"state-not-directory: {state_dir}")

    if backup_path.exists() or backup_path.is_symlink():
        existing_backup = read_optional_regular(backup_path)
        if existing_backup is None:
            raise Refusal("state-orphan")
    if existing_receipt is None:
        if preimage == "present":
            atomic_write(backup_path, preimage_bytes, preimage_mode)
        fields = {
            "version": "1",
            "state": "installing",
            "unit_sha256": UNIT_SHA,
            "unit_size": str(UNIT_SIZE),
            "preimage": preimage,
            "preimage_sha256": preimage_sha,
            "preimage_mode": f"{preimage_mode:04o}",
            "preimage_enablement": preimage_enablement,
        }
        atomic_write(receipt_path, receipt_text(fields), 0o600)

    atomic_write(unit_path, source, 0o644)
    ensure_symlink(wants_path, WANTS_TARGET)
    installed = read_optional_regular(unit_path)
    if installed is None or sha256(installed[0]) != UNIT_SHA:
        raise Refusal("installed-verification")
    if os.readlink(wants_path) != WANTS_TARGET:
        raise Refusal("installed-enablement")

    fields = parse_receipt(read_optional_regular(receipt_path)[0])
    fields["state"] = "installed"
    atomic_write(receipt_path, receipt_text(fields), 0o600)
    print(f"state=installed unit_sha256={UNIT_SHA}")


def restore(root: Path) -> None:
    root = check_root(root)
    unit_path = safe_relative(root, UNIT_REL)
    wants_path = safe_relative(root, WANTS_REL)
    state_dir = safe_relative(root, STATE_REL)
    backup_path = safe_relative(root, BACKUP_REL)
    receipt_path = safe_relative(root, RECEIPT_REL)

    receipt_data = read_optional_regular(receipt_path)
    if receipt_data is None:
        if unit_path.exists() and not unit_path.is_symlink():
            raise Refusal("receipt-missing-with-target")
        if wants_path.is_symlink() or wants_path.exists():
            raise Refusal("receipt-missing-with-enablement")
        print("state=not-installed")
        return
    fields = parse_receipt(receipt_data[0])
    if fields.get("version") != "1" or fields.get("unit_sha256") != UNIT_SHA:
        raise Refusal("receipt-drift")

    target = read_optional_regular(unit_path)
    if target is not None and sha256(target[0]) != UNIT_SHA:
        raise Refusal(f"foreign-or-drifted-target: {sha256(target[0])}")
    if wants_path.is_symlink():
        if os.readlink(wants_path) != WANTS_TARGET:
            raise Refusal(f"foreign-enablement: {os.readlink(wants_path)}")
    elif wants_path.exists():
        raise Refusal(f"foreign-enablement-file: {wants_path}")

    preimage = fields.get("preimage")
    if preimage == "present":
        backup = read_optional_regular(backup_path)
        if backup is None:
            raise Refusal("preimage-missing")
        if sha256(backup[0]) != fields.get("preimage_sha256"):
            raise Refusal("preimage-hash-drift")
        mode_text = fields.get("preimage_mode", "0644")
        try:
            mode = int(mode_text, 8)
        except ValueError as exc:
            raise Refusal("preimage-mode-drift") from exc
        ensure_parent(root, unit_path)
        atomic_write(unit_path, backup[0], mode)
    elif preimage == "absent":
        if unit_path.is_symlink():
            raise Refusal("target-symlink")
        if unit_path.exists():
            current = read_optional_regular(unit_path)
            if current is None or sha256(current[0]) != UNIT_SHA:
                raise Refusal("target-drift")
            unit_path.unlink()
    else:
        raise Refusal("receipt-preimage-state")

    if fields.get("preimage_enablement") == "present":
        ensure_parent(root, wants_path)
        ensure_symlink(wants_path, WANTS_TARGET)
    elif fields.get("preimage_enablement") == "absent":
        remove_owned_symlink(wants_path, WANTS_TARGET)
    else:
        raise Refusal("receipt-enablement-state")

    if preimage == "present":
        final = read_optional_regular(unit_path)
        if final is None or sha256(final[0]) != fields.get("preimage_sha256"):
            raise Refusal("restore-verification")
    elif unit_path.exists() or unit_path.is_symlink():
        raise Refusal("restore-target-remains")

    fields["state"] = "restored"
    if state_dir.is_dir() and not state_dir.is_symlink():
        atomic_write(receipt_path, receipt_text(fields), 0o600)
    print(f"state=restored preimage={preimage}")


def status(root: Path) -> None:
    root = check_root(root)
    receipt_path = safe_relative(root, RECEIPT_REL)
    receipt = read_optional_regular(receipt_path)
    if receipt is None:
        print("state=absent")
        return
    print(receipt[0].decode("ascii"), end="")
    unit_path = safe_relative(root, UNIT_REL)
    target = read_optional_regular(unit_path)
    print(f"target={'absent' if target is None else sha256(target[0])}")


def parser() -> argparse.ArgumentParser:
    top = argparse.ArgumentParser(description=__doc__)
    top.add_argument("--version", action="version", version=VERSION)
    commands = top.add_subparsers(dest="mode", required=True)
    for name in ("install", "restore", "status"):
        command = commands.add_parser(name)
        command.add_argument("--root", required=True, type=Path)
        if name == "install":
            command.add_argument(
                "--source",
                type=Path,
                default=Path(__file__).resolve().parent
                / "systemd"
                / "ioniq-owner-au-region.service",
            )
    return top


def main(argv: list[str] | None = None) -> int:
    args = parser().parse_args(argv)
    try:
        if args.mode == "install":
            install(args.root, args.source)
        elif args.mode == "restore":
            restore(args.root)
        else:
            status(args.root)
    except Refusal as exc:
        print(f"au-unit-install: refused {exc}", file=sys.stderr)
        return 78
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
