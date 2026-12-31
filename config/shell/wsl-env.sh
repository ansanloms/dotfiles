# WSL かどうかは実行時にしか分からないので、Nix の条件にせずシェルで判定する。
# zsh と bash の両方が source するので、どちらでも動く構文だけを書く。

is-wsl() {
  [[ -f /proc/sys/fs/binfmt_misc/WSLInterop ]]
}

if is-wsl; then
  if [ -d "/mnt/c/Users/$(whoami)" ]; then
    USERPROFILE="/mnt/c/Users/$(whoami)"
  else
    USERPROFILE="/mnt/c/Users/$(find /mnt/c/Users -mindepth 1 -maxdepth 1 ! -name '.*' ! -name '*Public*' ! -name '*Default*' ! -name '*All Users*' ! -name '*defaultuser0*' -printf '%f\n' | sort | head -n1)"
  fi
  export USERPROFILE
fi
