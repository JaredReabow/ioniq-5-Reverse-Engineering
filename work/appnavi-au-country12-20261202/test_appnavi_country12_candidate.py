"""Focused tests for the AppNavi country-12 candidate builder."""

from __future__ import annotations

import hashlib
import os
from pathlib import Path
import tempfile
import unittest

import appnavi_country12_candidate as candidate


class AppNaviCountry12CandidateTests(unittest.TestCase):
    """Exercise exact admission, patching and atomic publication behavior."""

    def test_small_admitted_fixture_changes_only_the_function_entry(self) -> None:
        source = b"prefix" + candidate.PATCH_PREIMAGE + b"suffix"
        patched = candidate._appnavi_country12_patch_admitted(
            source,
            source_size=len(source),
            source_sha256=hashlib.sha256(source).hexdigest(),
            patch_offset=6,
            preimage=candidate.PATCH_PREIMAGE,
            postimage=candidate.PATCH_POSTIMAGE,
        )
        self.assertEqual(patched[:6], source[:6])
        self.assertEqual(patched[6:12], candidate.PATCH_POSTIMAGE)
        self.assertEqual(patched[12:], source[12:])

    def test_hash_size_preimage_and_patch_shape_refusals(self) -> None:
        source = b"AA" + candidate.PATCH_PREIMAGE + b"BB"
        policy = dict(
            source_size=len(source),
            source_sha256=hashlib.sha256(source).hexdigest(),
            patch_offset=2,
            preimage=candidate.PATCH_PREIMAGE,
            postimage=candidate.PATCH_POSTIMAGE,
        )
        with self.assertRaisesRegex(candidate.AppNaviCountry12Refused, "size mismatch"):
            candidate._appnavi_country12_patch_admitted(source, **{**policy, "source_size": 1})
        with self.assertRaisesRegex(candidate.AppNaviCountry12Refused, "hash mismatch"):
            candidate._appnavi_country12_patch_admitted(source, **{**policy, "source_sha256": "0" * 64})
        with self.assertRaisesRegex(candidate.AppNaviCountry12Refused, "preimage mismatch"):
            candidate._appnavi_country12_patch_admitted(source, **{**policy, "patch_offset": 1})
        with self.assertRaisesRegex(candidate.AppNaviCountry12Refused, "same-length"):
            candidate._appnavi_country12_patch_admitted(source, **{**policy, "postimage": b"x"})

    def test_publish_is_exclusive_and_executable(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "AppNavi-AU"
            candidate._appnavi_country12_publish(output, b"candidate")
            self.assertEqual(output.read_bytes(), b"candidate")
            self.assertEqual(output.stat().st_mode & 0o777, 0o755)
            with self.assertRaisesRegex(candidate.AppNaviCountry12Refused, "exists"):
                candidate._appnavi_country12_publish(output, b"replacement")
            self.assertEqual(output.read_bytes(), b"candidate")

    def test_publish_refuses_symlink_destination(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            target = root / "target"
            target.write_bytes(b"stock")
            output = root / "AppNavi-AU"
            output.symlink_to(target)
            with self.assertRaisesRegex(candidate.AppNaviCountry12Refused, "exists"):
                candidate._appnavi_country12_publish(output, b"candidate")
            self.assertEqual(target.read_bytes(), b"stock")

    def test_instruction_bytes_encode_country_12_return(self) -> None:
        self.assertEqual(candidate.PATCH_POSTIMAGE, bytes.fromhex("b8 0c 00 00 00 c3"))
        self.assertEqual(len(candidate.PATCH_POSTIMAGE), len(candidate.PATCH_PREIMAGE))
        self.assertEqual(
            candidate.POSTIMAGE_SHA256,
            "504e7bdd20a6f7c89d3821f089762bf3f2e10e98c80611d646cb8bf522fa90cf",
        )

    def test_exact_identity_selects_one_distinct_profile(self) -> None:
        eu = candidate._appnavi_country12_profile_for_identity(
            candidate.PROFILE_EU.source_size, candidate.PROFILE_EU.source_sha256
        )
        au = candidate._appnavi_country12_profile_for_identity(
            candidate.PROFILE_AU.source_size, candidate.PROFILE_AU.source_sha256
        )
        self.assertEqual(eu, candidate.PROFILE_EU)
        self.assertEqual(au, candidate.PROFILE_AU)
        self.assertEqual(eu.patch_offset, 0x2BEB570)
        self.assertEqual(au.patch_offset, 0x2BEFBF0)
        self.assertEqual(
            au.postimage_sha256,
            "7585c9bb092c2626a0af1fc3d4103876155829f7fcb3a8d2883b4ba4bf015181",
        )

    def test_profile_selection_refuses_mismatched_size_hash_and_request(self) -> None:
        with self.assertRaisesRegex(candidate.AppNaviCountry12Refused, "no pinned"):
            candidate._appnavi_country12_profile_for_identity(
                candidate.PROFILE_EU.source_size + 1,
                candidate.PROFILE_EU.source_sha256,
            )
        with self.assertRaisesRegex(candidate.AppNaviCountry12Refused, "no pinned"):
            candidate._appnavi_country12_profile_for_identity(
                candidate.PROFILE_AU.source_size,
                candidate.PROFILE_EU.source_sha256,
            )
        source = b"XX" + candidate.PATCH_PREIMAGE + b"YY"
        with self.assertRaisesRegex(candidate.AppNaviCountry12Refused, "no pinned"):
            candidate.appnavi_country12_patch(source, candidate.PROFILE_AU)
        with self.assertRaisesRegex(candidate.AppNaviCountry12Refused, "unknown profile"):
            candidate._appnavi_country12_profile_named("other")

    def _assert_retained_source(self, env_name: str, profile: object) -> None:
        source_path = os.environ.get(env_name)
        if not source_path:
            self.skipTest(f"{env_name} is not set")
        data = Path(source_path).read_bytes()
        self.assertEqual(candidate.appnavi_country12_select_profile(data), profile)
        postimage = candidate.appnavi_country12_patch(data)
        self.assertEqual(
            candidate.appnavi_country12_digest(postimage),
            profile.postimage_sha256,
        )

    def test_retained_exact_eu_source_builds_pinned_postimage(self) -> None:
        self._assert_retained_source("APPNAVI_TEST_EU_SOURCE", candidate.PROFILE_EU)

    def test_retained_exact_au_source_builds_pinned_postimage(self) -> None:
        self._assert_retained_source("APPNAVI_TEST_AU_SOURCE", candidate.PROFILE_AU)

    def test_opposite_profile_refused_before_publication(self) -> None:
        eu_source = os.environ.get("APPNAVI_TEST_EU_SOURCE")
        au_source = os.environ.get("APPNAVI_TEST_AU_SOURCE")
        if not eu_source or not au_source:
            self.skipTest("retained EU and AU sources are not both set")
        with tempfile.TemporaryDirectory() as directory:
            eu_destination = Path(directory) / "eu-as-au"
            with self.assertRaisesRegex(candidate.AppNaviCountry12Refused, "requested"):
                candidate.appnavi_country12_prepare(
                    Path(eu_source), eu_destination, candidate.PROFILE_AU
                )
            self.assertFalse(eu_destination.exists())
            au_destination = Path(directory) / "au-as-eu"
            with self.assertRaisesRegex(candidate.AppNaviCountry12Refused, "requested"):
                candidate.appnavi_country12_prepare(
                    Path(au_source), au_destination, candidate.PROFILE_EU
                )
            self.assertFalse(au_destination.exists())

    def test_cross_file_pins_match_and_all_hashes_are_distinct(self) -> None:
        root = Path(__file__).parent
        target_builder = (root / "appnavi_country12_target_build.sh").read_text()
        deploy = (root / "appnavi_country12_deploy.sh").read_text()
        profiles = (candidate.PROFILE_EU, candidate.PROFILE_AU)
        hashes = []
        for profile in profiles:
            hashes.extend((profile.source_sha256, profile.postimage_sha256))
            for text in (target_builder, deploy):
                self.assertIn(profile.source_sha256, text)
                self.assertIn(profile.postimage_sha256, text)
                self.assertIn(str(profile.source_size), text)
            self.assertIn(f"OFFSET={profile.patch_offset}", target_builder)
        self.assertEqual(len(hashes), len(set(hashes)))

    def test_synthetic_source_read_and_prepare_refusals_publish_nothing(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            pinned_size_source = root / "pinned-size-wrong-hash"
            with pinned_size_source.open("wb") as handle:
                handle.truncate(candidate.PROFILE_EU.source_size)
            self.assertEqual(
                len(candidate._appnavi_country12_read_source(pinned_size_source)),
                candidate.PROFILE_EU.source_size,
            )
            destination = root / "candidate"
            with self.assertRaisesRegex(candidate.AppNaviCountry12Refused, "no pinned"):
                candidate.appnavi_country12_prepare(pinned_size_source, destination)
            self.assertFalse(destination.exists())
            self.assertEqual(list(root.glob(f".{destination.name}.*")), [])

            unpinned_source = root / "unpinned"
            unpinned_source.write_bytes(b"not a pinned image")
            with self.assertRaisesRegex(candidate.AppNaviCountry12Refused, "pinned"):
                candidate.appnavi_country12_prepare(unpinned_source, destination)
            self.assertFalse(destination.exists())

            symlink_source = root / "symlink-source"
            symlink_source.symlink_to(pinned_size_source)
            with self.assertRaisesRegex(candidate.AppNaviCountry12Refused, "symlink"):
                candidate.appnavi_country12_prepare(symlink_source, destination)
            self.assertFalse(destination.exists())
            self.assertEqual(list(root.glob(f".{destination.name}.*")), [])


if __name__ == "__main__":
    unittest.main()
