#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
root="$PWD"
swift build -c release
binary="$(swift build -c release --show-bin-path)/Massacote"
mkdir -p "$root/dist"
staging="$(mktemp -d "$root/.build/bundle.XXXXXX")"
trap 'rm -rf -- "$staging"' EXIT

contents="$staging/Massacote.app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"
cp "$binary" "$contents/MacOS/Massacote"
cp "$root/Assets/Info.plist" "$contents/Info.plist"
cp -R "$root/Assets/Mascots" "$contents/Resources/Mascots"
python3 "$root/Scripts/make-tones.py" "$contents/Resources/Tones"
iconset="$staging/AppIcon.iconset"
mkdir "$iconset"
for points in 16 32 128 256 512; do
    retina=$((points * 2))
    sips -z "$points" "$points" "$root/Assets/Massacote.png" \
        --out "$iconset/icon_${points}x${points}.png" >/dev/null
    sips -z "$retina" "$retina" "$root/Assets/Massacote.png" \
        --out "$iconset/icon_${points}x${points}@2x.png" >/dev/null
done
iconutil -c icns "$iconset" -o "$contents/Resources/AppIcon.icns"

codesign --force --sign - "$staging/Massacote.app"
codesign --verify --strict "$staging/Massacote.app"
output="$root/dist/Massacote.app"
if [[ -e "$output" ]]; then
    mv "$output" "$staging/previous.app"
fi
if ! mv "$staging/Massacote.app" "$output"; then
    if [[ -e "$staging/previous.app" ]]; then mv "$staging/previous.app" "$output"; fi
    exit 1
fi
printf '%s\n' "$output"
