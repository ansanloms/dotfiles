# nvim 連携

zellij セッション内で起動している nvim は `/tmp/nvim-<セッション名>.sock` で listen している (`~/.config/zellij/layouts/default.kdl` 参照。dotfiles の source は `dot_config/zellij/layouts/default.kdl.tmpl`)。この socket 経由で nvim を遠隔操作し、作業結果を隣ペインの nvim に流し込む。適用主体はメインループのみで、subagent には適用しない。理由: ユーザへの提示はメインループの責務である (dev-workflow ルール)。

本ルールは nvim で開く場面の判断、socket の解決 (導出 + 発見 + 絞り込み)、生存確認を定める。これらは呼び出し側 (本ルール) の責務とする。

## 前提条件

- 生きている nvim socket が 1 つ以上見つかる場合に本ルールを適用する。見つからない場合と、「socket の解決手順」の attach 判定で候補が 0 個になった場合のみ、通常のコンソール出力にフォールバックする。エラーで作業を止めない。
- socket の有無は下記「socket の解決手順」を実行した結果で判定する。
- バックグラウンドジョブでは `ZELLIJ_SESSION_NAME` を信用しない。理由: ジョブの shell は常駐の claude daemon 配下で動き、env のセッション名が現在ユーザの見ているセッションを指す保証が無い。

## nvim で開く場面

前提条件を満たす場合、次の場面ではコンソールに出力せず nvim で開く。

- ユーザにファイルを参照させる場面。コンソールに内容を貼り付けない。
- コマンド実行結果や調査結果等、長文の出力をユーザに見せる場面。
- plan mode で plan を書き終えたとき。`ExitPlanMode` を呼ぶ前に開く。理由: `ExitPlanMode` はユーザが承認または却下するまで返らないため、呼んだ後に開いても承認の判断材料にならない。

## socket の解決手順

候補は必ず `[ -S "$sock" ]` (socket として存在) と `nvim --server "$sock" --remote-expr 'has("nvim")'` の両方で確認する。後者は live な nvim が応答するかを見るもので、exit 0 かつ標準出力が `1` のときのみ live とみなす。エラー・非 0・出力欠落はすべて live でない扱いにする。理由: `[ -S ]` だけだと、crash 後に残った stale な socket ファイルも live と判定してしまう。

解決手順中の `nvim --server`・`zellij action` 呼び出しにはすべて `timeout 5` を付け、判定コマンドはリトライしない (1 回の結果で確定する)。失敗の扱いはコマンドの系統によって逆になる。生存確認・cwd 取得に使う `nvim --server` 呼び出しが失敗したら、その候補を外す。理由: 応答しない nvim は送信先に使えない。attach 判定に使う `zellij action` が失敗したら、判定不能として候補に残す。

1. 環境判定: `CLAUDE_JOB_DIR` が設定されている (バックグラウンドジョブ) 場合は手順 2 をスキップして手順 3 へ進む。
2. 導出 (フォアグラウンドのみ): `sock="/tmp/nvim-${ZELLIJ_SESSION_NAME}.sock"`。これが冒頭の 2 条件で live ならそれを使う。
3. 発見: `ls /tmp/nvim-*.sock` で実体を探し、冒頭の 2 条件 (`[ -S ]` + `has("nvim")`) をこの段で各実体に適用し、live なものを候補にする。手順 2 で live でなかった socket は再判定せず、live でないものとして扱う。
4. 候補数で分岐する。
   - 0 個 (live なし): 前提条件を満たさない。コンソール出力へフォールバックする。
   - 1 個: それを使う。
   - 2 個以上: 次の順で絞り込む。
     1. attach 判定: socket 名からセッション名を取り (`/tmp/nvim-<セッション名>.sock`)、`env -u ZELLIJ ZELLIJ_SESSION_NAME=<セッション名> timeout 5 zellij action list-clients` を実行する。
        - 出力にヘッダ行しか無い (client が 1 つも attach されていない = ユーザから見えていない) セッションは候補から外す。コマンドが失敗した候補は判定不能として残す。
        - この絞り込みで 0 個になったらコンソール出力へフォールバックする。理由: ユーザはどの nvim も見ていない。
        - 1 個になったらそれを使う。
     2. cwd 絞り込み: まだ複数なら、各 socket の cwd を `nvim --server "$sock" --remote-expr 'getcwd()'` で引き、照合基準に対応する socket だけを残す。1 個に絞れたらそれを使う。
        - 照合基準は現在作業中のプロジェクトのメイン worktree (clone 直下) のルートのみとする。隔離 worktree 内で作業中も同じで、`git worktree list --porcelain` の先頭 `worktree` 行で取得する。
        - 「対応する」とは、socket の cwd が照合基準と同一、または一方が他方の配下にあることを指す。配下の判定はパス区切り境界で行う (`<parent>/` で始まるかで比較する。例: `/home/u/proj-backup` は `/home/u/proj` の配下ではない)。
     3. ユーザ確認: 対応が一意に定まらない場合は、起動時刻や socket 名等の弱い基準でエージェントが勝手に選ばず、どのセッションを使うかユーザに確認する。どの socket も対応しない場合も、複数が対応する場合も、一意に定まらない場合に含まれる。
        - 同一プロジェクトを複数セッションで開いている状態は想定内で、ユーザに確認することを期待挙動とする。
        - 禁止対象はエージェント自身による自動選択である。候補の識別のために socket 名・cwd・attach 判定で得た focused pane のコマンド (`RUNNING_COMMAND` 列。client 行が複数あるセッションは全行) を提示するのは構わない。提示には手順 4-1 で得た出力をそのまま再利用し、再実行しない。

## 実行手順

- socket の解決 (環境判定 → 導出 → 発見 → 生存確認 → 複数時の絞り込み) は呼び出し側である本ルールが行う。「socket の解決手順」で得た live な絶対パスを `nvim-remote` skill に渡して操作させる。
- 渡した socket パスでの nvim 操作の具体手順は `nvim-remote` skill に従う。skill は socket の解決・生存確認・フォールバック判断には関与しない。
