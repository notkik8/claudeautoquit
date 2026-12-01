#!/bin/bash
set -euo pipefail
umask 022

label="local.claude-auto-quit"
domain="gui/$(/usr/bin/id -u)"
package="$(cd -- "$(dirname -- "$0")" && pwd -P)"
source_app="$package/Claude Auto Quit.app"
app_dir="$HOME/Applications"
app="$app_dir/Claude Auto Quit.app"
agent_dir="$HOME/Library/LaunchAgents"
agent="$agent_dir/$label.plist"

if [[ "$EUID" -eq 0 ]] || ! /bin/launchctl print "$domain" >/dev/null 2>&1; then
    echo "Запустите установку в обычном сеансе macOS."
    exit 1
fi
/usr/bin/codesign --verify --strict "$source_app"
if [[ -e "$app" || -L "$app" ]]; then
    if [[ -L "$app" ]] || [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist" 2>/dev/null)" != "$label" ]]; then
        echo "Место установки уже занято другим приложением: $app" >&2
        exit 1
    fi
fi

mkdir -p "$app_dir" "$agent_dir"
staging="$(/usr/bin/mktemp -d "$app_dir/.claude-auto-quit.XXXXXXXX")"
agent_temp=""
app_replaced=false
agent_replaced=false
old_agent_loaded=false

cleanup() {
    local result=$?
    if [[ "$result" -ne 0 ]]; then
        if $agent_replaced; then
            /bin/launchctl bootout "$domain/$label" 2>/dev/null || true
            if [[ -f "$staging/previous.plist" ]]; then
                mv -f -- "$staging/previous.plist" "$agent"
            else
                rm -f -- "$agent"
            fi
        fi
        if $app_replaced; then
            rm -rf -- "$app"
        fi
        if [[ -d "$staging/previous.app" ]]; then
            mv -- "$staging/previous.app" "$app"
        fi
        if $old_agent_loaded && [[ -f "$agent" ]]; then
            /bin/launchctl bootstrap "$domain" "$agent" || true
        fi
    fi
    rm -rf -- "$staging"
    if [[ -n "$agent_temp" ]]; then rm -f -- "$agent_temp"; fi
}
trap cleanup EXIT
agent_temp="$(/usr/bin/mktemp "$agent_dir/.$label.XXXXXXXX")"
/usr/bin/ditto "$source_app" "$staging/Claude Auto Quit.app"
/usr/bin/codesign --verify --strict "$staging/Claude Auto Quit.app"

/usr/bin/plutil -create xml1 "$agent_temp"
/usr/bin/plutil -insert Label -string "$label" "$agent_temp"
/usr/bin/plutil -insert ProgramArguments -json '[]' "$agent_temp"
/usr/bin/plutil -insert ProgramArguments.0 -string "$app/Contents/MacOS/ClaudeAutoQuit" "$agent_temp"
/usr/bin/plutil -insert RunAtLoad -bool YES "$agent_temp"
/usr/bin/plutil -insert LimitLoadToSessionType -string Aqua "$agent_temp"
/usr/bin/plutil -lint "$agent_temp"
chmod 644 "$agent_temp"

if [[ -e "$agent" ]]; then
    cp -p -- "$agent" "$staging/previous.plist"
fi
if /bin/launchctl print "$domain/$label" >/dev/null 2>&1; then
    /bin/launchctl bootout "$domain/$label"
    old_agent_loaded=true
fi
if [[ -e "$app" ]]; then
    mv -- "$app" "$staging/previous.app"
fi
mv -- "$staging/Claude Auto Quit.app" "$app"
app_replaced=true
mv -f -- "$agent_temp" "$agent"
agent_replaced=true
/bin/launchctl enable "$domain/$label"
/bin/launchctl bootstrap "$domain" "$agent"
echo "Claude Auto Quit установлен. Он запускается при каждом входе в macOS."
