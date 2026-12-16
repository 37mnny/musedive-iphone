import re
import plistlib
from pathlib import Path
from xml.etree import ElementTree as ET
root = Path(__file__).resolve().parents[1]
assert plistlib.loads((root/'Config/Info.plist').read_bytes())['UIBackgroundModes'] == ['audio','bluetooth-central','screen-capture']
assert plistlib.loads((root/'Config/ScreenRecording.entitlements').read_bytes())['com.apple.developer.screen-recording']
kb_plist = plistlib.loads((root/'KeyboardExtension/Info.plist').read_bytes())
assert kb_plist['NSExtension']['NSExtensionPointIdentifier'] == 'com.apple.keyboard-service'
assert kb_plist['NSExtension']['NSExtensionAttributes']['RequestsOpenAccess'] is True
assert kb_plist['NSAppTransportSecurity']['NSAllowsLocalNetworking'] is True
project=(root/'AdvPilot.xcodeproj/project.pbxproj').read_text()
for plist in ['Config/Info.plist', 'WidgetExtension/Info.plist']:
    configs = [line for line in project.splitlines() if f'INFOPLIST_FILE = {plist};' in line]
    assert len(configs) == 2 and all('SWIFT_OBJC_BRIDGING_HEADER = Sources/App/MuseBridge.h;' in line for line in configs)
defs=re.findall(r'(?m)^  ([0-9A-F]{24}) =', project)
assert len(defs)==len(set(defs))>15
assert set(re.findall(r'\b[0-9A-F]{24}\b',project)) == set(defs)
# Sources/ is one synchronized folder: every Swift file under it is compiled without a per-file reference.
synced=re.search(r'([0-9A-F]{24}) = \{isa = PBXFileSystemSynchronizedRootGroup;[^}]*path = Sources;', project)
assert synced and f'fileSystemSynchronizedGroups = ({synced.group(1)})' in project
assert list((root/'Sources').rglob('*.swift'))
# Core must stay buildable on macOS for Scripts/test.sh: no UI or device frameworks.
for source in (root/'Sources/Core').glob('*.swift'):
    for line in source.read_text().splitlines():
        m=re.match(r'\s*(?:@preconcurrency\s+)?import\s+(\w+)', line)
        assert not m or m.group(1) in ('Foundation','CoreGraphics','CryptoKit'), f'{source.name}: import {m.group(1)}'
scheme=ET.parse(root/'AdvPilot.xcodeproj/xcshareddata/xcschemes/AdvPilot.xcscheme')
for ref in scheme.iter('BuildableReference'):
    assert ref.attrib['BlueprintIdentifier'] in defs
names = {plistlib.loads((root/p).read_bytes())['CFBundleDisplayName'] for p in ('Config/Info.plist', 'WidgetExtension/Info.plist', 'KeyboardExtension/Info.plist')}
display = re.search(r'static let display = "([^"]+)"', (root/'Sources/Core/AppName.swift').read_text()).group(1)
assert names == {display}, f'display names differ: {names} vs {display}'
assert re.fullmatch(r'[A-Z][A-Za-z0-9]{2,11}', display), display  # Spotlight: typed over HID as ASCII, read back by OCR
assert project.count('ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;') == 2
# Simulator stand-ins are picked by #if in the sources, so the build settings stay the same for both SDKs.
assert 'EXCLUDED_SOURCE_FILE_NAMES' not in project
assert (root/'Sources/App/Assets.xcassets/AppIcon.appiconset/AppIcon.png').exists()
print('App permissions, synchronized sources, Core imports and scheme: PASS')
