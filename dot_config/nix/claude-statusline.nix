# claude-statusline (Claude Code の statusLine レンダラ)。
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
  version = "0.1.1";

  targets = {
    "x86_64-linux" = "linux-x64";
    "aarch64-linux" = "linux-arm64";
  };

  hashes = {
    "x86_64-linux" = "sha256-29TWpBJ76Si8j2krR84f3jlch53GW1sjk4QmPKkVDpo=";
    "aarch64-linux" = "sha256-CJvmO0v2X+8eVI+L+E5hJlw71g8jI0QJIserlU9//sw=";
  };

  system = stdenv.hostPlatform.system;
  target = targets.${system} or (throw "claude-statusline: unsupported system ${system}");
in
stdenv.mkDerivation {
  pname = "claude-statusline";
  inherit version;

  src = fetchurl {
    url = "https://github.com/ansanloms/claude-statusline/releases/download/${version}/claude-statusline-${target}";
    hash = hashes.${system};
  };

  dontUnpack = true;

  dontFixup = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 $src $out/bin/claude-statusline
    runHook postInstall
  '';

  meta = {
    description = "Claude Code statusline renderer";
    homepage = "https://github.com/ansanloms/claude-statusline";
    license = lib.licenses.mit;
    platforms = lib.attrNames targets;
    mainProgram = "claude-statusline";
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
