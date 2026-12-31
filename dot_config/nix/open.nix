# open (ファイル・ディレクトリ・URL を Windows 側の既定ハンドラで開く shell スクリプト)。
{ writeShellApplication, coreutils }:

writeShellApplication {
  name = "open";
  runtimeInputs = [ coreutils ];
  text = builtins.readFile ./open/open.sh;
}
