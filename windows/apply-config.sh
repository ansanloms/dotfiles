#!/usr/bin/env bash
set -euo pipefail

[ -n "${WSL_DISTRO_NAME:-}" ] || exit 0

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# 日本語を含むパスが化けないよう、出力を UTF-8 にする。
out="$(pwsh.exe -NoProfile -Command "[Console]::OutputEncoding = [Text.Encoding]::UTF8; \$env:APPDATA; \$env:LOCALAPPDATA; \$env:USERPROFILE; [Environment]::GetFolderPath('MyDocuments')" | tr -d '\r')"
mapfile -t dirs <<<"$out"
appdata="$(wslpath -u "${dirs[0]}")"
localappdata="$(wslpath -u "${dirs[1]}")"
userprofile="$(wslpath -u "${dirs[2]}")"
documents="$(wslpath -u "${dirs[3]}")"

copy() {
  mkdir -p "$(dirname "$2")"
  command cp -f "$repo/$1" "$2"
}

copy windows/AppData/Local/Packages/Microsoft.WindowsTerminal_8wekyb3d8bbwe/LocalState/settings.json \
  "$localappdata/Packages/Microsoft.WindowsTerminal_8wekyb3d8bbwe/LocalState/settings.json"
copy windows/AppData/Roaming/CorvusSKK/config.xml "$appdata/CorvusSKK/config.xml"
copy config/ghostty/config.ghostty "$localappdata/noctty/config.ghostty"
copy config/ghostty/windows.ghostty "$localappdata/noctty/os.ghostty"
# pwsh が $PROFILE を解決する基準に合わせる (Documents は OneDrive へリダイレクトされうる)。
copy windows/Documents/PowerShell/profile.ps1 "$documents/PowerShell/profile.ps1"
copy windows/wslconfig "$userprofile/.wslconfig"
