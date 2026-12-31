# gwscli (Google Workspace の公式 CLI)。
# nixpkgs 未収録 (nixpkgs の gws は別物で、コミュニティ管理の googleworkspace/cli)。
#
# 配布物は静的リンクかつ strip 済みの ELF で fixup の対象が無いため、raw バイナリのまま導入する。
#
# 上流は https://dl.google.com/workspace-cli/<platform>/gwscli を上書きして配る。
# 版付き URL もチェックサム一覧も無いため、version は x86_64 バイナリの
# Last-Modified の日付から作った 0-unstable-YYYY-MM-DD を使う。
#
# 上流が更新されると fetchurl の hash が合わなくなる (dot_config/nix/gwscli/upgrade.sh で更新する)。
#
# 本体のライセンス表記は無く、ソースも非公開で、利用は Google APIs Terms of
# Service に従う。そのため unfree として扱う。
{
  lib,
  stdenv,
  fetchurl,
}:

let
  version = "0-unstable-2026-12-17";

  targets = {
    "x86_64-linux" = "linux";
    "aarch64-linux" = "linux_arm64";
  };

  hashes = {
    "x86_64-linux" = "sha256-DfUjBIlJinOYP94/FnEGjoAb7iHvk/xk3G4YbJAvAVA=";
    "aarch64-linux" = "sha256-700lZci+ZOGKx9BWAdlqzhIHXfKBrPalXlW0jlSJ+84=";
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

  dontUnpack = true;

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
