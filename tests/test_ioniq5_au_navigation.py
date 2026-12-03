"""Offline AU preparation tests; no proprietary payloads or device connections."""
import importlib.util
import io
from pathlib import Path
import tarfile
import tempfile
import unittest
import zipfile
import zlib

_spec = importlib.util.spec_from_file_location("au_navigation", Path(__file__).resolve().parents[1] / "tools/uk_fw/ioniq5_au_navigation.py")
au = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(au)


class AUNavigationTests(unittest.TestCase):
    """Exercise malformed content and integrity failures, not conversion claims."""
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)

    def manifest(self, payload=b"test", row=None):
        """Create a synthetic updater manifest with the signed-CRC convention."""
        (self.root / "payload").write_bytes(payload)
        crc = zlib.crc32(payload)
        signed = crc if crc < 2**31 else crc - 2**32
        row = row or f"PKG|payload|1|{signed}|{len(payload)}|1"
        path = self.root / "PKG.ver"
        path.write_text("+|1|NE_E.AUS.S5W_L.test|HM|PKG|1227|1\n" + row + "\n")
        return path

    def test_complete_package_does_not_claim_compatibility(self):
        self.manifest()
        result = au.ioniq5_au_navigation_inspect(self.root)
        self.assertTrue(result["all_payloads_verified"])
        self.assertFalse(result["navigation_operation_proven"])
        self.assertFalse(result["cross_region_install_approved"])

    def test_corrupt_payload_fails(self):
        self.manifest()
        (self.root / "payload").write_bytes(b"bad")
        self.assertFalse(au.ioniq5_au_navigation_inspect(self.root)["all_payloads_verified"])

    def test_signed_crc(self):
        path = self.manifest(b"123456789")
        self.assertEqual(au.ioniq5_au_navigation_manifest(path)["records"][0]["crc32"], 0xCBF43926)

    def test_traversal_refused(self):
        for value in ["../escape", "/absolute", "A/../../x", "C:\\x", "a//b"]:
            with self.subTest(value=value), self.assertRaises(ValueError):
                au.ioniq5_au_navigation_relative(value)

    def test_wrong_package_refused(self):
        with self.assertRaises(ValueError):
            au.ioniq5_au_navigation_manifest(self.manifest(row="OTHER|payload|1|0|0|1"))

    def test_malformed_row_refused(self):
        with self.assertRaises(ValueError):
            au.ioniq5_au_navigation_manifest(self.manifest(row="bad"))

    def test_duplicate_payload_refused(self):
        path = self.manifest()
        with path.open("a") as out:
            out.write(path.read_text().splitlines()[1] + "\n")
        with self.assertRaises(ValueError):
            au.ioniq5_au_navigation_manifest(path)

    def test_external_symlink_refused(self):
        self.manifest()
        (self.root / "payload").unlink()
        (self.root / "payload").symlink_to("/etc/hosts")
        with self.assertRaises(ValueError):
            au.ioniq5_au_navigation_inspect(self.root)

    def test_map_preserves_case_and_limits(self):
        path = self.root / "map.zip"
        with zipfile.ZipFile(path, "w") as out:
            out.writestr("DATA/NATION/AUS/MAP/MAPVERSION.bin", b"map")
        result = au.ioniq5_au_navigation_map(path)
        self.assertEqual(result["nation_roots"], ["DATA/NATION/AUS"])
        self.assertEqual(result["files"], 1)
        self.assertFalse(result["member_crc_verified"])

    def test_map_traversal_refused(self):
        path = self.root / "map.zip"
        with zipfile.ZipFile(path, "w") as out:
            out.writestr("../map", b"map")
        with self.assertRaises(ValueError):
            au.ioniq5_au_navigation_map(path)

    def test_tar_member_hash(self):
        path = self.root / "appnavi.tar"
        with tarfile.open(path, "w") as out:
            info = tarfile.TarInfo("Bin/AppNavi")
            info.size = 3
            out.addfile(info, io.BytesIO(b"app"))
        self.assertEqual(au.ioniq5_au_navigation_tar(path)["regular_files"], 1)

    def test_tar_traversal_refused(self):
        path = self.root / "appnavi.tar"
        with tarfile.open(path, "w") as out:
            info = tarfile.TarInfo("../escape")
            info.size = 0
            out.addfile(info, io.BytesIO())
        with self.assertRaises(ValueError):
            au.ioniq5_au_navigation_tar(path)


if __name__ == "__main__":
    unittest.main()
