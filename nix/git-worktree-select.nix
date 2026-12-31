# git-worktree-select (git worktree を fzf で選び、絶対パスを stdout へ出す shell スクリプト)。
{
  writeShellApplication,
  git,
  fzf,
  mdcat,
}:

writeShellApplication {
  name = "git-worktree-select";
  runtimeInputs = [
    git
    fzf
    mdcat
  ];
  text = builtins.readFile ./git-worktree-select/git-worktree-select.sh;
}
