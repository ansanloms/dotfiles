# Worktree

メインの worktree (clone 直下) のブランチを切り替えずに、タスクを別ブランチの worktree へ隔離するためのルール。ファイルを変更する作業だけでなく、別ブランチを対象にする読み取り専用の調査にも適用する。

本ルールは「いつ worktree へ隔離するか」の判断と、worktree の配置先 (`<base>`) の供給を定める。これらは呼び出し側 (本ルール) の責務とする。worktree の作成・ローカル設定の持ち込み・branch description の設定と更新といった具体手順は `worktree` skill に委譲する。

## 原則

- メインの worktree (clone 直下) が今いるブランチを切り替えない。別のブランチが要る作業 (ファイル変更のために専用ブランチを新規に切る場合、既に main から切られた別ブランチを読み取り専用で調べる場合) は、そのブランチを worktree でチェックアウトして行う。
- メインの worktree が現在いるブランチに対する読み取りのみの調査・質問への回答・情報収集には worktree は不要。
- 既に当該タスク専用の worktree 上にいる場合は新規に切らず、その worktree で続行する。

## 片付け

片付けには本ルールを優先し、`worktree` skill の片付け手順は使わない。merge コマンドでの自動削除は避ける。

1. マージ報告を受けたタスクについて、対象の worktree とブランチを確認する。未コミットの変更・未追跡ファイル・未統合のコミットがあれば、削除せずユーザに確認する。
2. メインの worktree から `git worktree remove <path>` を実行し、成功したら `git branch -d <branch>` を実行する。失敗したら停止し、強制削除しない。

## worktree skill がない場合

`git worktree add` で作成し、`git config` で branch.<branch>.description に目的・status・todo・PR URL を記録する。

## worktree 配置先 (base) の供給

`worktree` skill は worktree を置くベースディレクトリ (`<base>`) を呼び出し側から受け取る前提で動く。配置先の決定と、それが `git status` を汚さない保証は呼び出し側 (本ルール) の責務とし、skill は関与しない。

- `<base>` はリポジトリ内の `.worktrees/` とする。`<main>` をメインの worktree (clone 直下) の絶対パスとすると、`<base>` は `<main>/.worktrees` になる。各 worktree は `<base>/<name>` に作られる (`<name>` は skill が決める)。
- `.worktrees/` はグローバル gitignore (`~/.config/git/ignore` の `**/.worktrees/*`) で除外済みのため、リポジトリ内に置いてもメインの `git status` を汚さない。

## 実行手順

- 上記「原則」で worktree への隔離が必要と判断した場合、worktree の用意 (作成 + ローカル設定の持ち込み + branch description 設定) は `worktree` skill に委譲する。「worktree 配置先 (base) の供給」で定めた `<base>` = `<main>/.worktrees` を絶対パスで渡す。理由: どの cwd から実行しても所定のディレクトリへ確実に置くため。
- 渡した `<base>` を使った worktree 操作の具体手順 (`git worktree add` の送り方、`.worktreeinclude` によるローカル設定の持ち込み、branch description の書式・確認方法、対話セレクタを使わないこと) は `worktree` skill に従う。
- branch description は worktree の不変条件として常に設定しておく。書式・確認方法は skill に従う。
  - worktree を新規に用意したときは、着手前に設定する。既存ブランチに description が既にあればそれを使い、無ければその場で設定してから着手する。
- 作業の節目 (todo 項目の完了・方針転換・中断・再開・PR 作成) が来たら、その場で branch description の status・todo を更新する。手順は skill の「更新」節に従う。
