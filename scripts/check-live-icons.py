import plistlib
import sys
from pathlib import Path

app = Path(sys.argv[1])
with (app / 'Info.plist').open('rb') as stream:
    info = plistlib.load(stream)
icons = info['CFBundleIcons']
assert icons['CFBundlePrimaryIcon']['CFBundleIconName'] == 'AppIcon'
alternates = icons['CFBundleAlternateIcons']
assert {'AppIconMint', 'AppIconSunset'} <= alternates.keys(), alternates.keys()
for name in ['AppIconMint', 'AppIconSunset']:
    assert alternates[name].get('CFBundleIconName') == name or alternates[name].get('CFBundleIconFiles'), (name, alternates[name])
    print(name, alternates[name])
assert (app / 'Assets.car').is_file()
print('Primary + two alternate app icons declared and compiled. Device switch remains unverified.')
