# gwscli (Google Workspace の公式 CLI)。
# nixpkgs 未収録 (nixpkgs の gws は別物で、コミュニティ管理の googleworkspace/cli)。
#
# 配布物は Go 製の静的リンク ELF (statically linked, stripped)。interpreter も
# NEEDED も無いので patchelf は不要で、fixup もかけず raw バイナリのまま導入する。
#
# 上流は https://dl.google.com/workspace-cli/<platform>/gwscli を上書きして配る。
# 版付き URL もチェックサム一覧も無いため、version は x86_64 バイナリの
# Last-Modified の日付から作った 0-unstable-YYYY-MM-DD を使う。
#
# 上流が更新されると fetchurl の hash が合わなくなる。その場合は
# dot_config/nix/gwscli/upgrade.sh が hash と version を書き換える
# (CI の nix-bump.yml が毎日実行する)。
#
# 本体のライセンス表記は無く、ソースも非公開で、利用は Google APIs Terms of
# Service に従う。そのため unfree として扱う。
{
  lib,
  stdenv,
  fetchurl,
}:

let
  version = "0-unstable-2026-11-20";

  # nix の system -> 配布物の platform。
  targets = {
    "x86_64-linux" = "linux";
    "aarch64-linux" = "linux_arm64";
  };

  # system 別の hash (dot_config/nix/gwscli/upgrade.sh が書き換える)。
  hashes = {
    "x86_64-linux" = "sha256-RDpJBcUh3xhISAX+bnicAqv3lDW0rI/qMhnrOjEVsdU=";
    "aarch64-linux" = "sha256-vNcEIQEwomllSaZsjfh5mzfOLqi5aNXWOc6BM5xUKYU=";
  };

  system = stdenv.hostPlatform.system;
  target = targets.${system} or (throw "gwscli: unsupported system ${system}");
in
stdenv.mkDerivation {
  pname = "gwscli";
  inherit version;

  src = fetchurl {
    url = "https://dl.google.com/workspace-cli/${target}/gwscli";
    hash = hashes.${system};
  };

  # src は単一の ELF バイナリ。展開処理は不要。
  dontUnpack = true;

  # 静的リンクかつ strip 済みで fixup の対象が無く、配布物をそのまま置く。
  dontFixup = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 $src $out/bin/gwscli
    runHook postInstall
  '';

  meta = {
    description = "Official Google Workspace command-line interface";
    homepage = "https://developers.google.com/workspace/guides/workspace-cli";
    license = lib.licenses.unfree;
    platforms = lib.attrNames targets;
    mainProgram = "gwscli";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
