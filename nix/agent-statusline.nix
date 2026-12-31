# agent-statusline (Claude Code の statusLine レンダラ)。
#
# Bun は起動時に /proc/self/exe で自分自身を読み、ファイル末尾の trailer から
# 埋め込みペイロードの位置を得る。patchelf や strip で書き換えると trailer の
# 位置がずれ、Bun がアプリを見つけられず素の Bun CLI にフォールバックする。
# そのため fixup を一切かけず raw バイナリのまま導入する。
#
# raw のため ELF インタプリタは配布時のままのパスを指す。システム側に glibc /
# ローダがある FHS 環境 (WSL の通常ディストリ等) で動く前提で、ローダを持たない
# 環境 (純 NixOS 等) では動かない。
{
  lib,
  stdenv,
  fetchurl,
}:

let
  version = "0.2.0";

  targets = {
    "x86_64-linux" = "linux-x64";
    "aarch64-linux" = "linux-arm64";
  };

  hashes = {
    "x86_64-linux" = "sha256-gSgncJ4zR7SnPKxJlDXeuHKU1zLwzWC/bmk09ckbvrU=";
    "aarch64-linux" = "sha256-awYO/R9HCNhg5R5MFvvMFvx+3UKxYCOcEB+H5YCbuqM=";
  };

  system = stdenv.hostPlatform.system;
  target = targets.${system} or (throw "agent-statusline: unsupported system ${system}");
in
stdenv.mkDerivation {
  pname = "agent-statusline";
  inherit version;

  src = fetchurl {
    url = "https://github.com/ansanloms/agent-statusline/releases/download/${version}/agent-statusline-${target}";
    hash = hashes.${system};
  };

  dontUnpack = true;

  dontFixup = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 $src $out/bin/agent-statusline
    runHook postInstall
  '';

  meta = {
    description = "Claude Code statusline renderer";
    homepage = "https://github.com/ansanloms/agent-statusline";
    license = lib.licenses.mit;
    platforms = lib.attrNames targets;
    mainProgram = "agent-statusline";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
