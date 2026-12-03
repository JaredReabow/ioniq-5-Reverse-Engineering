#!/usr/bin/env python3
"""Stage and reversibly bind an AU presentation-region payload.

Writes only below /rw_data/owner-region-au. Activation bind-mounts a staged,
hash-pinned copy over the vendor executable and remounts it read-only. The
vendor inode is preserved, no reboot is performed, and AU effects are not
claimed without live observation.
"""
from __future__ import annotations

import argparse
import datetime
import hashlib
import json
import os
from pathlib import Path
import re
import stat
import subprocess
import uuid

VERSION = "0.6.0"
SCHEMA = "ioniq5-au-region-deployment/1"
STAGE_ROOT = "/rw_data/owner-region-au"
COVERAGE = "bind mount only; native getters, startup-region effect, restart and boot persistence unverified"

APPSETUP_STOCK = "5221ed11a7945eee448c39f8c0a6b52ee2e3130ff8df5fb8b0a9d1c2343200b3"
APPSETUP_CURRENT = "557239b6b3627bcfdbcf058a13bfe38a1c4917d6896a2c9d3e2047fd79b0d286"
APPSETUP_PATCHED = "e54af1104d34b9d530567e730525494cc5b021147e8ab5949a4a09c6e9bc646e"
APPSETUP_CANDIDATES = (APPSETUP_CURRENT, APPSETUP_PATCHED)
APPSETUP_SIZE = 15043040
APPSETUP_PATCHES = (
    (0x29D7F7, bytes.fromhex("bfba000000"), bytes.fromhex("be0c000000")),
    (0x29D819, bytes.fromhex("e8027ce3ff"), bytes.fromhex("31c0909090")),
    (0x2D6EFC, bytes.fromhex("4889df8b02"), bytes.fromhex("535f6a0c58")),
)
LAUNCHER_STOCK = "d00efd1363dcaef2c3c5b3c5aefc01d0eea99dce84d60647ab036ce65113e2e0"
LAUNCHER_PATCHED = "033a0fbfd1e536395624d4e23c5ca08e3794beea2375b58f331ecc8589d52e7a"
LAUNCHER_SIZE = 407720
LAUNCHER_OFFSET = 0x34567
LAUNCHER_BEFORE = bytes.fromhex("410fb65d42")
LAUNCHER_AFTER = bytes.fromhex("bb0c000000")

PAYLOADS = {
    "appsetup": {"target": "/app/bin/AppSetup", "stock": APPSETUP_STOCK,
                 "patched": APPSETUP_PATCHED, "candidates": APPSETUP_CANDIDATES,
                 "size": APPSETUP_SIZE, "admitted": True},
    "applauncher": {"target": "/app/bin/AppLauncher", "stock": LAUNCHER_STOCK,
                    "patched": LAUNCHER_PATCHED, "size": LAUNCHER_SIZE, "admitted": False,
                    "gate": "shared constructor with six direct callers; scope unqualified"},
}
RECEIPT_NAME = "receipt.json"
JOURNAL_NAME = "journal"


class Refused(Exception):
    """Admission or transaction refusal."""


class Crash(BaseException):
    """Test-only simulated interruption that bypasses cleanup handlers."""


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def appsetup_patch(data: bytes) -> bytes:
    """Return the pinned AU startup-and-notification postimage or refuse."""
    if len(data) != APPSETUP_SIZE or sha256(data) != APPSETUP_STOCK:
        raise Refused("unsupported AppSetup stock hash or size")
    result = bytearray(data)
    for offset, before, after in APPSETUP_PATCHES:
        if result[offset:offset + len(before)] != before:
            raise Refused("AppSetup instruction context mismatch")
        result[offset:offset + len(before)] = after
    output = bytes(result)
    if sha256(output) != APPSETUP_PATCHED:
        raise Refused("unexpected AppSetup postimage")
    return output


def appsetup_notification_patch(data: bytes) -> bytes:
    """Return the currently installed notification-only postimage or refuse."""
    if len(data) != APPSETUP_SIZE or sha256(data) != APPSETUP_STOCK:
        raise Refused("unsupported AppSetup stock hash or size")
    result = bytearray(data)
    for offset, before, after in APPSETUP_PATCHES[:2]:
        if result[offset:offset + len(before)] != before:
            raise Refused("AppSetup instruction context mismatch")
        result[offset:offset + len(before)] = after
    output = bytes(result)
    if sha256(output) != APPSETUP_CURRENT:
        raise Refused("unexpected current AppSetup postimage")
    return output


def applauncher_patch(data: bytes) -> bytes:
    """Return the experimental country-12 postimage or refuse."""
    if len(data) != LAUNCHER_SIZE or sha256(data) != LAUNCHER_STOCK:
        raise Refused("unsupported AppLauncher stock hash or size")
    if data[LAUNCHER_OFFSET:LAUNCHER_OFFSET + len(LAUNCHER_BEFORE)] != LAUNCHER_BEFORE:
        raise Refused("AppLauncher instruction context mismatch")
    result = bytearray(data)
    result[LAUNCHER_OFFSET:LAUNCHER_OFFSET + len(LAUNCHER_AFTER)] = LAUNCHER_AFTER
    output = bytes(result)
    if sha256(output) != LAUNCHER_PATCHED:
        raise Refused("unexpected AppLauncher postimage")
    return output


def _payload(name: str) -> dict:
    if name not in PAYLOADS:
        raise Refused("unknown payload")
    return PAYLOADS[name]


def _now() -> str:
    return datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def _ident(st: os.stat_result) -> str:
    return "%d:%d" % (st.st_dev, st.st_ino)


def _safe(absolute: str) -> bool:
    return (absolute.startswith("/") and bool(re.fullmatch(r"/[A-Za-z0-9_./:-]+", absolute))
            and ".." not in Path(absolute).parts)


class LiveHost:
    """Real Linux files, /proc/mountinfo and mount(8)."""

    fixture = False

    def __init__(self):
        self.root = Path("/")
        self.expected_uid = 0

    def path(self, absolute: str) -> Path:
        return Path(absolute)

    def _run(self, argv):
        try:
            done = subprocess.run(argv, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                  timeout=20, check=False)
        except (OSError, subprocess.TimeoutExpired) as error:
            raise Refused("command failed: " + argv[0]) from error
        if done.returncode:
            raise Refused("%s failed (%d)" % (argv[0], done.returncode))

    def lstat(self, absolute: str) -> os.stat_result:
        return os.lstat(self.path(absolute))

    def source_matches(self, target: str, source: str) -> bool:
        """True when the mounted target resolves to the staged source inode."""
        try:
            return _ident(os.stat(self.path(target))) == _ident(os.stat(self.path(source)))
        except OSError:
            return False

    def read(self, absolute: str, maximum: int = 64 * 1024 * 1024) -> bytes:
        fd = os.open(self.path(absolute), os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
        try:
            before = os.fstat(fd)
            if not stat.S_ISREG(before.st_mode) or before.st_size > maximum:
                raise Refused("invalid file or size: " + absolute)
            with os.fdopen(fd, "rb", closefd=False) as stream:
                data = stream.read(maximum + 1)
            after = os.fstat(fd)
            if len(data) != before.st_size or _ident(before) != _ident(after):
                raise Refused("file changed during read")
            return data
        finally:
            os.close(fd)

    def write_new(self, absolute: str, data: bytes, mode: int = 0o600) -> None:
        fd = os.open(self.path(absolute), os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, mode)
        try:
            with os.fdopen(fd, "wb", closefd=False) as stream:
                stream.write(data)
                stream.flush()
                os.fsync(stream.fileno())
        finally:
            os.close(fd)

    def replace(self, absolute: str, data: bytes, mode: int = 0o600) -> None:
        parent = str(Path(absolute).parent)
        temporary = parent + "/.replace-" + uuid.uuid4().hex
        self.write_new(temporary, data, mode)
        os.replace(self.path(temporary), self.path(absolute))
        self.fsync_dir(parent)

    def mkdir(self, absolute: str, mode: int = 0o700) -> None:
        os.mkdir(self.path(absolute), mode)
        self.fsync_dir(str(Path(absolute).parent))

    def fsync_dir(self, absolute: str) -> None:
        fd = os.open(self.path(absolute), os.O_RDONLY | os.O_DIRECTORY)
        try:
            os.fsync(fd)
        finally:
            os.close(fd)

    def unlink(self, absolute: str) -> None:
        try:
            os.unlink(self.path(absolute))
        except FileNotFoundError:
            pass

    def boot_id(self) -> str:
        return self.read("/proc/sys/kernel/random/boot_id", 256).decode().strip()

    def mounts(self) -> dict:
        table = {}
        raw = self.read("/proc/self/mountinfo", 4 * 1024 * 1024).decode().splitlines()
        for line in raw:
            fields = line.split(" ")
            if len(fields) >= 6:
                table[fields[4]] = {"id": fields[0], "source": fields[3],
                                    "ro": "ro" in fields[5].split(",")}
        return table

    def root_read_only(self) -> bool:
        for line in self.read("/proc/mounts", 1024 * 1024).decode().splitlines():
            fields = line.split()
            if len(fields) >= 4 and fields[1] == "/":
                return "ro" in fields[3].split(",")
        return False

    def pid1_namespace(self) -> bool:
        try:
            return os.readlink("/proc/self/ns/mnt") == os.readlink("/proc/1/ns/mnt")
        except OSError:
            return False

    def bind_ro(self, source: str, target: str) -> None:
        self._run(["mount", "--bind", source, target])
        self._run(["mount", "-o", "remount,bind,ro", target])

    def unmount(self, target: str) -> None:
        self._run(["umount", target])


class FixtureHost(LiveHost):
    """Synthetic write root with an in-memory bind-mount table."""

    fixture = True

    def __init__(self, root, *, root_read_only: bool = True):
        self.root = Path(root)
        self.expected_uid = os.geteuid()
        self.mount_state = self.root / ".fixture-mounts.json"
        try:
            self.mount_table = json.loads(self.mount_state.read_text())
        except (FileNotFoundError, ValueError):
            self.mount_table = {}
        self.root_ro = root_read_only
        self.boot = "fixture-boot-1"
        self.next_id = 10
        self.on_bind = None
        self.fail_before_bind = False

    def path(self, absolute: str) -> Path:
        if not _safe(absolute):
            raise Refused("invalid path")
        return self.root / absolute.lstrip("/")

    def lstat(self, absolute: str) -> os.stat_result:
        return os.lstat(self.path(absolute))

    def source_matches(self, target: str, source: str) -> bool:
        entry = self.mount_table.get(target)
        return bool(entry and entry["source"] == source)

    def _resolved(self, absolute: str) -> Path:
        best = None
        for target in self.mount_table:
            if absolute == target or absolute.startswith(target + "/"):
                if best is None or len(target) > len(best):
                    best = target
        if best is None:
            return self.path(absolute)
        return self.path(self.mount_table[best]["source"] + absolute[len(best):])

    def read(self, absolute: str, maximum: int = 64 * 1024 * 1024) -> bytes:
        path = self._resolved(absolute)
        before = os.lstat(path)
        if stat.S_ISLNK(before.st_mode) or not stat.S_ISREG(before.st_mode) or before.st_size > maximum:
            raise Refused("invalid file or size: " + absolute)
        data = path.read_bytes()
        if len(data) != before.st_size:
            raise Refused("file changed during read")
        return data

    def write_new(self, absolute: str, data: bytes, mode: int = 0o600) -> None:
        if absolute in self.mount_table:
            raise Refused("cannot write through an active mount")
        path = self.path(absolute)
        fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, mode)
        with os.fdopen(fd, "wb") as stream:
            stream.write(data)
            stream.flush()
            os.fsync(stream.fileno())

    def replace(self, absolute: str, data: bytes, mode: int = 0o600) -> None:
        temporary = str(Path(absolute).parent) + "/.replace-" + uuid.uuid4().hex
        self.write_new(temporary, data, mode)
        os.replace(self.path(temporary), self.path(absolute))

    def mkdir(self, absolute: str, mode: int = 0o700) -> None:
        os.mkdir(self.path(absolute), mode)

    def fsync_dir(self, absolute: str) -> None:
        return None

    def boot_id(self) -> str:
        return self.boot

    def root_read_only(self) -> bool:
        return self.root_ro

    def pid1_namespace(self) -> bool:
        return True

    def mounts(self) -> dict:
        return {key: dict(value) for key, value in self.mount_table.items()}

    def _save_mounts(self) -> None:
        self.mount_state.write_text(json.dumps(self.mount_table, sort_keys=True) + "\n")

    def bind_ro(self, source: str, target: str) -> None:
        if target in self.mount_table:
            raise Refused("target already mounted")
        if self.fail_before_bind:
            self.fail_before_bind = False
            raise Crash("synthetic interruption before bind")
        source_stat = os.lstat(self.path(source))
        if not stat.S_ISREG(source_stat.st_mode):
            raise Refused("bind source must be a regular file")
        self.next_id += 1
        self.mount_table[target] = {"id": str(self.next_id), "source": source,
                                    "ro": True, "identity": _ident(source_stat)}
        self._save_mounts()
        if self.on_bind:
            hook, self.on_bind = self.on_bind, None
            hook(source, target)

    def unmount(self, target: str) -> None:
        if target not in self.mount_table:
            raise Refused("target is not mounted")
        del self.mount_table[target]
        self._save_mounts()


def _private_dir(host, path: str, *, create: bool) -> None:
    try:
        st = host.lstat(path)
    except FileNotFoundError:
        if not create:
            raise Refused("missing private directory: " + path)
        parent = str(Path(path).parent)
        try:
            pst = host.lstat(parent)
        except OSError as error:
            raise Refused("parent unavailable: " + parent) from error
        if pst.st_uid != host.expected_uid:
            raise Refused("parent must be root-owned")
        host.mkdir(path, 0o700)
        st = host.lstat(path)
    if stat.S_ISLNK(st.st_mode) or not stat.S_ISDIR(st.st_mode):
        raise Refused("unsafe directory: " + path)
    if st.st_uid != host.expected_uid or st.st_mode & 0o077:
        raise Refused("directory must be root-owned and private: " + path)


def _manifest(host, generation: str) -> dict:
    if not re.fullmatch(r"gen-[0-9TZ:-]+-[0-9a-f]{8}", generation):
        raise Refused("invalid generation name")
    generation_dir = STAGE_ROOT + "/" + generation
    _private_dir(host, generation_dir, create=False)
    marker = host.read(generation_dir + "/.complete", 512).decode().strip().split(" ")
    if len(marker) != 2 or marker[0] != generation:
        raise Refused("generation marker mismatch")
    manifest = json.loads(host.read(generation_dir + "/manifest.json", 65536).decode())
    if sha256((json.dumps(manifest, sort_keys=True, separators=(",", ":")) + "\n").encode()) != marker[1]:
        raise Refused("manifest digest mismatch")
    if manifest.get("schema") != SCHEMA or manifest.get("generation") != generation:
        raise Refused("manifest identity mismatch")
    payloads = manifest.get("payloads")
    if not isinstance(payloads, dict):
        raise Refused("manifest payloads invalid")
    for name, recorded in payloads.items():
        spec = _payload(name)
        candidates = spec.get("candidates", (spec["patched"],))
        if (not isinstance(recorded, dict)
                or recorded.get("stock") != spec["stock"]
                or recorded.get("size") != spec["size"]
                or recorded.get("patched") not in candidates):
            raise Refused("manifest payload identity mismatch: " + name)
    return manifest


def _receipt_path() -> str:
    return STAGE_ROOT + "/" + RECEIPT_NAME


def _read_receipt(host):
    try:
        raw = host.read(_receipt_path(), 65536)
    except (FileNotFoundError, Refused):
        return None
    try:
        value = json.loads(raw.decode())
    except (UnicodeError, ValueError) as error:
        raise Refused("receipt is not valid JSON") from error
    if not isinstance(value, dict) or value.get("schema") != SCHEMA:
        raise Refused("receipt schema mismatch")
    return value


def _write_receipt(host, receipt: dict) -> None:
    receipt = dict(receipt)
    receipt["schema"] = SCHEMA
    receipt["receipt_version"] = 1
    receipt["updated_at"] = _now()
    data = (json.dumps(receipt, sort_keys=True, separators=(",", ":")) + "\n").encode()
    host.replace(_receipt_path(), data, 0o600)


def _stock_ok(host, name: str, target: str) -> None:
    spec = _payload(name)
    st = host.lstat(target)
    if stat.S_ISLNK(st.st_mode) or not stat.S_ISREG(st.st_mode):
        raise Refused("target is not a regular non-symlink file: " + target)
    if st.st_uid != host.expected_uid or st.st_mode & 0o022:
        raise Refused("target ownership or mode unsafe: " + target)
    if st.st_size != spec["size"] or sha256(host.read(target, spec["size"] + 1)) != spec["stock"]:
        raise Refused("stock hash mismatch: " + target)


def _candidate_ok(host, name: str, target: str, expected: str) -> None:
    """Require one exact admitted candidate and preserve its size."""
    spec = _payload(name)
    st = host.lstat(target)
    if stat.S_ISLNK(st.st_mode) or not stat.S_ISREG(st.st_mode):
        raise Refused("candidate is not a regular non-symlink file: " + target)
    if st.st_uid != host.expected_uid or st.st_mode & 0o022:
        raise Refused("candidate ownership or mode unsafe: " + target)
    if expected not in spec.get("candidates", (spec["patched"],)):
        raise Refused("candidate hash is not admitted: " + name)
    if st.st_size != spec["size"] or sha256(host.read(target, spec["size"] + 1)) != expected:
        raise Refused("candidate hash mismatch: " + target)


def _need_root(host) -> None:
    if not host.fixture and os.geteuid() != 0:
        raise Refused("root required")


def stage(host, source: str, names, *, allow_launcher: bool = False) -> dict:
    """Create one private generation with exact preimage and postimage."""
    _need_root(host)
    if "applauncher" in names and not allow_launcher:
        raise Refused("AppLauncher payload requires --allow-unqualified-launcher")
    if not names:
        raise Refused("at least one payload is required")
    _private_dir(host, STAGE_ROOT, create=True)
    if not host.root_read_only():
        raise Refused("root filesystem must be mounted read-only")
    if not host.pid1_namespace():
        raise Refused("activation must run in the PID1 mount namespace")
    boot = host.boot_id()
    generation = ("gen-" + datetime.datetime.now(datetime.timezone.utc).strftime("%Y%m%dT%H%M%SZ")
                  + "-" + uuid.uuid4().hex[:8])
    generation_dir = STAGE_ROOT + "/" + generation
    host.mkdir(generation_dir, 0o700)
    storage = {}
    for name in sorted(set(names)):
        spec = _payload(name)
        data = host.read(source, spec["size"] + 1)
        patched = applauncher_patch(data) if name == "applauncher" else appsetup_patch(data)
        host.mkdir(generation_dir + "/" + name, 0o700)
        host.write_new(generation_dir + "/" + name + "/stock", data, 0o600)
        host.write_new(generation_dir + "/" + name + "/patched", patched, 0o700)
        storage[name] = {"target": spec["target"], "stock": spec["stock"],
                         "patched": spec["patched"], "size": spec["size"],
                         "candidates": spec.get("candidates", (spec["patched"],)),
                         "admitted": spec["admitted"]}
    manifest = {"schema": SCHEMA, "generation": generation, "created_at": _now(),
                "boot_id": boot, "payloads": storage,
                "activation": "bind+remount-ro; no reboot; /app inode preserved"}
    data = (json.dumps(manifest, sort_keys=True, separators=(",", ":")) + "\n").encode()
    host.write_new(generation_dir + "/manifest.json", data, 0o600)
    host.write_new(generation_dir + "/.complete",
                   (generation + " " + sha256(data) + "\n").encode(), 0o600)
    host.fsync_dir(generation_dir)
    return manifest


def _journal(host, generation: str) -> str:
    path = STAGE_ROOT + "/" + generation + "/" + JOURNAL_NAME
    _private_dir(host, path, create=True)
    return path


def _paths(host, generation: str, name: str):
    journal = _journal(host, generation)
    return journal + "/" + name + ".intent", journal + "/" + name + ".id"


def _clear(host, generation: str, name: str) -> None:
    intent, ident = _paths(host, generation, name)
    host.unlink(ident)
    host.unlink(intent)


def _owned(host, generation: str, name: str, mounts: dict) -> bool:
    """True for an owned mount, False for a cleanly absent one."""
    spec = _payload(name)
    intent, ident = _paths(host, generation, name)
    try:
        host.lstat(intent)
    except FileNotFoundError:
        if spec["target"] in mounts:
            raise Refused("foreign mount requires reconciliation: " + spec["target"])
        return False
    if spec["target"] not in mounts:
        _clear(host, generation, name)
        return False
    mount = mounts[spec["target"]]
    expected = STAGE_ROOT + "/" + generation + "/" + name + "/patched"
    if not mount["ro"] or not host.source_matches(spec["target"], expected):
        raise Refused("mount source or read-only state mismatch: " + spec["target"])
    try:
        recorded = host.read(ident, 256).decode().strip()
    except FileNotFoundError:
        # The crash window between bind and journal write is recoverable only
        # when the mount source is this generation's exact staged postimage.
        host.write_new(ident, (mount["id"] + "\n").encode(), 0o600)
        recorded = mount["id"]
    if mount["id"] != recorded:
        raise Refused("mount identity or read-only state mismatch: " + spec["target"])
    if sha256(host.read(spec["target"], spec["size"] + 1)) != spec["patched"]:
        raise Refused("bound content drift: " + spec["target"])
    return True


def _unmount(host, generation: str, name: str) -> None:
    spec = _payload(name)
    mounts = host.mounts()
    if spec["target"] not in mounts:
        _clear(host, generation, name)
    elif _owned(host, generation, name, mounts):
        host.unmount(spec["target"])
        if spec["target"] in host.mounts():
            raise Refused("mount remains after unmount: " + spec["target"])
        _clear(host, generation, name)


def apply(host, generation: str) -> dict:
    """Activate or reconcile one staged generation."""
    _need_root(host)
    manifest = _manifest(host, generation)
    if host.boot_id() != manifest.get("boot_id"):
        raise Refused("boot identity changed; stage again instead of resuming")
    if not host.root_read_only():
        raise Refused("root filesystem must be mounted read-only")
    names = sorted(manifest["payloads"])
    plan = {}
    for name in names:
        spec = manifest["payloads"][name]
        mounts = host.mounts()
        if spec["target"] in mounts and not _owned(host, generation, name, mounts):
            raise Refused("foreign mount requires reconciliation: " + spec["target"])
        if spec["target"] not in mounts:
            _stock_ok(host, name, spec["target"])
        candidate = STAGE_ROOT + "/" + generation + "/" + name + "/patched"
        preimage = STAGE_ROOT + "/" + generation + "/" + name + "/stock"
        _candidate_ok(host, name, candidate, spec["patched"])
        if sha256(host.read(preimage, spec["size"] + 1)) != spec["stock"]:
            raise Refused("staged preimage drift: " + name)
        plan[name] = {"target": spec["target"], "source": candidate, "sha256": spec["patched"]}
    receipt = {"state": "applying", "generation": generation,
               "boot_id": manifest["boot_id"], "payloads": plan}
    _write_receipt(host, receipt)
    try:
        for name in names:
            spec = manifest["payloads"][name]
            if _owned(host, generation, name, host.mounts()):
                continue
            intent, ident = _paths(host, generation, name)
            host.write_new(intent, (name + " " + spec["patched"] + "\n").encode(), 0o600)
            host.bind_ro(plan[name]["source"], spec["target"])
            mounts = host.mounts()
            if spec["target"] not in mounts:
                raise Refused("bind did not appear: " + spec["target"])
            host.write_new(ident, (mounts[spec["target"]]["id"] + "\n").encode(), 0o600)
            if not _owned(host, generation, name, host.mounts()):
                raise Refused("post-bind verification failed: " + spec["target"])
    except Exception:
        for name in reversed(names):
            try:
                _unmount(host, generation, name)
            except Refused:
                pass
        receipt["state"] = "failed"
        _write_receipt(host, receipt)
        raise
    receipt["state"] = "applied"
    receipt["applied_at"] = _now()
    _write_receipt(host, receipt)
    return receipt


def status(host) -> dict:
    """Report observed mount, bytes and journal state."""
    result = {"schema": SCHEMA, "version": VERSION, "stage_root": STAGE_ROOT,
              "root_read_only": host.root_read_only(), "boot_id": host.boot_id(),
              "pid1_namespace": host.pid1_namespace(),
              "coverage": COVERAGE, "mounts": {}, "visible": {}}
    receipt = _read_receipt(host)
    result["receipt"] = receipt
    mounts = host.mounts()
    names = sorted(receipt["payloads"]) if receipt else []
    active = bool(receipt) and receipt.get("state") == "applied"
    for name in names:
        spec = _payload(name)
        try:
            result["visible"][name] = sha256(host.read(spec["target"], spec["size"] + 1))
        except (OSError, Refused):
            result["visible"][name] = None
            active = False
            continue
        if spec["target"] in mounts:
            entry = dict(mounts[spec["target"]])
            result["mounts"][name] = entry
            try:
                good = _owned(host, receipt["generation"], name, mounts)
            except Refused as error:
                good = False
                entry["problem"] = str(error)
            active = active and good
        else:
            result["mounts"][name] = None
            active = False
    pending = []
    if receipt:
        journal = STAGE_ROOT + "/" + receipt["generation"] + "/" + JOURNAL_NAME
        try:
            entries = os.listdir(host.path(journal))
        except FileNotFoundError:
            entries = []
        for item in sorted(entries):
            if not item.endswith(".intent"):
                continue
            name = item[:-len(".intent")]
            if name not in PAYLOADS or PAYLOADS[name]["target"] not in mounts:
                pending.append(item)
    result["pending_intents"] = pending
    result["state"] = receipt.get("state") if receipt else "absent"
    result["au_presentation_bound"] = bool(active and result["root_read_only"])
    result["requires_reconciliation"] = bool(pending) or bool(
        receipt is not None and receipt.get("state") == "applying")
    return result


def disable(host, generation=None) -> dict:
    """Unmount owned binds and verify stock is visible."""
    _need_root(host)
    receipt = _read_receipt(host)
    if not receipt:
        if host.mounts():
            raise Refused("mounts without receipt require reconciliation")
        return {"state": "absent"}
    if generation and receipt.get("generation") != generation:
        raise Refused("receipt generation mismatch")
    names = sorted(receipt["payloads"])
    receipt["state"] = "disabling"
    _write_receipt(host, receipt)
    for name in reversed(names):
        _unmount(host, receipt["generation"], name)
        _stock_ok(host, name, _payload(name)["target"])
    receipt["state"] = "disabled"
    receipt["disabled_at"] = _now()
    _write_receipt(host, receipt)
    return {"state": "disabled", "generation": receipt["generation"]}


def restore(host, generation=None) -> dict:
    """Disable, verify the versioned preimage and retain it."""
    disable(host, generation)
    receipt = _read_receipt(host)
    if not receipt:
        return {"state": "absent"}
    gen = receipt["generation"]
    for name in sorted(receipt["payloads"]):
        spec = _payload(name)
        preimage = STAGE_ROOT + "/" + gen + "/" + name + "/stock"
        if sha256(host.read(preimage, spec["size"] + 1)) != spec["stock"]:
            raise Refused("preimage drift: " + name)
        if sha256(host.read(spec["target"], spec["size"] + 1)) != spec["stock"]:
            raise Refused("visible stock mismatch after restore: " + name)
    receipt["state"] = "restored"
    receipt["restored_at"] = _now()
    _write_receipt(host, receipt)
    return {"state": "restored", "generation": gen,
            "preimage": "retained under %s/%s" % (STAGE_ROOT, gen)}


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--version", action="version", version=VERSION)
    parser.add_argument("--fixture-root", type=Path,
                        help="synthetic root; real device root otherwise")
    sub = parser.add_subparsers(dest="command", required=True)
    st = sub.add_parser("stage")
    st.add_argument("--source", default="/app/bin/AppSetup")
    st.add_argument("--payload", action="append", choices=sorted(PAYLOADS))
    st.add_argument("--allow-unqualified-launcher", action="store_true")
    ap = sub.add_parser("apply")
    ap.add_argument("--generation", required=True)
    sub.add_parser("status")
    for name in ("disable", "restore"):
        item = sub.add_parser(name)
        item.add_argument("--generation")
    args = parser.parse_args(argv)
    try:
        host = FixtureHost(args.fixture_root) if args.fixture_root else LiveHost()
        if args.command == "stage":
            result = stage(host, args.source, args.payload or ["appsetup"],
                           allow_launcher=args.allow_unqualified_launcher)
        elif args.command == "apply":
            result = apply(host, args.generation)
        elif args.command == "status":
            result = status(host)
        elif args.command == "disable":
            result = disable(host, args.generation)
        else:
            result = restore(host, args.generation)
    except (OSError, ValueError, Refused) as error:
        print(json.dumps({"status": "refused", "reason": str(error)}, sort_keys=True))
        return 2
    print(json.dumps(result, indent=2, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
