# md2html (markdown を自己完結 HTML へ変換する CLI)。
#
# 配布物は Bun の standalone 実行ファイル。
# darwin は未検証。dontFixup で ad-hoc 署名も止まるため、署名の扱いを確認してから足す。
#
# Bun は起動時に /proc/self/exe で自分自身を読み、ファイル末尾の trailer から
# 埋め込みペイロードの位置を得る。patchelf や strip で書き換えると trailer の
# 位置がずれ、Bun がアプリを見つけられず素の Bun CLI にフォールバックする。
# そのため fixup を一切かけず raw バイナリのまま導入する。
#
# raw のため ELF インタプリタは配布時のままのパスを指す。システム側に glibc /
# ローダがある FHS 環境 (WSL の通常ディストリ等) で動く前提で、ローダを持たない
# 環境 (純 NixOS 等) では動かない。
#
# mermaid ブロックは初回利用時に jsdelivr から mermaid.min.js を取得し、
# $XDG_CACHE_HOME/md2html/ にキャッシュする。初回のみネットワークを使う。
{
  lib,
  stdenv,
  fetchurl,
}:

let
  version = "0.3.0";

  targets = {
    "x86_64-linux" = "bun-linux-x64";
    "aarch64-linux" = "bun-linux-arm64";
  };

  hashes = {
    "x86_64-linux" = "sha256-XldrjHijpCnV66qz453xNb3C7b+qJUaHYD+8KncmjWg=";
    "aarch64-linux" = "sha256-9RxJDhpainRqQCHKc6O791yaZetEZ1ySn2NXwp5AlUc=";
  };

  system = stdenv.hostPlatform.system;
  target = targets.${system} or (throw "md2html: unsupported system ${system}");
in
stdenv.mkDerivation {
  pname = "md2html";
  inherit version;

  src = fetchurl {
    url = "https://github.com/ansanloms/md2html/releases/download/${version}/md2html-${target}";
    hash = hashes.${system};
  };

  dontUnpack = true;

  dontFixup = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 $src $out/bin/md2html
    runHook postInstall
  '';

  meta = {
    description = "Convert markdown to self-contained HTML with shiki and mermaid";
    homepage = "https://github.com/ansanloms/md2html";
    license = lib.licenses.mit;
    platforms = lib.attrNames targets;
    mainProgram = "md2html";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
