#!/bin/bash
set -euo pipefail

root="$(cd -- "$(dirname -- "$0")/.." && pwd -P)"
app_dir="${1:-$root/dist/Claude Auto Quit.app}"
architecture="${2:-$(/usr/bin/uname -m)}"
scratch="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/claude-auto-quit.XXXXXXXX")"
trap 'rm -rf -- "$scratch"' EXIT

if [[ "$architecture" == universal ]]; then
    architectures=(arm64 x86_64)
elif [[ "$architecture" == arm64 || "$architecture" == x86_64 ]]; then
    architectures=("$architecture")
else
    echo "Unsupported architecture: $architecture" >&2
    exit 1
fi

mkdir -p "$app_dir/Contents/MacOS" "$app_dir/Contents/Resources"
cp "$root/Sources/Info.plist" "$app_dir/Contents/Info.plist"
/usr/bin/xcrun swiftc -O "$root/Sources/Mark.swift" "$root/Tools/GenerateIcon.swift" -o "$scratch/GenerateIcon"
iconset="$scratch/AppIcon.iconset"
if [[ -n "${CLAUDE_AUTO_QUIT_ICON_PREVIEW:-}" ]]; then
    "$scratch/GenerateIcon" "$iconset" "$CLAUDE_AUTO_QUIT_ICON_PREVIEW"
else
    "$scratch/GenerateIcon" "$iconset"
fi
/usr/bin/iconutil -c icns "$iconset" -o "$app_dir/Contents/Resources/AppIcon.icns"

binaries=()
for arch in "${architectures[@]}"; do
    binary="$scratch/ClaudeAutoQuit-$arch"
    /usr/bin/xcrun swiftc -O -swift-version 5 -target "$arch-apple-macosx13.0" \
        -import-objc-header "$root/Sources/Platform.h" "$root/Sources/"*.swift -o "$binary"
    binaries+=("$binary")
done
executable="$app_dir/Contents/MacOS/ClaudeAutoQuit"
if [[ "$architecture" == universal ]]; then
    /usr/bin/xcrun lipo -create "${binaries[@]}" -output "$executable"
else
    cp "${binaries[0]}" "$executable"
fi
chmod 755 "$executable"

if [[ -n "${CLAUDE_AUTO_QUIT_SIGN_IDENTITY:-}" ]]; then
    /usr/bin/codesign --force --options runtime --timestamp --sign "$CLAUDE_AUTO_QUIT_SIGN_IDENTITY" "$app_dir"
else
    /usr/bin/codesign --force --sign - "$app_dir"
fi
/usr/bin/codesign --verify --strict "$app_dir"
