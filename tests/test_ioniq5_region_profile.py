"""Offline tests for the inactive region configuration contract."""
import importlib.util
import os
from pathlib import Path
import tempfile
import unittest

MODULE = Path(__file__).resolve().parents[1] / 'tools/uk_fw/ioniq5_region_profile.py'
spec = importlib.util.spec_from_file_location('region_profile', MODULE)
region = importlib.util.module_from_spec(spec)
spec.loader.exec_module(region)


class RegionProfileTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.path = Path(self.tmp.name)

    def tearDown(self):
        self.tmp.cleanup()

    def test_default_prepare_and_idempotence(self):
        one = region.ioniq5_region_profile_prepare(self.path)
        before = (self.path / 'config.json').read_bytes()
        two = region.ioniq5_region_profile_prepare(self.path)
        self.assertEqual(before, (self.path / 'config.json').read_bytes())
        self.assertEqual(one, two)
        self.assertTrue(one['status']['config_valid'])
        self.assertFalse(one['descriptor']['installable'])

    def test_mappings_are_observations_not_activation(self):
        for name, observed in [('factory', None), ('EU', 5), ('AU', 12)]:
            plan = region.ioniq5_region_profile_plan(name)
            self.assertEqual(plan['esinit_country_observation'], observed)
            self.assertFalse(plan['activation_available'])
        for value in ({**region.DEFAULT, 'enabled': True}, {**region.DEFAULT, 'region': 'AU'},
                      {**region.DEFAULT, 'region': 'EU'}, {**region.DEFAULT, 'region': '12'},
                      {**region.DEFAULT, 'unexpected': 1}, {**region.DEFAULT, 'enabled': 0}):
            with self.assertRaises(ValueError): region.ioniq5_region_profile_set(self.path, value)
        self.assertFalse((self.path / 'config.json').exists())

    def test_missing_malformed_duplicate_and_symlink_fallback(self):
        self.assertFalse(region.ioniq5_region_profile_status(self.path)['config_valid'])
        p = self.path / 'config.json'
        for text in ['{}', '{"schema":"x","schema":"x"}', 'x', 'x' * 513]:
            p.write_text(text)
            self.assertFalse(region.ioniq5_region_profile_status(self.path)['config_valid'])
        p.unlink(); p.symlink_to('/dev/null')
        self.assertFalse(region.ioniq5_region_profile_status(self.path)['config_valid'])
        with self.assertRaises(ValueError): region.ioniq5_region_profile_set(self.path, region.DEFAULT)

    def test_unsafe_directory_and_file_are_rejected(self):
        os.chmod(self.path, 0o777)
        with self.assertRaises(ValueError): region.ioniq5_region_profile_set(self.path, region.DEFAULT)
        os.chmod(self.path, 0o700)
        p = self.path / 'config.json'; p.write_text('{}'); os.chmod(p, 0o666)
        with self.assertRaises(ValueError): region.ioniq5_region_profile_set(self.path, region.DEFAULT)

    def test_prepare_preserves_invalid_existing_data(self):
        p = self.path / 'config.json'
        p.write_bytes(b'owner data')
        with self.assertRaises(ValueError):
            region.ioniq5_region_profile_prepare(self.path)
        self.assertEqual(p.read_bytes(), b'owner data')

    def test_no_startup_fragment_or_vehicle_actions(self):
        descriptor = region.ioniq5_region_profile_descriptor()
        self.assertIsNone(descriptor['startup_fragment'])
        self.assertEqual(descriptor['coverage']['raw_micom'], 'untouched')
        self.assertFalse(region.ioniq5_region_profile_plan('AU')['writes_to_vehicle'])


if __name__ == '__main__': unittest.main()
