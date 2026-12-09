# open が FIFO に書いた対象 (1 行 1 件) を受け取り、Windows 側の既定ハンドラで開く。
# 受けた値は検査しない。パスは wslpath で変換し、URL (*://*) は無変換で渡す。
# shebang と errexit nounset pipefail は writeShellApplication が付ける。

fifo="${XDG_STATE_HOME:-$HOME/.local/state}/host-open/open.fifo"
# user unit の PATH に Windows 側が入らないため絶対パスで呼ぶ。
rundll32=/mnt/c/Windows/system32/rundll32.exe

mkdir -p "$(dirname "$fifo")"
chmod 700 "$(dirname "$fifo")"
if [ ! -p "$fifo" ]; then
  rm -f "$fifo"
  mkfifo -m 600 "$fifo"
fi

# 読み書き両用に開く。書き手が閉じても EOF にならず、read が止まらない。
exec 3<> "$fifo"

while IFS= read -r line <&3; do
  if [ -z "$line" ]; then
    continue
  fi

  case "$line" in
    *://*)
      win=$line
      ;;
    *)
      if ! win=$(wslpath -w -- "$line"); then
        echo "host-open-listen: wslpath failed: $line" >&2
        continue
      fi
      ;;
  esac

  if ! "$rundll32" url.dll,FileProtocolHandler "$win"; then
    echo "host-open-listen: rundll32 failed: $win" >&2
  fi
done
