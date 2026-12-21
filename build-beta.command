#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "$(uname -s)" != Darwin ]] || ! xcrun --sdk iphoneos --show-sdk-path >/dev/null; then
    echo "Для сборки нужен Mac с Xcode и SDK iPhoneOS." >&2
    exit 1
fi
python3 scripts/check_ios.py
out="$(cd .. && pwd)/Бета-сборки"
mkdir -p "$out"
work="$(mktemp -d "$out/.build.XXXXXXXX")"
trap 'rm -rf -- "$work"' EXIT
xcodebuild -project anixart-ios.xcodeproj -scheme iOSAnixart \
    -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' \
    -derivedDataPath "$work/DerivedData" CODE_SIGNING_ALLOWED=NO \
    CODE_SIGNING_REQUIRED=NO ONLY_ACTIVE_ARCH=NO build
app="$work/DerivedData/Build/Products/Release-iphoneos/Anixart.app"
test -x "$app/Anixart"
xcrun lipo -verify_arch arm64 "$app/Anixart"
mkdir "$work/Payload"
ditto "$app" "$work/Payload/Anixart.app"
(cd "$work" && /usr/bin/zip -qry beta.ipa Payload)
python3 - "$work/beta.ipa" <<'PY'
import plistlib, sys, zipfile
with zipfile.ZipFile(sys.argv[1]) as ipa:
    assert ipa.testzip() is None
    prefix = "Payload/Anixart.app/"
    info = plistlib.loads(ipa.read(prefix + "Info.plist"))
    assert info["CFBundleIdentifier"] == "com.swiftsoft.anixartd"
    assert info["CFBundleDisplayName"] == "Anixart"
    assert info["CFBundleExecutable"] == "Anixart"
    assert "iPhoneOS" in info["CFBundleSupportedPlatforms"]
    assert ipa.getinfo(prefix + "Anixart").file_size > 0
    assert ipa.getinfo(prefix + "Assets.car").file_size > 0
PY
file="$out/Anixart-beta-$(date +%Y%m%d-%H%M%S)-unsigned.ipa"
mv -n "$work/beta.ipa" "$file"
test ! -f "$work/beta.ipa"
echo "Готово. Перед установкой IPA нужно подписать."
echo "$file"
