{
  # skill の取得元。メインの flake (../flake.nix) が path:./agent-skills として参照し、
  # 固定は ../flake.lock が持つ。このディレクトリに flake.lock は作らない。
  # input を足す・消す・rev を書き換えた後は、`nix flake update --flake path:dot_config/nix agent-skills` を実行する。
  # 検査は、packages.nix が使っている input のうち URL が github:<owner>/<repo>/<40 桁の rev> の形のものに限る。
  # その形なら、rev を書き換えて実行し忘れると評価が失敗する (agent-skills.nix の検査)。
  inputs = {
    # 自分の repo は既定ブランチに追従し、CI の flake 更新で上がる。
    ansanloms-skills = {
      url = "github:ansanloms/skills";
      flake = false;
    };
    # 他人の repo は rev で固定する。上げるときは上流の差分を読んでから rev を書き換える。
    mizchi-skills = {
      url = "github:mizchi/skills/672a5b282ab736e8cd7468094918b439f82f3918";
      flake = false;
    };
    yomiyasu = {
      url = "github:nanaism/yomiyasu/3979c750b5e1fe9892bd47bb354f0fb51d534ff2";
      flake = false;
    };
  };

  outputs = inputs: { sources = builtins.removeAttrs inputs [ "self" ]; };
}
