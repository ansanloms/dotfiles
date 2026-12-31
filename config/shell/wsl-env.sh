# WSL かどうかは実行時にしか分からないので、Nix の条件にせずシェルで判定する。
# zsh と bash の両方が source するので、どちらでも動く構文だけを書く。

is-wsl() {
  [[ -f /proc/sys/fs/binfmt_misc/WSLInterop ]]
}

if is-wsl; then
  if [ -d "/mnt/c/Users/$(whoami)" ]; then
    export USERPROFILE="/mnt/c/Users/$(whoami)"
  else
    export USERPROFILE="/mnt/c/Users/$(ls /mnt/c/Users | grep -v -E 'Public|Default|All Users|defaultuser0' | head -n1)"
  fi
fi
