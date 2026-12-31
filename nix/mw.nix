# mw (markwhen の CLI)。
# nixpkgs の mw は 2023-08-04 のソースで、`#` 見出しの section を解釈しない。
# 上流は npm への公開とタグ付けが止まっているので、GitHub の rev を固定してビルドする。
# 上げる手順: `rev` を上流 main のコミットに変え、`hash` と `npmDepsHash` を `lib.fakeHash` にして
# ビルドし、エラーに出たハッシュで置き換える。`version` の日付も合わせる。
# 外す条件: nixpkgs の mw が現行記法 (`#` 見出しの section) を解釈する版へ上がったら、
# このファイルと flake.nix の overlay の mw の項目を削除する。
{
  lib,
  fetchFromGitHub,
  buildNpmPackage,
}:

buildNpmPackage rec {
  pname = "mw";
  version = "1.2.4-unstable-2026-07-23";

  src = fetchFromGitHub {
    owner = "mark-when";
    repo = "mw";
    rev = "fc1accbd8bc8cbd483de3100bb74adb8a470b24e";
    hash = "sha256-zeUgA55FaIuEsgFhKhiBt5djg54YJFgs36Av68+wz04=";
  };

  npmDepsHash = "sha256-JReGeqMS3iFIIZC+iGjrTQoUqqzzTuKR731JppMMTJo=";

  # usage メッセージの `$0` (index.js になる) をコマンド名に置き換える。
  postPatch = ''
    substituteInPlace src/index.ts --replace-fail \
      '.usage("$0' '.usage("mw'
  '';

  meta = {
    changelog = "https://github.com/mark-when/mw/blob/${src.rev}/CHANGELOG.md";
    description = "Markwhen CLI";
    homepage = "https://github.com/mark-when/mw";
    license = lib.licenses.mit;
    longDescription = ''
      Markwhen is an interactive text-to-timeline tool. Write markdown-ish text and it gets converted into a nice looking cascading timeline.
    '';
    mainProgram = "mw";
  };
}
