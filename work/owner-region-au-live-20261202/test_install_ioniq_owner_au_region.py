"""Focused tests for the AU pre-AppSetup systemd unit transaction."""

from __future__ import annotations

import contextlib
import hashlib
import io
from pathlib import Path
import tempfile
import unittest

import install_ioniq_owner_au_region as installer


HERE = Path(__file__).resolve().parent
SOURCE = HERE / "systemd" / "ioniq-owner-au-region.service"


class OwnerAuRegionUnitTest(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory()
        self.root = Path(self.temp.name) / "root"
        (self.root / "etc/systemd/system/multi-user.target.wants").mkdir(
            parents=True
        )
        (self.root / "rw_data").mkdir()

    def tearDown(self) -> None:
        self.temp.cleanup()

    @property
    def unit(self) -> Path:
        return self.root / installer.UNIT_REL

    @property
    def wants(self) -> Path:
        return self.root / installer.WANTS_REL

    @property
    def receipt(self) -> Path:
        return self.root / installer.RECEIPT_REL

    def test_unit_identity_and_ordering_contract(self) -> None:
        data = SOURCE.read_bytes()
        text = data.decode("ascii")
        self.assertEqual(len(data), installer.UNIT_SIZE)
        self.assertEqual(hashlib.sha256(data).hexdigest(), installer.UNIT_SHA)
        self.assertIn("Type=oneshot", text)
        self.assertIn("RemainAfterExit=yes", text)
        self.assertIn("Before=ApplicationLauncher.service", text)
        self.assertIn(
            "Requires=ioniq-owner-ethernet.service "
            "ioniq-owner-auth.service ioniq-owner-web.service",
            text,
        )
        self.assertIn("After=ioniq-owner-auth.service", text)
        self.assertIn(
            "af745c9843c49e4727a41165a556447cf20c1911501bd7ccfcf2a56e0ac7cd44",
            text,
        )
        self.assertIn(
            "8f04cd04a8d515edba46e358d29ca7b0bf4a1ec94e59a1cb0695fed0acb1f216",
            text,
        )
        self.assertIn("region_au_readiness.sh 60", text)
        self.assertEqual(text.count("ExecStartPre="), 3)
        self.assertIn('printf "%%s  %%s\\n"', text)
        self.assertNotIn('printf "%s  %s\\n"', text)
        self.assertEqual(text.count("ExecStart="), 1)
        self.assertNotIn("--reload-appsetup", text)
        self.assertIn("WantedBy=multi-user.target", text)

    def test_absent_install_is_idempotent_and_restores_absence(self) -> None:
        installer.install(self.root, SOURCE)
        self.assertEqual(hashlib.sha256(self.unit.read_bytes()).hexdigest(), installer.UNIT_SHA)
        self.assertEqual(self.unit.stat().st_mode & 0o777, 0o644)
        self.assertTrue(self.wants.is_symlink())
        self.assertEqual(self.wants.readlink().as_posix(), installer.WANTS_TARGET)
        self.assertIn("state=installed", self.receipt.read_text())

        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            installer.install(self.root, SOURCE)
        self.assertIn("state=already-installed", out.getvalue())

        installer.restore(self.root)
        self.assertFalse(self.unit.exists())
        self.assertFalse(self.wants.exists())
        self.assertIn("state=restored", self.receipt.read_text())

    def test_existing_owned_unit_and_enablement_are_preserved(self) -> None:
        self.unit.parent.mkdir(parents=True, exist_ok=True)
        self.unit.write_bytes(SOURCE.read_bytes())
        self.unit.chmod(0o600)
        self.wants.symlink_to(installer.WANTS_TARGET)
        installer.install(self.root, SOURCE)
        installer.restore(self.root)
        self.assertEqual(self.unit.read_bytes(), SOURCE.read_bytes())
        self.assertEqual(self.unit.stat().st_mode & 0o777, 0o600)
        self.assertTrue(self.wants.is_symlink())

    def test_previous_owned_unit_upgrades_and_restores_exactly(self) -> None:
        previous = SOURCE.read_bytes().replace(
            b'ExecStartPre=/bin/sh -c \'printf "%%s  %%s\\n" "af745c9843c49e4727a41165a556447cf20c1911501bd7ccfcf2a56e0ac7cd44" "/rw_data/owner-region-au/persist/v0.7.3/region_au_readiness.sh" | sha256sum -c -\'\nExecStartPre=/bin/sh /rw_data/owner-region-au/persist/v0.7.3/region_au_readiness.sh 60\n',
            b"",
        )
        self.assertEqual(hashlib.sha256(previous).hexdigest(), installer.PREVIOUS_UNIT_SHA)
        self.unit.parent.mkdir(parents=True, exist_ok=True)
        self.unit.write_bytes(previous)
        self.wants.symlink_to(installer.WANTS_TARGET)
        installer.install(self.root, SOURCE)
        self.assertEqual(hashlib.sha256(self.unit.read_bytes()).hexdigest(), installer.UNIT_SHA)
        installer.restore(self.root)
        self.assertEqual(self.unit.read_bytes(), previous)

    def test_foreign_unit_is_refused_without_enablement(self) -> None:
        self.unit.parent.mkdir(parents=True, exist_ok=True)
        self.unit.write_text("foreign\n")
        with self.assertRaises(installer.Refusal):
            installer.install(self.root, SOURCE)
        self.assertFalse(self.wants.exists())
        self.assertEqual(self.unit.read_text(), "foreign\n")

    def test_foreign_enablement_is_refused(self) -> None:
        self.wants.symlink_to("../foreign.service")
        with self.assertRaises(installer.Refusal):
            installer.install(self.root, SOURCE)
        self.assertFalse(self.unit.exists())
        self.assertEqual(self.wants.readlink().as_posix(), "../foreign.service")

    def test_wrong_source_and_source_symlink_are_refused(self) -> None:
        wrong = Path(self.temp.name) / "wrong.service"
        wrong.write_text("wrong\n")
        with self.assertRaises(installer.Refusal):
            installer.install(self.root, wrong)
        link = Path(self.temp.name) / "source-link.service"
        link.symlink_to(SOURCE)
        with self.assertRaises(installer.Refusal):
            installer.install(self.root, link)

    def test_symlinked_parent_is_refused(self) -> None:
        target = Path(self.temp.name) / "outside"
        target.mkdir()
        (self.root / "etc/systemd").rename(self.root / "etc/systemd.real")
        (self.root / "etc/systemd").symlink_to(target)
        with self.assertRaises(installer.Refusal):
            installer.install(self.root, SOURCE)

    def test_installed_target_drift_is_refused(self) -> None:
        installer.install(self.root, SOURCE)
        self.unit.write_text("drift\n")
        with self.assertRaises(installer.Refusal):
            installer.install(self.root, SOURCE)
        with self.assertRaises(installer.Refusal):
            installer.restore(self.root)

    def test_receipt_drift_is_refused(self) -> None:
        installer.install(self.root, SOURCE)
        self.receipt.write_text("version=9\nstate=installed\n")
        with self.assertRaises(installer.Refusal):
            installer.install(self.root, SOURCE)
        with self.assertRaises(installer.Refusal):
            installer.restore(self.root)

    def test_status_reports_absent_then_exact_target(self) -> None:
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            installer.status(self.root)
        self.assertEqual(out.getvalue(), "state=absent\n")
        installer.install(self.root, SOURCE)
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            installer.status(self.root)
        self.assertIn(f"target={installer.UNIT_SHA}", out.getvalue())


if __name__ == "__main__":
    unittest.main()
