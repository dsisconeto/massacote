#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
app="$PWD/dist/Pulso.app"
target="$HOME/Applications/Pulso.app"
command="$HOME/.local/bin/pulso"

if [[ -L "$target" || ( -e "$target" && "$(defaults read "$target/Contents/Info" CFBundleIdentifier 2>/dev/null)" != "tech.sisconeto.Pulso" ) ]]; then
    printf 'Já existe outro app em %s\n' "$target" >&2
    exit 1
fi
executable="$target/Contents/MacOS/Pulso"
if [[ -e "$command" || -L "$command" ]] && [[ "$(readlink "$command")" != "$executable" ]]; then
    printf 'Já existe outro comando em %s\n' "$command" >&2
    exit 1
fi
if [[ ! -d "$app" ]]; then
    bash Scripts/build-app.sh
fi
if pgrep -f -u "$(id -u)" "^$executable( |$)" >/dev/null; then
    printf 'Encerre o Pulso antes de atualizar o app.\n' >&2
    exit 1
fi

mkdir -p "$HOME/Applications" "$HOME/.local/bin"
staging="$(mktemp -d "$HOME/Applications/.pulso.XXXXXX")"
trap 'rm -rf -- "$staging"' EXIT
ditto "$app" "$staging/Pulso.app"
codesign --verify --strict "$staging/Pulso.app"
if [[ -e "$target" ]]; then mv "$target" "$staging/previous.app"; fi
if ! mv "$staging/Pulso.app" "$target"; then
    if [[ -e "$staging/previous.app" ]]; then mv "$staging/previous.app" "$target"; fi
    exit 1
fi
if [[ ! -L "$command" ]]; then ln -s "$executable" "$command"; fi
printf 'App: %s\nCLI: %s\n' "$target" "$command"
