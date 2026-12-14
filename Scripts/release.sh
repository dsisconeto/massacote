#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
root="$PWD"
plist="$root/Assets/Info.plist"
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$plist")"
build="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$plist")"
if [[ ! "$version" =~ ^[0-9]+(\.[0-9]+){1,2}$ || ! "$build" =~ ^[0-9]+$ ]]; then
    printf 'Versão ou número de build inválido em %s.\n' "$plist" >&2
    exit 1
fi
stage="$root/.build/releases/$version-$build"
archive="$stage/Massacote.xcarchive"
exported="$stage/notarizado"
app="$exported/Massacote.app"
dmg="$root/dist/Massacote-$version-arm64.dmg"
xcode="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
xcodebuild="$xcode/usr/bin/xcodebuild"
export DEVELOPER_DIR="$xcode"

if [[ ! -x "$xcodebuild" ]]; then
    printf 'O Xcode completo precisa estar disponível em %s.\n' "$xcode" >&2
    exit 1
fi

case "${1:-}" in
    prepare)
        bash Scripts/build-app.sh
        identity="${MASSACOTE_SIGNING_IDENTITY:-$(security find-identity -v -p codesigning | awk '/Developer ID Application/ {print $2}')}"
        if [[ -z "$identity" || "$identity" == *$'\n'* ]]; then
            printf 'Selecione uma identidade Developer ID Application disponível com MASSACOTE_SIGNING_IDENTITY.\n' >&2
            exit 1
        fi
        mkdir -p "$stage"
        if [[ -e "$archive" ]]; then
            printf 'O arquivo desta versão já existe em %s.\n' "$archive" >&2
            exit 1
        fi
        scratch="$(mktemp -d "$stage/.prepare.XXXXXX")"
        trap 'rm -rf -- "$scratch"' EXIT
        archived_app="$scratch/Massacote.xcarchive/Products/Applications/Massacote.app"
        mkdir -p "$(dirname "$archived_app")"
        ditto "$root/dist/Massacote.app" "$archived_app"
        codesign --force --options runtime --timestamp --sign "$identity" "$archived_app"
        codesign --verify --strict "$archived_app"
        if [[ "$(lipo -archs "$archived_app/Contents/MacOS/Massacote")" != "arm64" ]]; then
            printf 'O pacote de distribuição precisa ter arquitetura arm64.\n' >&2
            exit 1
        fi
        python3 - "$archived_app" "$scratch/envio.plist" <<'PY'
import datetime
import pathlib
import plistlib
import subprocess
import sys

app = pathlib.Path(sys.argv[1])
info = plistlib.loads((app / "Contents/Info.plist").read_bytes())
signature = subprocess.run(
    ["codesign", "-dv", "--verbose=4", str(app)], check=True, capture_output=True, text=True,
).stderr.splitlines()
team = next(line.split("=", 1)[1] for line in signature if line.startswith("TeamIdentifier="))
authority = next(line.split("=", 1)[1] for line in signature if line.startswith("Authority=Developer ID Application"))
archive = app.parents[2]
(archive / "Info.plist").write_bytes(plistlib.dumps({
    "ArchiveVersion": 2,
    "CreationDate": datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None),
    "Name": "Massacote",
    "SchemeName": "Massacote",
    "ApplicationProperties": {
        "ApplicationPath": "Applications/Massacote.app",
        "CFBundleIdentifier": info["CFBundleIdentifier"],
        "CFBundleShortVersionString": info["CFBundleShortVersionString"],
        "CFBundleVersion": info["CFBundleVersion"],
        "SigningIdentity": authority,
        "Team": team,
        "Architectures": ["arm64"],
    },
}))
pathlib.Path(sys.argv[2]).write_bytes(plistlib.dumps({
    "method": "developer-id",
    "destination": "upload",
    "signingStyle": "manual",
    "signingCertificate": "Developer ID Application",
    "teamID": team,
}))
PY
        mv "$scratch/envio.plist" "$stage/envio.plist"
        mv "$scratch/Massacote.xcarchive" "$archive"
        printf '%s\n' "$archive"
        ;;
    submit)
        if [[ -f "$stage/enviado" ]]; then
            printf 'Este arquivo já foi enviado. Use package para buscar o resultado.\n'
            exit 0
        fi
        if ! "$xcodebuild" -exportArchive -archivePath "$archive" \
            -exportOptionsPlist "$stage/envio.plist" -allowProvisioningUpdates \
            >"$stage/envio.log" 2>&1; then
            tail -25 "$stage/envio.log" >&2
            exit 1
        fi
        touch "$stage/enviado"
        tail -3 "$stage/envio.log"
        ;;
    package)
        if [[ ! -d "$app" ]]; then
            scratch="$(mktemp -d "$stage/.export.XXXXXX")"
            trap 'rm -rf -- "$scratch"' EXIT
            "$xcodebuild" -exportNotarizedApp -archivePath "$archive" -exportPath "$scratch/notarizado"
            xcrun stapler validate "$scratch/notarizado/Massacote.app"
            mv "$scratch/notarizado" "$exported"
            rm -rf -- "$scratch"
        fi
        scratch="$(mktemp -d "$stage/.dmg.XXXXXX")"
        mount="$scratch/mount"
        mounted=false
        cleanup_image() {
            if "$mounted" && ! hdiutil detach "$mount"; then
                printf 'Não foi possível desmontar a imagem em %s.\n' "$mount" >&2
                return
            fi
            rm -rf -- "$scratch"
        }
        trap cleanup_image EXIT
        mkdir "$mount"
        image="$dmg"
        if [[ ! -f "$image" ]]; then
            image="$scratch/Massacote.dmg"
            mkdir "$scratch/contents"
            ditto "$app" "$scratch/contents/Massacote.app"
            ln -s /Applications "$scratch/contents/Applications"
            hdiutil create -volname Massacote -srcfolder "$scratch/contents" -format UDZO "$image"
        fi
        hdiutil verify "$image"
        hdiutil attach -nobrowse -readonly -mountpoint "$mount" "$image"
        mounted=true
        [[ "$(readlink "$mount/Applications")" == /Applications ]]
        ditto "$mount/Massacote.app" "$scratch/check/Massacote.app"
        hdiutil detach "$mount"
        mounted=false
        packaged_app="$scratch/check/Massacote.app"
        packaged_plist="$packaged_app/Contents/Info.plist"
        [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$packaged_plist")" == "$version" ]]
        [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$packaged_plist")" == "$build" ]]
        cmp "$app/Contents/_CodeSignature/CodeResources" "$packaged_app/Contents/_CodeSignature/CodeResources"
        cmp "$app/Contents/MacOS/Massacote" "$packaged_app/Contents/MacOS/Massacote"
        codesign --verify --strict "$packaged_app"
        xcrun stapler validate "$packaged_app"
        spctl --assess --type execute --verbose=2 "$packaged_app"
        if [[ "$image" != "$dmg" ]]; then
            mkdir -p "$(dirname "$dmg")"
            mv "$image" "$dmg"
        fi
        printf 'App: %s\nDMG: %s\n' "$app" "$dmg"
        ;;
    *)
        printf 'Uso: bash Scripts/release.sh {prepare|submit|package}\n' >&2
        exit 2
        ;;
esac
