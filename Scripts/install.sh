#!/bin/bash
set -euo pipefail

app="${1:-}"
if [[ -n "$app" && "$app" != /* ]]; then app="$PWD/$app"; fi
cd "$(dirname "$0")/.."
app="${app:-$PWD/dist/Massacote.app}"
applications="$HOME/Applications"
bin="$HOME/.local/bin"
target="$applications/Massacote.app"
command="$bin/massacote"
executable="$target/Contents/MacOS/Massacote"
bundle_id="tech.sisconeto.massacote"

if [[ -L "$target" || ( -e "$target" && "$(defaults read "$target/Contents/Info" CFBundleIdentifier 2>/dev/null)" != "$bundle_id" ) ]]; then
    printf 'Já existe outro app em %s\n' "$target" >&2
    exit 1
fi
if [[ -e "$command" || -L "$command" ]] && [[ "$(readlink "$command")" != "$executable" ]]; then
    printf 'Já existe outro comando em %s\n' "$command" >&2
    exit 1
fi
if pgrep -f -u "$(id -u)" "^$executable( |$)" >/dev/null; then
    printf 'Encerre o Massacote antes de atualizar.\n' >&2
    exit 1
fi
if [[ ! -d "$app" && $# -eq 0 ]]; then
    bash Scripts/build-app.sh
fi
if [[ "$(defaults read "$app/Contents/Info" CFBundleIdentifier 2>/dev/null)" != "$bundle_id" ]]; then
    printf 'Pacote do Massacote ausente ou inválido em %s.\n' "$app" >&2
    exit 1
fi

mkdir -p "$applications" "$bin"
staging="$(mktemp -d "$applications/.massacote.XXXXXX")"
installed=false
committed=false
cleanup() {
    if ! "$committed"; then
        if "$installed"; then mv "$target" "$staging/Massacote.app"; fi
        if [[ -e "$staging/previous.app" ]]; then mv "$staging/previous.app" "$target"; fi
    fi
    rm -rf -- "$staging"
}
trap cleanup EXIT

ditto "$app" "$staging/Massacote.app"
codesign --verify --strict "$staging/Massacote.app"
if [[ -e "$target" ]]; then mv "$target" "$staging/previous.app"; fi
mv "$staging/Massacote.app" "$target"
installed=true
if [[ ! -L "$command" ]]; then ln -s "$executable" "$command"; fi
committed=true
printf 'App: %s\nCLI: %s\n' "$target" "$command"
