# Claude Code Remote Control の常駐

サーバで Claude Code の Remote Control を常駐させ、外出先 (スマホの Claude アプリや claude.ai/code) から、そのサーバの repo で新しいセッションを始められるようにする手順。新しいセッションを受けられるのは `claude remote-control` のサーバモードだけで、サーバモードは起動したディレクトリ単位で動く。新規セッションのカレントディレクトリはサーバモードを起動したディレクトリになる。

常駐には systemd の user テンプレート unit (`claude-rc@.service`) を使う。出典は [Remote Control の公式ドキュメント](https://code.claude.com/docs/en/remote-control) と systemd.unit(5)。

## 前提

dotfiles は適用済みとする。unit は chezmoi が `~/.config/systemd/user/claude-rc@.service` に配る。

claude.ai のフルログインが必須で、`claude auth login` で行う。`claude setup-token` のトークンや API キーでは動かない。

```sh
claude auth login
```

## repo の trust

trust はディレクトリ単位で、親ディレクトリからは継承されない。常駐させる repo ごとに、端末でその repo に入り `claude` を 1 回開いて trust を通す。

```sh
cd ~/dev/<repo のパス>
claude
```

未信頼のディレクトリで端末なしに起動すると `Workspace not trusted` で exit 1 になる。trust を通す前に enable すると、unit が 30 秒ごとに失敗し続ける。

## linger

再起動後にログインなしで user unit を動かすには linger が要る。

```sh
loginctl enable-linger "$USER"
```

## 有効化

インスタンス名は `systemd-escape --path` で作る。

```sh
systemctl --user daemon-reload
systemctl --user enable --now "$(systemd-escape --template claude-rc@.service --path "$HOME/dev/<repo のパス>")"
```

## 確認

```sh
systemctl --user status 'claude-rc@*'
journalctl --user -u "<unit 名>"
```

`<unit 名>` は有効化で使ったインスタンス名 (`systemd-escape` の出力) を指す。Remote Control の接続先の一覧には `<ホスト名>/<repo 名>` の名前で出る。

## 停止と削除

```sh
systemctl --user disable --now "<unit 名>"
```

## 制約

- 同じディレクトリでサーバモードを 2 つは起動できない。端末で手動起動した `claude remote-control` が残っていると、`This folder is already served by a terminal claude remote-control on this device` で拒否され、unit は失敗する。
- ネットワークの切断が約 10 分続くとサーバモードは終了する。unit は `Restart=always` のため、30 秒後に再起動する。
