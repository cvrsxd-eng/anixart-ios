"""Validate iOS product and assets without installing the Apple SDK."""
import json
import plistlib
import re
import struct
import xml.etree.ElementTree as ET
from pathlib import Path

root = Path(__file__).resolve().parents[1]
project = root / "anixart-ios.xcodeproj"
source = root / "anixart-ios"
catalog = source / "Assets.xcassets"
pbx = (project / "project.pbxproj").read_text(encoding="utf-8")
plist = plistlib.loads((source / "Info.plist").read_bytes())
assert plist["CFBundleDisplayName"] == plist["CFBundleName"] == "Anixart"
for key, value in {
    "PRODUCT_NAME": "Anixart",
    "PRODUCT_BUNDLE_IDENTIFIER": "com.swiftsoft.anixartd",
    "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
}.items():
    assert pbx.count(f"{key} = {value};") == 2, key
scheme = ET.parse(project / "xcshareddata/xcschemes/iOSAnixart.xcscheme")
targets = scheme.findall(".//BuildableReference")
assert targets
for target in targets:
    assert target.get("BuildableName") == "Anixart.app"
    assert target.get("BlueprintIdentifier") in pbx
assert pbx.count("FeedViewController.mm in Sources") == 2
assert (source / "Main/FeedViewController.mm").is_file()
print("Product, scheme and feed target OK")

sets = [catalog / "AppIcon.appiconset"]
for name in ("Home", "Discover", "Bookmarks", "Feed", "Search"):
    sets.append(catalog / f"Nav{name}.imageset")
    if name != "Search":
        sets.append(catalog / f"Nav{name}Filled.imageset")
files = set()
for folder in sets:
    images = json.loads((folder / "Contents.json").read_text(encoding="utf-8-sig"))["images"]
    assert images
    if folder.suffix == ".imageset":
        assert {item["scale"] for item in images} == {"1x", "2x", "3x"}
    for item in images:
        path = folder / item["filename"]
        png = path.read_bytes()
        files.add(path)
        assert png[:8] == bytes.fromhex("89504e470d0a1a0a"), path
        width, height = struct.unpack(">II", png[16:24])
        size = float(item.get("size", "24x24").split("x")[0])
        assert width == height == size * int(item["scale"][0]), path
        if folder.suffix == ".appiconset":
            assert png[25] == 2, f"{path} must be RGB without alpha"
print(f"{len(files)} icon files OK")

keys = set()
for path in (source / "Main").rglob("*.m*"):
    keys.update(re.findall(r'NSLocalizedString\(@"(anixart\.[^"]+)"', path.read_text(encoding="utf-8")))
assert keys
for lang in ("ru", "en"):
    strings = (source / f"{lang}.lproj/Localizable.strings").read_text(encoding="utf-8")
    for key in keys:
        assert strings.count(f'"{key}" =') == 1, (lang, key)
print(f"{len(keys)} navigation and feed strings OK in both languages")

for platform in ("ios-arm64", "ios-arm64_x86_64-simulator"):
    libs = list((source / "Libraries/aateam").rglob(f"{platform}/libanixart.a"))
    assert len(libs) == 1, platform
    data = libs[0].read_bytes()
    for symbol in ("get_latest_articles", "favorite_collection_search", "history_search",
                   "favorite_search", "profile_list_search", "release_collections",
                   "release_video_main", "release_videos", "profile_release_videos"):
        assert symbol.encode() in data, (platform, symbol)
print("Device and simulator library symbols OK")
