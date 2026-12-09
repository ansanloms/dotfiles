# ファイル・ディレクトリ・URL を Windows 側の既定ハンドラで開く (WSL でもコンテナでもない linux では xdg-open に渡す)。
# 使い方: open [対象...] (引数なしは .)
# WSL (wslpath がある) では直接開く。無い環境 (devcontainer) では FIFO 経由で WSL 側の host-open-listen に渡す。
# wslpath が無く FIFO のディレクトリも無い環境で xdg-open があれば、変換せず xdg-open に渡す (- で始まるファイル名だけ ./ を前置する)。
# URL は wslpath が受け付けないため無変換で渡す。
# explorer.exe は成功時も終了コード 1 を返すため rundll32 の FileProtocolHandler を使う。
# shebang と errexit nounset pipefail は writeShellApplication が付ける。
# 関数の中は errexit が効かないため、失敗は明示的に return 1 で返す。

# mountinfo の 8 進エスケープ (\040 等) を復号して変数 $2 に入れる。値は書式文字列に埋め込まない。
unescape() {
  printf -v "$2" '%b' "$1"
}

# 絶対パス $1 が属する bind mount のホスト側パスを変数 ho_result に入れる。
# mount point が最長で一致する行を選ぶ。ホスト由来でない mount なら 1 を返す。
host_path() {
  local abs=$1 best_len=-1 best_host="" best_ok=0
  local root mp rest after fstype
  local d_root d_mp rel host

  while read -r _ _ _ root mp _ rest; do
    unescape "$root" d_root
    unescape "$mp" d_mp

    if [ "$d_mp" = "/" ]; then
      rel=$abs
    elif [ "$abs" = "$d_mp" ]; then
      rel=""
    elif [ "${abs#"$d_mp"/}" != "$abs" ]; then
      rel=${abs#"$d_mp"}
    else
      continue
    fi

    if [ "${#d_mp}" -lt "$best_len" ]; then
      continue
    fi

    # optional fields は可変長なので、区切りの " - " の次の列を fstype として取る。
    rest=" $rest"
    after=${rest#* - }
    fstype=${after%% *}

    host=${d_root%/}$rel
    if [ -z "$host" ]; then
      host="/"
    fi

    best_len=${#d_mp}
    best_host=$host
    best_ok=1
    case "$fstype" in
      overlay | tmpfs | proc | sysfs | devpts | mqueue | cgroup2 | 9p | drvfs | virtiofs | fuse | fuse.*) best_ok=0 ;;
      *) ;;
    esac
    case "$d_root" in
      /var/lib/docker/*) best_ok=0 ;;
      *) ;;
    esac
  done < /proc/self/mountinfo

  if [ "$best_ok" -ne 1 ]; then
    return 1
  fi
  ho_result=$best_host
}

# 値を FIFO に 1 行で書く。
send_fifo() {
  local value=$1 len fifo
  fifo="${XDG_STATE_HOME:-$HOME/.local/state}/host-open/open.fifo"

  case "$value" in
    *$'\n'*)
      echo "open: $value: newline in target is not supported" >&2
      return 1
      ;;
    *) ;;
  esac
  len=$(
    LC_ALL=C
    printf '%s' "${#value}"
  )
  if [ "$len" -gt 4095 ]; then
    echo "open: target is too long" >&2
    return 1
  fi

  if [ ! -p "$fifo" ]; then
    echo "open: $fifo: FIFO not found (check the host-open mount)" >&2
    return 1
  fi
  # 値を位置引数で渡すため、sh 側で展開させる単一引用符は意図どおり。
  # shellcheck disable=SC2016
  if ! timeout 3 sh -c 'printf "%s\n" "$1" > "$2"' _ "$value" "$fifo"; then
    echo "open: host-open-listen is not running" >&2
    return 1
  fi
}

open_one() {
  local target=$1 value abs rundll32

  case "$target" in
    *://*)
      value=$target
      ;;
    *)
      if [ ! -e "$target" ]; then
        echo "open: $target: No such file or directory" >&2
        return 1
      fi
      ;;
  esac

  if [ "$mode" = xdg ]; then
    value=$target
    case "$target" in
      *://*) ;;
      -*) value=./$target ;;
      *) ;;
    esac
    if ! xdg-open "$value"; then
      return 1
    fi
    return 0
  fi

  if [ "$mode" = wsl ]; then
    if [ -z "${value:-}" ]; then
      if ! value=$(wslpath -w -- "$target"); then
        return 1
      fi
    fi
    if command -v rundll32.exe > /dev/null 2>&1; then
      rundll32=rundll32.exe
    else
      rundll32=/mnt/c/Windows/system32/rundll32.exe
    fi
    if ! "$rundll32" url.dll,FileProtocolHandler "$value"; then
      return 1
    fi
    return 0
  fi

  if [ -z "${value:-}" ]; then
    if ! abs=$(realpath -- "$target"); then
      return 1
    fi
    if ! host_path "$abs"; then
      echo "open: $target: not on a bind mount from the host" >&2
      return 1
    fi
    value=$ho_result
  fi
  send_fifo "$value"
}

if command -v wslpath > /dev/null 2>&1; then
  mode=wsl
elif [ ! -d "${XDG_STATE_HOME:-$HOME/.local/state}/host-open" ] && command -v xdg-open > /dev/null 2>&1; then
  mode=xdg
else
  mode=fifo
fi

if [ $# -eq 0 ]; then
  set -- .
fi

for t in "$@"; do
  if ! open_one "$t"; then
    exit 1
  fi
done
