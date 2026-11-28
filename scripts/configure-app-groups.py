"""Opt-in XcodeGen overlay. Never enable or remove entitlements implicitly."""
import json
import os
import re
from pathlib import Path

identifier = os.environ.get('APP_GROUP_ID', '')
if not re.fullmatch(r'group\.[A-Za-z0-9][A-Za-z0-9.-]{2,180}', identifier):
    raise SystemExit('APP_GROUP_ID must be an explicit valid group.* identifier provisioned for both targets.')
targets = {}
for target, filename in [('LazyTranslatorExperimental', 'Beta'), ('BroadcastUpload', 'Broadcast')]:
    targets[target] = {
        'info': {'path': f'Config/{filename}-Info.plist',
                 'properties': {'OCRAppGroupIdentifier': identifier}},
        'entitlements': {'path': f'Config/{filename}-Entitlements.plist',
                         'properties': {'com.apple.security.application-groups': [identifier]}}
    }
Path('project.appgroups.generated.json').write_text(
    json.dumps({'include': ['project.yml'], 'targets': targets}, indent=2) + '\n', encoding='utf-8')
print('Explicit App Groups overlay prepared for host AND extension. Provisioning is NOT verified.')
