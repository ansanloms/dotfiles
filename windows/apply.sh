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

fonts="$HOME/.nix-profile/share/fonts"
fontdir="$localappdata/Microsoft/Windows/Fonts"
failed=0
missing=0
unregistered=0
sources=()
for font in "$fonts"/moralerspace-hwjpdoc/*.ttf "$fonts"/truetype/SourceHanSans.ttc; do
  # 一致するファイルが無い glob はパターンの文字列のまま残る。
  if [ -f "$font" ]; then
    sources+=("$font")
  else
    echo "fonts: not found: $font" >&2
    missing=$((missing + 1))
  fi
done
if [ "${#sources[@]}" -gt 0 ]; then
  mkdir -p "$fontdir"
  winfontdir="$(wslpath -w "$fontdir")"
  copied=0
  skipped=0
  for font in "${sources[@]}"; do
    name="${font##*/}"
    dest="$fontdir/$name"
    # 使用中のフォントは上書きできないことがあるので、同じサイズなら飛ばす。
    if [ -f "$dest" ] && [ "$(stat -Lc %s "$font")" = "$(stat -c %s "$dest")" ]; then
      skipped=$((skipped + 1))
    # store の読み取り専用の mode を引き継ぐと、コピー先に読み取り専用属性が付く。
    elif command cp -f --no-preserve=mode "$font" "$dest"; then
      copied=$((copied + 1))
    else
      echo "fonts: failed to copy $name" >&2
      failed=$((failed + 1))
    fi
    [ -f "$dest" ] || continue
    # reg.exe のメッセージはコンソールのコードページで出るので化ける。
    if ! reg.exe add 'HKCU\Software\Microsoft\Windows NT\CurrentVersion\Fonts' \
      /v "${name%.*} (TrueType)" /t REG_SZ /d "$winfontdir\\$name" /f >/dev/null; then
      echo "fonts: failed to register $name" >&2
      unregistered=$((unregistered + 1))
    fi
  done
  echo "fonts: copied $copied, skipped $skipped, failed $failed"
fi

if [ "$failed" -gt 0 ]; then
  echo "fonts: close the applications using the failed fonts and run again" >&2
fi
if [ "$failed" -gt 0 ] || [ "$missing" -gt 0 ] || [ "$unregistered" -gt 0 ]; then
  exit 1
fi
