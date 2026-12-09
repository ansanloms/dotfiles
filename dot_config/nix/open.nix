# open (ファイル・ディレクトリ・URL を Windows 側の既定ハンドラで開く shell スクリプト)。
# WSL では直接開き、devcontainer 等の wslpath が無い環境では FIFO 経由で WSL 側の host-open-listen に渡す。
# wslpath も FIFO のディレクトリも無く xdg-open がある環境では、xdg-open に渡す。
# 本体は同名ディレクトリの open.sh。
# writeShellApplication が runtimeInputs で coreutils を PATH に固定し、ビルド時に shellcheck を通す。
{ writeShellApplication, coreutils }:

writeShellApplication {
  name = "open";
  runtimeInputs = [ coreutils ];
  text = builtins.readFile ./open/open.sh;
}
