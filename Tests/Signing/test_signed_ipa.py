import importlib.util
from datetime import datetime, timedelta, timezone
from pathlib import Path
import plistlib
import struct
import unittest

spec = importlib.util.spec_from_file_location('signing_check', Path(__file__).resolve().parents[2] / 'scripts/verify-signed-ipa.py')
check = importlib.util.module_from_spec(spec)
spec.loader.exec_module(check)


def der(tag, value):
    length = len(value)
    encoded = bytes([length]) if length < 128 else bytes([0x82]) + length.to_bytes(2, 'big')
    return bytes([tag]) + encoded + value


class SigningChecks(unittest.TestCase):
    def setUp(self):
        self.group = 'group.test.registered'
        self.now = datetime(2026, 11, 28, tzinfo=timezone.utc)
        self.info = {'CFBundleIdentifier': 'org.test.beta', 'OCRAppGroupIdentifier': self.group}
        self.ent = {'application-identifier': 'TESTTEAM01.org.test.beta',
                    'com.apple.developer.team-identifier': 'TESTTEAM01',
                    'com.apple.security.application-groups': [self.group]}
        self.profile = {'Entitlements': dict(self.ent), 'TeamIdentifier': ['TESTTEAM01'],
                        'ApplicationIdentifierPrefix': ['TESTTEAM01'],
                        'ExpirationDate': self.now + timedelta(days=6),
                        'ProvisionedDevices': ['fixture-device'], 'DeveloperCertificates': [b'fixture-cert']}

    def validate(self):
        return check.validate_bundle(self.info, self.ent, self.profile, self.group, self.now)

    def test_matching_structures(self):
        self.assertEqual(self.validate(), 'TESTTEAM01')

    def test_stripped_signed_group_is_rejected(self):
        del self.ent['com.apple.security.application-groups']
        with self.assertRaisesRegex(check.VerificationError, 'executable entitlements'):
            self.validate()

    def test_profile_without_group_is_rejected(self):
        self.profile['Entitlements']['com.apple.security.application-groups'] = []
        with self.assertRaisesRegex(check.VerificationError, 'profile does not grant'):
            self.validate()

    def test_signer_rewritten_info_mismatch_is_rejected(self):
        self.info['OCRAppGroupIdentifier'] = self.group + '.OTHERTEAM'
        with self.assertRaisesRegex(check.VerificationError, 'Info.plist group differs'):
            self.validate()

    def test_opt_in_team_suffix_mapping(self):
        actual = self.group + '.TESTTEAM01'
        self.info['OCRResolveProvisionedGroup'] = True
        self.ent['com.apple.security.application-groups'] = [actual]
        self.profile['Entitlements']['com.apple.security.application-groups'] = [actual]
        self.assertEqual(check.validate_bundle(self.info, self.ent, self.profile, actual, self.now), 'TESTTEAM01')
        self.info['OCRResolveProvisionedGroup'] = False
        with self.assertRaises(check.VerificationError):
            check.validate_bundle(self.info, self.ent, self.profile, actual, self.now)

    def test_expiration_and_team_mismatch(self):
        self.profile['ExpirationDate'] = self.now - timedelta(seconds=1)
        with self.assertRaisesRegex(check.VerificationError, 'expired'):
            self.validate()
        self.profile['ExpirationDate'] = self.now + timedelta(days=1)
        self.profile['TeamIdentifier'] = ['OTHERTEAM']
        with self.assertRaisesRegex(check.VerificationError, 'Team ID mismatch'):
            self.validate()

    def test_unsigned_macho_is_rejected(self):
        header = struct.pack('<8I', 0xFEEDFACF, 0x100000C, 0, 2, 0, 0, 0, 0)
        with self.assertRaisesRegex(check.VerificationError, 'UNSIGNED'):
            check.macho_entitlements(header)

    def test_xml_signed_entitlements_slot_is_read(self):
        xml = plistlib.dumps(self.ent)
        blob = struct.pack('>II', 0xFADE7171, len(xml) + 8) + xml
        signature = struct.pack('>III', 0xFADE0CC0, len(blob) + 20, 1) + struct.pack('>II', 5, 20) + blob
        header = struct.pack('<8I', 0xFEEDFACF, 0x100000C, 0, 2, 1, 16, 0, 0)
        command = struct.pack('<4I', 0x1D, 16, 48, len(signature))
        self.assertEqual(check.macho_entitlements(header + command + signature), self.ent)

    def test_cms_payload_extraction_is_not_trust_verification(self):
        oid_signed = der(6, bytes.fromhex('2a864886f70d010702'))
        oid_data = der(6, bytes.fromhex('2a864886f70d010701'))
        payload = der(0x30, oid_data + der(0xA0, der(4, plistlib.dumps(self.profile))))
        signed = der(0x30, der(2, b'\x01') + der(0x31, b'') + payload + der(0x31, b''))
        cms = der(0x30, oid_signed + der(0xA0, signed))
        extracted = check.profile_plist(cms)
        self.assertEqual(extracted['Entitlements'], self.profile['Entitlements'])
        with self.assertRaises(check.VerificationError):
            check.profile_plist(cms[:-1])


if __name__ == '__main__':
    unittest.main()
