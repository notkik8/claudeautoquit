#!/bin/bash
set -euo pipefail

label="local.claude-auto-quit"
domain="gui/$(/usr/bin/id -u)"
app="$HOME/Applications/Claude Auto Quit.app"
agent="$HOME/Library/LaunchAgents/$label.plist"

if /bin/launchctl print "$domain/$label" >/dev/null 2>&1; then
    /bin/launchctl bootout "$domain/$label"
fi
rm -f -- "$agent"
if [[ -d "$app" && ! -L "$app" ]] && [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist" 2>/dev/null)" == "$label" ]]; then
    rm -rf -- "$app"
fi
echo "Claude Auto Quit и его автозапуск удалены."
