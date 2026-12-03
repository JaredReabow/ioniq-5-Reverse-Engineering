"""Host-side fake-root tests for the BusyBox-compatible AU unit installer."""

from __future__ import annotations

import hashlib
import os
from pathlib import Path
import subprocess
import tempfile
import unittest


HERE = Path(__file__).resolve().parent
SCRIPT = HERE / "install_ioniq_owner_au_region.sh"
SOURCE = HERE / "systemd" / "ioniq-owner-au-region.service"
UNIT_SHA = "0fb446df6a1b86729902e8455404a997ad52fb576ac0f3a536430910098ee554"
UNIT_REL = Path("etc/systemd/system/ioniq-owner-au-region.service")
WANTS_REL = Path("etc/systemd/system/multi-user.target.wants/ioniq-owner-au-region.service")
STATE_REL = Path("rw_data/owner-region-au/persist/v0.7.3-systemd")
PREVIOUS_UNIT_SHA = "c298929c710a19647caff08cad79b62160e66be12c8e588f7e3ef9ee777648cc"


class ShellInstallerTest(unittest.TestCase):
    def setUp(self) -> None:
        self.temp = tempfile.TemporaryDirectory()
        self.base = Path(self.temp.name)
        self.root = self.base / "root"
        self.root.mkdir()
        self.bin = self.base / "bin"
        self.bin.mkdir()
        stat_wrapper = self.bin / "stat"
        stat_wrapper.write_text(
            "#!/bin/sh\n"
            "if [ \"$1\" = -c ]; then\n"
            "  shift; fmt=$1; shift\n"
            "  if [ \"$(uname -s)\" = Darwin ]; then exec /usr/bin/stat -f %Lp \"$1\"; fi\n"
            "fi\n"
            "exec /usr/bin/stat \"$@\"\n"
        )
        stat_wrapper.chmod(0o755)
        self.env = os.environ.copy()
        self.env["PATH"] = f"{self.bin}:{self.env.get('PATH', '')}"

    def tearDown(self) -> None:
        self.temp.cleanup()

    @property
    def unit(self) -> Path:
        return self.root / UNIT_REL

    @property
    def wants(self) -> Path:
        return self.root / WANTS_REL

    @property
    def receipt(self) -> Path:
        return self.root / STATE_REL / "install.receipt"

    def run_tool(self, *args: str, expected: int = 0, env=None) -> subprocess.CompletedProcess[str]:
        result = subprocess.run(
            ["/bin/sh", str(SCRIPT), *args],
            check=False,
            text=True,
            capture_output=True,
            env=env or self.env,
        )
        self.assertEqual(result.returncode, expected, result.stdout + result.stderr)
        return result

    def install(self) -> subprocess.CompletedProcess[str]:
        return self.run_tool("install", "--root", str(self.root), "--source", str(SOURCE))

    def test_install_idempotent_restore_absence(self) -> None:
        self.assertEqual(hashlib.sha256(SOURCE.read_bytes()).hexdigest(), UNIT_SHA)
        self.assertIn("state=installed", self.install().stdout)
        self.assertEqual(hashlib.sha256(self.unit.read_bytes()).hexdigest(), UNIT_SHA)
        self.assertEqual(self.unit.stat().st_mode & 0o777, 0o644)
        self.assertEqual(self.wants.readlink().as_posix(), "../ioniq-owner-au-region.service")
        self.assertEqual((self.root / STATE_REL).stat().st_mode & 0o777, 0o700)
        self.assertEqual(self.receipt.stat().st_mode & 0o777, 0o600)
        self.assertIn("state=already-installed", self.install().stdout)
        self.run_tool("restore", "--root", str(self.root))
        self.assertFalse(self.unit.exists())
        self.assertFalse(self.wants.exists())
        self.assertIn("state=restored", self.receipt.read_text())

    def test_restore_exact_owned_preimage_and_mode(self) -> None:
        self.unit.parent.mkdir(parents=True)
        self.unit.write_bytes(SOURCE.read_bytes())
        self.unit.chmod(0o600)
        self.install()
        self.run_tool("restore", "--root", str(self.root))
        self.assertEqual(self.unit.read_bytes(), SOURCE.read_bytes())
        self.assertEqual(self.unit.stat().st_mode & 0o777, 0o600)
        self.assertFalse(self.wants.exists())

    def test_upgrade_from_previous_owned_unit_restores_it(self) -> None:
        previous = SOURCE.read_bytes().replace(
            b'ExecStartPre=/bin/sh -c \'printf "%%s  %%s\\n" "af745c9843c49e4727a41165a556447cf20c1911501bd7ccfcf2a56e0ac7cd44" "/rw_data/owner-region-au/persist/v0.7.3/region_au_readiness.sh" | sha256sum -c -\'\nExecStartPre=/bin/sh /rw_data/owner-region-au/persist/v0.7.3/region_au_readiness.sh 60\n',
            b"",
        )
        self.assertEqual(hashlib.sha256(previous).hexdigest(), PREVIOUS_UNIT_SHA)
        self.unit.parent.mkdir(parents=True)
        self.unit.write_bytes(previous)
        self.wants.parent.mkdir(parents=True)
        self.wants.symlink_to("../ioniq-owner-au-region.service")
        self.install()
        self.run_tool("restore", "--root", str(self.root))
        self.assertEqual(self.unit.read_bytes(), previous)

    def test_foreign_unit_and_link_are_refused(self) -> None:
        self.unit.parent.mkdir(parents=True)
        self.unit.write_text("foreign\n")
        result = self.run_tool("install", "--root", str(self.root), "--source", str(SOURCE), expected=78)
        self.assertIn("foreign-unit", result.stderr)
        self.assertEqual(self.unit.read_text(), "foreign\n")

        other = self.base / "other-root"
        other.mkdir()
        link = other / WANTS_REL
        link.parent.mkdir(parents=True)
        link.symlink_to("../foreign.service")
        result = subprocess.run(
            ["/bin/sh", str(SCRIPT), "install", "--root", str(other), "--source", str(SOURCE)],
            check=False,
            text=True,
            capture_output=True,
            env=self.env,
        )
        self.assertEqual(result.returncode, 78, result.stdout + result.stderr)
        self.assertIn("foreign-enablement", result.stderr)

    def test_failed_link_creation_rolls_back_partial_unit(self) -> None:
        marker = self.base / "ln-failed-once"
        ln_wrapper = self.bin / "ln"
        ln_wrapper.write_text(
            "#!/bin/sh\n"
            f"case \"$*\" in *multi-user.target.wants*) if [ ! -e '{marker}' ]; then : > '{marker}'; exit 1; fi ;; esac\n"
            "exec /bin/ln \"$@\"\n"
        )
        ln_wrapper.chmod(0o755)
        result = self.run_tool("install", "--root", str(self.root), "--source", str(SOURCE), expected=78)
        self.assertIn("rolling back incomplete install", result.stderr)
        self.assertFalse(self.unit.exists())
        self.assertFalse(self.wants.exists())
        self.assertIn("state=restored", self.receipt.read_text())

    def test_symlinked_parent_and_mutated_receipt_refuse(self) -> None:
        outside = self.base / "outside"
        outside.mkdir()
        (self.root / "etc").symlink_to(outside)
        result = self.run_tool("install", "--root", str(self.root), "--source", str(SOURCE), expected=78)
        self.assertIn("parent-symlink", result.stderr)

        self.root = self.base / "fresh-root"
        self.root.mkdir()
        self.install()
        self.receipt.write_text("version=99\n")
        result = self.run_tool("status", "--root", str(self.root), expected=78)
        self.assertIn("receipt-version", result.stderr)


if __name__ == "__main__":
    unittest.main()
