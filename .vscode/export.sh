#!/bin/bash
# Export the .iq package for the Connect IQ Store (all devices from the manifest)
cd "$(dirname "$0")/.."
LOG=bin/export.log
CIQ="$HOME/Library/Application Support/Garmin/ConnectIQ"
SDK="$(cat "$CIQ/current-sdk.cfg" 2>/dev/null)"
KEY="$(grep -h '"monkeyC.developerKeyPath"' "$HOME/Library/Application Support/Code/User/settings.json" 2>/dev/null | sed 's/.*: *"\(.*\)".*/\1/')"
if [ -z "$KEY" ] || [ ! -f "$KEY" ]; then
  KEY="$(grep -rhoE '"monkeyC\.developerKeyPath"[^,}]*' "$HOME/Library/Application Support/Code/User/" 2>/dev/null | head -1 | sed 's/.*: *"\(.*\)".*/\1/')"
fi
if [ -z "$KEY" ] || [ ! -f "$KEY" ]; then
  for d in "$HOME" "$HOME/.connectiq" "$HOME/.Garmin" "$HOME/Projects" "$CIQ"; do
    [ -d "$d" ] || continue
    K="$(find "$d" -maxdepth 2 -name 'developer_key*' 2>/dev/null | head -1)"
    if [ -n "$K" ]; then KEY="$K"; break; fi
  done
fi
{
  echo "SDK=$SDK"; echo "KEY=$KEY"; date
  "$SDK/bin/monkeyc" -e -f monkey.jungle -o bin/ferrata.iq -y "$KEY" -r -w 2>&1
  echo "EXIT=$?"
} > "$LOG" 2>&1
