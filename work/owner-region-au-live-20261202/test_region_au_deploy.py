#!/usr/bin/env python3
"""Synthetic transaction tests; no device or mount is touched."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
import importlib.util

import region_au_deploy as deploy

HERE = Path(__file__).resolve().parent
SHARED_STOCK = (HERE.parent.parent / "work" / "live-preinstall-20261114"
                / "rollback" / "app" / "bin" / "AppSetup")
CANDIDATE_TOOL = (HERE.parent.parent / "tools" / "uk_fw" / "owner_region"
                  / "appsetup_candidate.py")


def load_candidate_tool():
    spec = importlib.util.spec_from_file_location("appsetup_candidate", CANDIDATE_TOOL)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class RegionDeployTest(unittest.TestCase):
    def setUp(self):
        if not SHARED_STOCK.is_file():
            self.skipTest("retained AppSetup stock is unavailable")
        self.root = Path(tempfile.mkdtemp(prefix="au-region-test-"))
        (self.root / "app/bin").mkdir(parents=True)
        (self.root / "rw_data").mkdir()
        self.stock = self.root / "app/bin/AppSetup"
        shutil.copy2(SHARED_STOCK, self.stock)
        os.chmod(self.stock, 0o755)
        self.host = deploy.FixtureHost(self.root)

    def tearDown(self):
        shutil.rmtree(self.root, ignore_errors=True)

    def _stage(self, names=("appsetup",), **kwargs):
        return deploy.stage(self.host, "/app/bin/AppSetup", list(names), **kwargs)

    def test_apply_status_disable_restore(self):
        manifest = self._stage()
        deploy.apply(self.host, manifest["generation"])
        report = deploy.status(self.host)
        self.assertTrue(report["au_presentation_bound"])
        self.assertEqual(report["visible"]["appsetup"], deploy.APPSETUP_PATCHED)
        self.assertTrue(report["mounts"]["appsetup"]["ro"])
        self.assertEqual(deploy.disable(self.host)["state"], "disabled")
        self.assertEqual(deploy.sha256(self.stock.read_bytes()), deploy.APPSETUP_STOCK)
        self.assertFalse(deploy.status(self.host)["au_presentation_bound"])

    def test_restore_keeps_versioned_preimage(self):
        manifest = self._stage()
        deploy.apply(self.host, manifest["generation"])
        result = deploy.restore(self.host)
        self.assertEqual(result["state"], "restored")
        self.assertFalse(self.host.mounts())
        preimage = (self.root / "rw_data/owner-region-au" / manifest["generation"]
                    / "appsetup/stock")
        self.assertEqual(deploy.sha256(preimage.read_bytes()), deploy.APPSETUP_STOCK)
        self.assertEqual(deploy.sha256(self.stock.read_bytes()), deploy.APPSETUP_STOCK)

    def test_wrong_stock_hash_refused(self):
        data = bytearray(self.stock.read_bytes())
        data[0x100] ^= 0xFF
        self.stock.write_bytes(bytes(data))
        with self.assertRaises(deploy.Refused):
            self._stage()
        self.assertFalse((self.root / "rw_data/owner-region-au/receipt.json").exists())

    def test_symlink_target_refused(self):
        other = self.root / "elsewhere"
        shutil.copy2(self.stock, other)
        self.stock.unlink()
        self.stock.symlink_to(other)
        with self.assertRaises(deploy.Refused):
            self._stage()
        self.assertFalse(self.host.mounts())

    def test_symlink_stage_root_refused(self):
        target = self.root / "other-stage"
        target.mkdir()
        (self.root / "rw_data/owner-region-au").symlink_to(target)
        with self.assertRaises(deploy.Refused):
            self._stage()

    def test_candidate_drift_refused(self):
        manifest = self._stage()
        patched = (self.root / "rw_data/owner-region-au" / manifest["generation"]
                   / "appsetup/patched")
        patched.write_bytes(patched.read_bytes() + b"drift")
        with self.assertRaises(deploy.Refused):
            deploy.apply(self.host, manifest["generation"])
        self.assertFalse(self.host.mounts())

    def test_foreign_mount_refused(self):
        manifest = self._stage()
        self.host.mount_table["/app/bin/AppSetup"] = {
            "id": "99", "source": "/rw_data/foreign", "ro": True}
        with self.assertRaises(deploy.Refused):
            deploy.apply(self.host, manifest["generation"])
        self.assertEqual(self.host.mount_table["/app/bin/AppSetup"]["id"], "99")

    def test_root_must_be_read_only(self):
        self.host.root_ro = False
        with self.assertRaises(deploy.Refused):
            self._stage()
        self.host.root_ro = True
        manifest = self._stage()
        self.host.root_ro = False
        with self.assertRaises(deploy.Refused):
            deploy.apply(self.host, manifest["generation"])

    def test_boot_change_refused(self):
        manifest = self._stage()
        self.host.boot = "fixture-boot-2"
        with self.assertRaises(deploy.Refused):
            deploy.apply(self.host, manifest["generation"])

    def test_interruption_after_mount_reentry(self):
        manifest = self._stage()

        def stop(source, target):
            raise deploy.Crash("synthetic crash after bind")

        self.host.on_bind = stop
        with self.assertRaises(deploy.Crash):
            deploy.apply(self.host, manifest["generation"])
        self.assertIn("/app/bin/AppSetup", self.host.mounts())
        report = deploy.status(self.host)
        self.assertTrue(report["requires_reconciliation"])
        deploy.apply(self.host, manifest["generation"])
        report = deploy.status(self.host)
        self.assertTrue(report["au_presentation_bound"])
        self.assertFalse(report["requires_reconciliation"])

    def test_interruption_before_mount_reentry(self):
        manifest = self._stage()
        self.host.fail_before_bind = True
        with self.assertRaises(deploy.Crash):
            deploy.apply(self.host, manifest["generation"])
        self.assertFalse(self.host.mounts())
        report = deploy.status(self.host)
        self.assertTrue(report["requires_reconciliation"])
        deploy.apply(self.host, manifest["generation"])
        self.assertTrue(deploy.status(self.host)["au_presentation_bound"])

    def test_launcher_payload_is_gated(self):
        with self.assertRaises(deploy.Refused):
            self._stage(("appsetup", "applauncher"))

    def test_apply_is_idempotent(self):
        manifest = self._stage()
        first = deploy.apply(self.host, manifest["generation"])
        second = deploy.apply(self.host, manifest["generation"])
        self.assertEqual(first["state"], second["state"])
        self.assertEqual(len(self.host.mounts()), 1)

    def test_current_and_startup_candidates_are_exact(self):
        stock = SHARED_STOCK.read_bytes()
        current = deploy.appsetup_notification_patch(stock)
        candidate = deploy.appsetup_patch(stock)
        tool_candidate = load_candidate_tool().owner_region_appsetup_patch(stock)
        self.assertEqual(deploy.sha256(current), deploy.APPSETUP_CURRENT)
        self.assertEqual(deploy.sha256(candidate), deploy.APPSETUP_PATCHED)
        self.assertEqual(tool_candidate, candidate)
        self.assertEqual(len(candidate), deploy.APPSETUP_SIZE)
        self.assertEqual(candidate[0x2D6EFC:0x2D6F01].hex(), "535f6a0c58")

    def test_startup_patch_disassembles_as_register_preserving_override(self):
        llvm_mc = shutil.which("llvm-mc")
        if llvm_mc is None:
            fallback = Path("/opt/homebrew/opt/llvm/bin/llvm-mc")
            llvm_mc = str(fallback) if fallback.is_file() else None
        if not llvm_mc:
            self.skipTest("llvm-mc unavailable")
        candidate = deploy.appsetup_patch(SHARED_STOCK.read_bytes())
        raw = " ".join("0x%02x" % byte
                       for byte in candidate[0x2D6EF7:0x2D6F08])
        result = subprocess.run(
            [llvm_mc, "--disassemble", "--triple=x86_64"],
            input=raw + "\n", text=True, stdout=subprocess.PIPE,
            stderr=subprocess.PIPE, check=True)
        self.assertIn("pushq\t%rbx", result.stdout)
        self.assertIn("popq\t%rdi", result.stdout)
        self.assertIn("pushq\t$12", result.stdout)
        self.assertIn("popq\t%rax", result.stdout)
        self.assertIn("movl\t%eax, 152(%r15)", result.stdout)


if __name__ == "__main__":
    unittest.main()
