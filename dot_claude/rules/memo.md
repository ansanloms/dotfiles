# 一時ファイルの置き場所

エージェントが作業中に作る一時ファイルの置き場所を定めるルール。

## ユーザに見せるファイル

- MUST: ユーザに見せるための一時ファイル (試聴用の音声・比較用の出力等) は、作業中のリポジトリの `.memo/` 配下に置く。理由: ジョブの一時フォルダ (`$CLAUDE_JOB_DIR/tmp`) はユーザの手元から遠く、開きにくい。
  - 隔離 worktree で作業している間も、メインの worktree (clone 直下) の `.memo/` に置く。理由: worktree 側に置いたファイルは、マージ後の片付け (`git worktree remove --force`) で worktree と一緒に消える。
  - リポジトリの外で作業している場合は、cwd の `.memo/` に置く。
- `.memo/` はグローバル gitignore (`~/.config/git/ignore` の `**/.memo/**/*`) で除外済みのため、リポジトリ内に置いても `git status` を汚さない。
- MUST: plan mode の間は `.memo/` へ書かない。見せるファイルは承認の後に置く。理由: plan mode は承認前の書き込みを止めるためにある (dev-workflow ルール)。

## ユーザに見せないファイル

- スクリプト・中間出力等、ユーザに見せないファイルは `$CLAUDE_JOB_DIR/tmp` に置く。`CLAUDE_JOB_DIR` が設定されていなければ `mktemp -d` の結果に置く。
