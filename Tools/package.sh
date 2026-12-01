#!/bin/bash
set -euo pipefail

root="$(cd -- "$(dirname -- "$0")/.." && pwd -P)"
output="${1:-$root/dist}"
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$root/Sources/Info.plist")"
scratch="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/claude-auto-quit-release.XXXXXXXX")"
trap 'rm -rf -- "$scratch"' EXIT

mkdir -p "$output" "$scratch/Claude Auto Quit"
output="$(cd -- "$output" && pwd -P)"
package="$scratch/Claude Auto Quit"
/bin/bash "$root/Tools/build.sh" "$package/Claude Auto Quit.app" universal
cp "$root/Installer/"*.command "$root/README.md" "$package/"
mkdir "$package/Assets"
cp "$root/Assets/Panel.png" "$package/Assets/Panel.png"
archive="ClaudeAutoQuit-$version-macOS-universal.zip"
/usr/bin/ditto -c -k --norsrc --noextattr --keepParent "$package" "$scratch/$archive"
/usr/bin/unzip -tq "$scratch/$archive"
mv -f "$scratch/$archive" "$output/$archive"
(
    cd -- "$output"
    /usr/bin/shasum -a 256 "$archive" > "$archive.sha256"
)
