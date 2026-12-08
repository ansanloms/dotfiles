# JetBrains 公式の Kotlin Language Server (kotlin-lsp)。
# nixpkgs 未収録。
#
# 配布物は IntelliJ ベースのサーバ (bin/intellij-server) と JBR (JetBrains Runtime) の
# 同梱 tarball。bin/intellij-server は ELF、lib 配下に .so (rocksdbjni・filewatcher・
# jna・pty4j) を含むため autoPatchelfHook で ELF の依存を解決する。
#
# 同梱の JBR をそのまま使う。上流が同梱版でビルド・検証しており、vmoptions が
# JDK 24 以降のオプションを使うため、nixpkgs の JDK へ差し替えると起動しない恐れがある。
#
# バージョンを上げる場合 (dot_config/nix/kotlin-lsp/upgrade.sh が下記を自動で行う):
#   1. https://download.jetbrains.com/language-server/kotlin-server/<ver>/ 配下の tar.gz の
#      .sha256 を system ごとに取得し、SRI に変換して hashes を更新する。
#   2. version 文字列を更新する。
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  zlib,
}:

let
  version = "271.3588.0";

  # nix の system -> 配布物のファイル名の接尾辞。
  suffixes = {
    "x86_64-linux" = "";
    "aarch64-linux" = "-aarch64";
  };

  # system 別の hash (dot_config/nix/kotlin-lsp/upgrade.sh が書き換える)。
  hashes = {
    "x86_64-linux" = "sha256-AjLPlZ/1nhOMfOLoZlAYykYiytEIjWOqcn5bT2znNxc=";
    "aarch64-linux" = "sha256-oxg1dUkE+2KGqXS7QV7b3pcaGfuBZG/UMWAfV88z/1I=";
  };

  system = stdenv.hostPlatform.system;
  suffix = suffixes.${system} or (throw "kotlin-lsp: unsupported system ${system}");
in
stdenv.mkDerivation {
  pname = "kotlin-lsp";
  inherit version;

  src = fetchurl {
    url = "https://download.jetbrains.com/language-server/kotlin-server/${version}/kotlin-server-${version}${suffix}.tar.gz";
    hash = hashes.${system};
  };

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];

  buildInputs = [
    stdenv.cc.cc.lib
    zlib
  ];

  # 同梱 JBR の AWT / フォント / サウンド / スプラッシュ系ライブラリが要求する GUI 系の依存。
  # サーバは headless で動き、これらを読み込まないため解決せず無視する。
  autoPatchelfIgnoreMissingDeps = [
    "libX11.so.6"
    "libXext.so.6"
    "libXi.so.6"
    "libXrender.so.1"
    "libXtst.so.6"
    "libasound.so.2"
    "libfreetype.so.6"
    "libwayland-client.so.0"
    "libwayland-cursor.so.0"
    "libxkbcommon.so.0"
  ];

  installPhase = ''
    runHook preInstall
    mkdir -p $out/lib/kotlin-lsp
    cp -r . $out/lib/kotlin-lsp
    makeWrapper $out/lib/kotlin-lsp/bin/intellij-server $out/bin/kotlin-lsp
    runHook postInstall
  '';

  meta = {
    description = "Kotlin Language Server by JetBrains";
    homepage = "https://github.com/Kotlin/kotlin-lsp";
    license = lib.licenses.asl20;
    platforms = lib.attrNames suffixes;
    mainProgram = "kotlin-lsp";
    sourceProvenance = with lib.sourceTypes; [
      binaryNativeCode
      binaryBytecode
    ];
  };
}
