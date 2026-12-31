# JetBrains 公式の Kotlin Language Server (kotlin-lsp)。
# nixpkgs 未収録。
#
# 配布物は ELF と .so を含むため autoPatchelfHook で依存を解決する。
#
# 同梱の JBR をそのまま使う。上流が同梱版でビルド・検証しており、vmoptions が
# JDK 24 以降のオプションを使うため、nixpkgs の JDK へ差し替えると起動しない恐れがある。
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  zlib,
}:

let
  version = "271.6135.0";

  suffixes = {
    "x86_64-linux" = "";
    "aarch64-linux" = "-aarch64";
  };

  hashes = {
    "x86_64-linux" = "sha256-4EB7WL2UYi2tbOuHUssUa5cP2qEu5uqNNNNqGx+f0I0=";
    "aarch64-linux" = "sha256-J1dT8WnEbFltCcquRIWAd7YlpX4WTd6lJzRBt/14M1M=";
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
