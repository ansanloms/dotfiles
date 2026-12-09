# host-open-listen (open が FIFO に書いた対象を受け取り、Windows 側の既定ハンドラで開く shell スクリプト)。
# 本体は同名ディレクトリの host-open-listen.sh。systemd の user unit (host-open.service) から常駐させる。
# writeShellApplication が runtimeInputs で coreutils を PATH に固定し、ビルド時に shellcheck を通す。
{ writeShellApplication, coreutils }:

writeShellApplication {
  name = "host-open-listen";
  runtimeInputs = [ coreutils ];
  text = builtins.readFile ./host-open-listen/host-open-listen.sh;
}
