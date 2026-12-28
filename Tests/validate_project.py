"""Static checks only; run with Python 3 from any directory."""
from pathlib import Path
import json, plistlib, re, xml.etree.ElementTree as ET
root = Path(__file__).resolve().parents[1]
project = (root / "DriveTube.xcodeproj/project.pbxproj").read_text()
ids = re.findall(r"^\s*([0-9A-F]{24}) = \{ isa =", project, re.M)
assert len(ids) == len(set(ids)) and len(ids) > 20
refs = set(re.findall(r"\b[A-F0-9]{24}\b", project))
assert refs == set(ids), f"Unresolved objects: {refs - set(ids)}"
for f in (root / "Sources").glob("*.swift"):
    assert 'path = "' + f.name + '"' in project, f"Missing source {f.name}"
    assert f.stat().st_size > 100
for f in (root / "Resources").glob("*.plist"):
    doc = plistlib.loads(f.read_bytes())
    assert doc["CFBundleDisplayName"] == "DriveTube"
    roles = doc["UIApplicationSceneManifest"]["UISceneConfigurations"]
    assert "UIWindowSceneSessionRoleApplication" in roles
    assert ("CPTemplateApplicationSceneSessionRoleApplication" in roles) == (f.name == "Info-CarPlay.plist")
ents = plistlib.loads((root / "Resources/DriveTube-CarPlay.entitlements").read_bytes())
assert ents == {"com.apple.developer.carplay-video": True}
assert project.count("CODE_SIGN_ENTITLEMENTS") == 1
for f in (root / "DriveTube.xcodeproj/xcshareddata/xcschemes").glob("*.xcscheme"):
    tree = ET.parse(f)
    config = tree.find("LaunchAction").attrib["buildConfiguration"]
    assert config == ("CarPlay Test" if "CarPlay" in f.name else "Debug")
    assert all(e.attrib["BlueprintIdentifier"] in refs for e in tree.iter("BuildableReference"))
icon = root / "Resources/Assets.xcassets/AppIcon.appiconset"
meta = json.loads((icon / "Contents.json").read_text())
assert (icon / meta["images"][0]["filename"]).exists()
assert "Referer" in (root / "Sources/YouTubePlayer.swift").read_text()
assert "com.apple.developer.carplay-video" not in (root / "Resources/Info.plist").read_text()
print("PASS: project references, source files, Info.plists, entitlements, scheme isolation, icon, player header.")
print("Not a Swift compile or device test.")
