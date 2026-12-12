#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
root="$PWD"
swift build -c release
binary="$(swift build -c release --show-bin-path)/Pulso"
mkdir -p "$root/dist"
staging="$(mktemp -d "$root/.build/bundle.XXXXXX")"
trap 'rm -rf -- "$staging"' EXIT

contents="$staging/Pulso.app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"
cp "$binary" "$contents/MacOS/Pulso"
cp "$root/Assets/Info.plist" "$contents/Info.plist"
python3 "$root/Scripts/make-tones.py" "$contents/Resources/Tones"
iconset="$staging/AppIcon.iconset"
mkdir "$iconset"
for points in 16 32 128 256 512; do
    retina=$((points * 2))
    sips -z "$points" "$points" "$root/Assets/Pulso.png" \
        --out "$iconset/icon_${points}x${points}.png" >/dev/null
    sips -z "$retina" "$retina" "$root/Assets/Pulso.png" \
        --out "$iconset/icon_${points}x${points}@2x.png" >/dev/null
done
iconutil -c icns "$iconset" -o "$contents/Resources/AppIcon.icns"

codesign --force --sign - "$staging/Pulso.app"
codesign --verify --strict "$staging/Pulso.app"
output="$root/dist/Pulso.app"
if [[ -e "$output" ]]; then
    mv "$output" "$staging/previous.app"
fi
if ! mv "$staging/Pulso.app" "$output"; then
    if [[ -e "$staging/previous.app" ]]; then mv "$staging/previous.app" "$output"; fi
    exit 1
fi
printf '%s\n' "$output"
