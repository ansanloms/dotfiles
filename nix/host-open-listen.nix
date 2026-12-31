# host-open-listen (open が FIFO に書いた対象を受け取り、Windows 側の既定ハンドラで開く shell スクリプト)。
# systemd の user unit (host-open.service) から常駐させる。
{ writeShellApplication, coreutils }:

writeShellApplication {
  name = "host-open-listen";
  runtimeInputs = [ coreutils ];
  text = builtins.readFile ./host-open-listen/host-open-listen.sh;
}
