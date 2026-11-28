"""Read-only structural check of a locally signed IPA. No network or credentials.

This does NOT validate Apple's CMS trust chain, CodeDirectory hashes, or prove
device installation/container access. It deliberately rejects unsigned IPAs.
Do not upload signed IPA files or provisioning profiles to GitHub.
"""
import argparse
from datetime import datetime, timezone
import fnmatch
import plistlib
import struct
import sys
import zipfile


class VerificationError(ValueError):
    pass


def require(condition, message):
    if not condition:
        raise VerificationError(message)


def tlv(data, offset=0):
    require(offset + 2 <= len(data), 'Truncated DER header')
    tag, length = data[offset:offset + 2]
    cursor = offset + 2
    if length & 128:
        size = length & 127
        require(0 < size <= 4 and cursor + size <= len(data), 'Unsupported DER length')
        length = int.from_bytes(data[cursor:cursor + size], 'big')
        cursor += size
    end = cursor + length
    require(end <= len(data), 'Truncated DER value')
    return tag, data[cursor:end], end


def children(data):
    output, offset = [], 0
    while offset < len(data):
        tag, value, offset = tlv(data, offset)
        output.append((tag, value))
    return output


def profile_plist(data):
    # CMS ContentInfo -> SignedData -> EncapsulatedContentInfo -> OCTET STRING.
    tag, root, end = tlv(data)
    require(tag == 0x30 and end == len(data), 'Expected CMS ContentInfo')
    outer = children(root)
    require(len(outer) == 2 and outer[0] == (6, bytes.fromhex('2a864886f70d010702'))
            and outer[1][0] == 0xA0, 'Expected CMS SignedData')
    tag, signed, _ = tlv(outer[1][1])
    require(tag == 0x30, 'Invalid SignedData')
    fields = children(signed)
    require(len(fields) >= 4 and fields[2][0] == 0x30, 'Missing encapsulated profile')
    content = children(fields[2][1])
    require(len(content) == 2 and content[1][0] == 0xA0, 'Missing profile content')
    tag, payload, _ = tlv(content[1][1])
    if tag == 0x24:  # Constructed OCTET STRING.
        chunks = children(payload)
        require(all(tag == 4 for tag, _ in chunks), 'Invalid profile chunks')
        payload = b''.join(value for _, value in chunks)
    else:
        require(tag == 4, 'Expected profile OCTET STRING')
    result = plistlib.loads(payload)
    require(isinstance(result, dict), 'Invalid profile plist')
    return result


def macho_entitlements(data):
    # Fat binaries: require identical application/group entitlements in every slice.
    if data[:4] in (b'\xca\xfe\xba\xbe', b'\xca\xfe\xba\xbf'):
        wide = data[:4] == b'\xca\xfe\xba\xbf'
        require(len(data) >= 8, 'Truncated fat header')
        count = struct.unpack_from('>I', data, 4)[0]
        size = 32 if wide else 20
        require(0 < count <= 16 and 8 + count * size <= len(data), 'Invalid fat slices')
        slices = []
        for index in range(count):
            start = 8 + index * size
            offset, length = struct.unpack_from('>QQ' if wide else '>II', data, start + 8)
            require(offset + length <= len(data), 'Fat slice out of bounds')
            slices.append(macho_entitlements(data[offset:offset + length]))
        require(all(item == slices[0] for item in slices), 'Entitlements differ across slices')
        return slices[0]
    formats = {b'\xcf\xfa\xed\xfe': ('<', 32), b'\xfe\xed\xfa\xcf': ('>', 32),
               b'\xce\xfa\xed\xfe': ('<', 28), b'\xfe\xed\xfa\xce': ('>', 28)}
    require(data[:4] in formats, 'Not a supported Mach-O executable')
    endian, cursor = formats[data[:4]]
    require(len(data) >= cursor, 'Truncated Mach-O header')
    count, command_size = struct.unpack_from(endian + 'II', data, 16)
    limit = cursor + command_size
    require(count <= 4096 and limit <= len(data), 'Invalid Mach-O load commands')
    signature = None
    for _ in range(count):
        require(cursor + 8 <= limit, 'Truncated load command')
        command, size = struct.unpack_from(endian + 'II', data, cursor)
        require(size >= 8 and cursor + size <= limit, 'Invalid load command')
        if command == 0x1D:
            require(size >= 16, 'Invalid code signature command')
            offset, length = struct.unpack_from(endian + 'II', data, cursor + 8)
            require(offset + length <= len(data), 'Code signature out of bounds')
            signature = data[offset:offset + length]
        cursor += size
    require(signature is not None, 'UNSIGNED: LC_CODE_SIGNATURE absent; use a signed export, not an Actions IPA')
    require(len(signature) >= 12, 'Truncated signature')
    magic, length, count = struct.unpack_from('>III', signature)
    require(magic == 0xFADE0CC0 and length <= len(signature) and 12 + count * 8 <= length,
            'Invalid embedded signature')
    for index in range(count):
        slot, offset = struct.unpack_from('>II', signature, 12 + index * 8)
        if slot != 5:
            continue
        require(offset + 8 <= length, 'Entitlement slot out of bounds')
        magic, size = struct.unpack_from('>II', signature, offset)
        require(magic == 0xFADE7171 and size >= 8 and offset + size <= length,
                'Invalid XML entitlement blob')
        return plistlib.loads(signature[offset + 8:offset + size].rstrip(b'\0'))
    raise VerificationError('UNVERIFIED: no XML signed entitlements (DER-only needs another verifier)')


def validate_bundle(info, signed, profile, expected_group, now=None):
    bundle_id = info.get('CFBundleIdentifier', '')
    require(bundle_id, 'Missing Bundle ID')
    configured = info.get('OCRAppGroupIdentifier', '')
    mapped = (info.get('OCRResolveProvisionedGroup') is True and isinstance(configured, str)
              and any(expected_group == configured + '.' + team for team in profile.get('TeamIdentifier', [])))
    require(configured == expected_group or mapped,
            f'{bundle_id}: Info.plist group differs from expected/signed group; possible signer rewriting')
    granted = profile.get('Entitlements', {})
    require(signed.get('com.apple.security.application-groups') == [expected_group],
            f'{bundle_id}: required App Group missing/changed in executable entitlements')
    require(expected_group in granted.get('com.apple.security.application-groups', []),
            f'{bundle_id}: provisioning profile does not grant the required App Group')
    app_id = signed.get('application-identifier', '')
    prefixes = profile.get('ApplicationIdentifierPrefix', [])
    require(any(app_id == prefix + '.' + bundle_id for prefix in prefixes),
            f'{bundle_id}: signed application-identifier does not match installed Bundle ID')
    require(fnmatch.fnmatchcase(app_id, granted.get('application-identifier', '')),
            f'{bundle_id}: profile application-identifier mismatch')
    team = signed.get('com.apple.developer.team-identifier')
    require(team and team in profile.get('TeamIdentifier', [])
            and team == granted.get('com.apple.developer.team-identifier'),
            f'{bundle_id}: signature/profile Team ID mismatch')
    expiration = profile.get('ExpirationDate')
    require(isinstance(expiration, datetime), f'{bundle_id}: no profile expiration')
    require(expiration.replace(tzinfo=timezone.utc) > (now or datetime.now(timezone.utc)),
            f'{bundle_id}: profile expired')
    require(profile.get('ProvisionedDevices'), f'{bundle_id}: no development devices in profile')
    require(profile.get('DeveloperCertificates'), f'{bundle_id}: no developer certificates in profile')
    return team


def verify_ipa(path, expected_group):
    require(expected_group.startswith('group.'), 'Supply the registered group.* ID')
    with zipfile.ZipFile(path) as archive:
        entries = archive.namelist()
        require(len(set(entries)) == len(entries), 'Duplicate ZIP entries')
        hosts = [name[:-len('/Info.plist')] for name in entries
                 if name.startswith('Payload/') and name.endswith('.app/Info.plist') and name.count('/') == 2]
        require(len(hosts) == 1, 'Expected one host app in Payload')
        host = hosts[0]
        extensions = [name[:-len('/Info.plist')] for name in entries
                      if name.startswith(host + '/PlugIns/') and name.endswith('.appex/Info.plist')]
        require(len(extensions) == 1, 'Expected exactly one Broadcast Upload Extension')
        def read(name):
            require(name in entries, 'Missing ' + name + ' (unsigned export or extension removed?)')
            require(archive.getinfo(name).file_size <= 64 * 1024 * 1024, 'Oversized entry')
            return archive.read(name)
        results = []
        for root in [host, extensions[0]]:
            info = plistlib.loads(read(root + '/Info.plist'))
            executable = info.get('CFBundleExecutable', '')
            require(executable and '/' not in executable and '\\' not in executable, 'Invalid executable name')
            signed = macho_entitlements(read(root + '/' + executable))
            profile = profile_plist(read(root + '/embedded.mobileprovision'))
            team = validate_bundle(info, signed, profile, expected_group)
            results.append((info, team, profile))
        host_info, host_team, host_profile = results[0]
        ext_info, ext_team, ext_profile = results[1]
        require(ext_info['CFBundleIdentifier'].startswith(host_info['CFBundleIdentifier'] + '.'),
                'Extension Bundle ID is not prefixed by host Bundle ID')
        require(ext_info.get('NSExtension', {}).get('NSExtensionPointIdentifier') == 'com.apple.broadcast-services-upload',
                'Wrong extension point')
        require(host_team == ext_team, 'Host/extension Team IDs differ')
        require(set(host_profile['DeveloperCertificates']) & set(ext_profile['DeveloperCertificates']),
                'Host/extension profiles have no common allowed signing certificate')
        require(set(host_profile['ProvisionedDevices']) & set(ext_profile['ProvisionedDevices']),
                'Host/extension profiles have no common development device')
        return [item[0]['CFBundleIdentifier'] for item in results]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('ipa')
    parser.add_argument('--expected-group', required=True)
    args = parser.parse_args()
    try:
        bundles = verify_ipa(args.ipa, args.expected_group)
    except (VerificationError, ValueError, KeyError, OSError, zipfile.BadZipFile, struct.error) as error:
        print('BLOCKED:', error)
        return 1
    print('STRUCTURAL_MATCH:', ', '.join(bundles))
    print('Group matches Info.plist, executable entitlements and profile in BOTH bundles.')
    print('NOT VERIFIED: CMS/signature trust, CodeDirectory hashes, installation, container access or live IPC.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
