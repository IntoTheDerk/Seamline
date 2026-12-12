#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release --product Seamline
bin=$(swift build -c release --show-bin-path)
stage=$(mktemp -d .build/package.XXXXXXXX)
trap 'rm -rf "$stage"' EXIT
app="$stage/Seamline.app"
icons="$stage/Seamline.iconset"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$icons"
install -m 755 "$bin/Seamline" "$app/Contents/MacOS/Seamline"
install -m 644 Resources/Info.plist "$app/Contents/Info.plist"

sips -s format png Resources/Seamline.svg --out "$stage/icon.png" >/dev/null
for size in 16 32 128 256 512; do
    sips -Z "$size" "$stage/icon.png" --out "$icons/icon_${size}x${size}.png" >/dev/null
    sips -Z "$((size * 2))" "$stage/icon.png" --out "$icons/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$icons" -o "$app/Contents/Resources/Seamline.icns"
codesign --force --options runtime --timestamp=none --sign "${SIGN_IDENTITY:--}" "$app"
codesign --verify --strict --verbose=2 "$app"
if [[ -e .build/Seamline.app ]]; then
    mv .build/Seamline.app "$stage/previous.app"
fi
mv "$app" .build/Seamline.app
echo "Built .build/Seamline.app"
