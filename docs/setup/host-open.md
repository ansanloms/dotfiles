# devcontainer からホスト (WSL) 側で `open` する

devcontainer の中で `open` を実行したとき、WSL 側の受け口に対象を渡し、Windows の既定ハンドラで開かせる手順。WSL 上では `open` が直接開く。

`open` は nix で配る実行ファイルで、`wslpath` の有無で経路を分ける。コンテナ (`wslpath` が無い) では、対象をホスト側のパスに直し、bind mount した FIFO に 1 行書く。受け口 (`host-open-listen`) は WSL 側の user unit (`host-open.service`) として常駐し、FIFO から読んだ値を `rundll32.exe` に渡す。

## 前提

dotfiles は適用済みとする。unit は chezmoi が `~/.config/systemd/user/host-open.service` に配る。コンテナ側にも nix profile を入れておく。

- `open` と `host-open-listen` は nix profile に入る。`just upgrade` で nix profile を更新してから使う (WSL 側とコンテナ側の両方)。
- コンテナのユーザと WSL のユーザの uid が一致していること。受け口はディレクトリを 700、FIFO を 600 で作るため、uid が違うと書けない。

## linger

再起動後にログインなしで user unit を動かすには linger が要る。手順は [claude-remote-control.md](claude-remote-control.md) の「linger」と同じ。

## 有効化

```sh
systemctl --user daemon-reload
systemctl --user enable --now host-open.service
```

受け口は起動時に `~/.local/state/host-open/open.fifo` を作る。

## devcontainer 側の mount

FIFO ではなくディレクトリを bind mount する。FIFO を直接 mount すると、受け口が FIFO を作り直したときにコンテナ側が古い実体を掴む。

mount を足す前に「有効化」を済ませる。mount 元のディレクトリは受け口が起動時に作る。

`devcontainer.json` の `mounts` に 1 エントリ足す。

```json
"mounts": [
  "source=${localEnv:HOME}/.local/state/host-open,target=/home/<コンテナのユーザ>/.local/state/host-open,type=bind"
]
```

`<コンテナのユーザ>` はコンテナ内のユーザ名に読み替える。`XDG_STATE_HOME` を変えている場合は、その配下の `host-open` を mount する。

## 確認

WSL 側で受け口の状態を見る。

```sh
systemctl --user is-active host-open.service
journalctl --user -u host-open.service
```

コンテナ側で開く。

```sh
open https://example.com
open .
```

## 停止と削除

```sh
systemctl --user disable --now host-open.service
```

## 制約

- 受け口は受けた値を検査しない。コンテナ内のプロセスは、Windows 側で任意のファイル・URL を開ける。bind mount 上の実行ファイルも起動できる。
- 返事の経路が無い。WSL 側で開くのに失敗しても、コンテナ側の `open` は成功で返る。失敗は受け口のログ (`journalctl`) に出る。
- ホスト側のパスが WSL の `/` と別のファイルシステム (`/mnt/c` 等) にある bind mount は変換できない。
- WSL でもコンテナでもない linux では、`xdg-open` があればそれに渡す。コンテナで mount を忘れていて `xdg-open` が入っている場合も同じ経路に入り、mount の案内は出ない。
