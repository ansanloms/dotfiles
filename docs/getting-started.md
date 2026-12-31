# 導入

この dotfiles を新しい環境へ導入する手順。

OS ごとの初期設定は、[README.md](../README.md) の一覧にある手順で先に済ませる。

Windows と Android の Termux には配らないため、手順はそれぞれ [setup/windows.md](setup/windows.md) と [setup/termux.md](setup/termux.md) にある。

## 方針

- リポジトリは Linux 側のファイルシステムに置き、`~/dev/<service>/<owner>/<repo>` の構成で clone する (例: `~/dev/github.com/ansanloms/dotfiles`)。

## 導入手順

### 1. Nix を導入する

[公式 installer](https://nixos.org/download/) を multi-user/daemon モードで使う。installer の取得に curl を使うため、無い環境では OS のパッケージマネージャで先に入れる。

```sh
curl --proto '=https' --tlsv1.2 -L https://nixos.org/nix/install | sh -s -- --daemon
```

公式 installer は flakes を有効化しないため、システム側で有効にする (次手順の `nix run` に必要)。

あわせて、`~/.config/nix/nix.conf` の `extra-substituters` が無視されないよう trusted-users を設定する。

```sh
sudo tee -a /etc/nix/nix.conf <<EOF
extra-experimental-features = nix-command flakes
extra-trusted-users = $USER
EOF
sudo systemctl restart nix-daemon
```

シェルを開き直し、flakes の有効化と daemon 経由の実行を確認する。

```sh
nix run nixpkgs#hello
```

インストーラ同梱の nix はブートストラップ用。普段使いの nix client は `packages.nix` で nixpkgs 版を導入しており、`~/.nix-profile/bin` が daemon profile (`/nix/var/nix/profiles/default/bin`) より PATH で優先されるため、profile 導入後はそちらが使われる。

daemon 側の nix を更新したい場合は `sudo -i nix upgrade-nix` を使う (普段の更新は client 側で完結するため頻度は低い)。

> [!WARNING]
>
> インストーラ配布バイナリは同梱 libgit2 が古く (1.9.2 < 1.9.4)、`worktree.useRelativePaths = true` で worktree を作ると刻まれる `extensions.relativeWorktrees` のあるリポジトリを git fetcher が開けない。nixpkgs 版の nix は nixpkgs の libgit2 (1.9.4 以降) にリンクするため、この問題を回避できる。

### 2. clone する

```sh
mkdir -p ~/dev/github.com/ansanloms
nix run nixpkgs#git -- clone https://github.com/ansanloms/dotfiles.git ~/dev/github.com/ansanloms/dotfiles
```

### 3. 設定とパッケージを導入する

設定ファイルとフォントも home-manager が配る。初回は `~/.config/nix/nix.conf` がまだ無いので、`extra-substituters` が効くようリポジトリの `nix.conf` を直接読ませる。

```sh
NIX_USER_CONF_FILES=~/dev/github.com/ansanloms/dotfiles/dot_config/nix/nix.conf nix run home-manager/master -- switch --flake ~/dev/github.com/ansanloms/dotfiles#$USER --impure
```

chezmoi で設定を配った環境は、展開先に実ファイルが残っているため、次の順で移行する。

1. `~/.config/nvim/lazy-lock.json` をリポジトリの `dot_config/nvim/` へ移す。`~/.config/nvim/lua/` の `work.lua`・`temp.lua` があれば同じく移す。
2. 次を消す。skill は `.nix-managed` の無い既存ディレクトリがあると同期されず、unit は古いファイルが検索順で優先される。

   ```sh
   rm -rf ~/.claude/skills/review-loop ~/.agents/skills/review-loop
   rm -f ~/.config/systemd/user/host-open.service ~/.config/systemd/user/claude-rc@.service
   ```

3. 衝突する既存ファイルを `*.hm-bak` に退避して switch する。

   ```sh
   home-manager switch --flake ~/dev/github.com/ansanloms/dotfiles#$USER --impure -b hm-bak
   ```

4. 確認後に `*.hm-bak` と `~/.local/share/fonts` 直下の旧フォントを消す。

消した unit を有効にしていた場合は、[host-open](setup/host-open.md)・[Remote Control](setup/claude-remote-control.md) の「有効化」をやり直す。

`nix profile add` で導入した環境は、3 の前にビルドが通ることを確かめてから旧エントリを外し、3 の `home-manager` は `nix run home-manager/master --` に読み替える。同じファイルを持つ 2 つの profile 要素が衝突して switch が失敗するためである。remove の後に switch が失敗するとログインシェルの zsh が profile から消えて新しい端末を起動できなくなる。そのときは、開いたままのシェルから `/nix/var/nix/profiles/default/bin/nix profile rollback` を実行して戻す。

```sh
nix build ~/dev/github.com/ansanloms/dotfiles#homeConfigurations.$USER.activationPackage --impure --no-link
nix profile remove nix
```

### 4. Agent Skills を導入する

リポジトリ直下で実行する。

```sh
just sync-skills
```

skill は `~/.claude/skills/<name>` と `~/.agents/skills/<name>` へコピーで配置する。skill の実行時の依存 (`node_modules` など) は nix では入れず、skill が自分で用意する。skill が `.gitignore` に挙げたファイルは同期で消さない。

配置した skill のディレクトリには `.nix-managed` というファイルを置く。中身は `<input 名>:<path>` で、取得元ごとに異なる。この印は同期元 (`~/.nix-profile/share/agent-skills`) から無くなった skill を掃除するときに、消してよいディレクトリを見分けるためのものである。`packages.nix` から外した skill は、印があるので次の同期で消える。同期元に無い名前のディレクトリは、印が無ければ触れない (`synced` など)。同期元にある skill と同名の symlink と、同名で印の無いディレクトリやファイルは、上書きせずに警告を出して飛ばす。

### コーディングエージェントの共通設定

行動原則・口調・開発手順・review-loop は `dot_agents/` で編集する。`just upgrade` で Claude Code と Codex (既定の `~/.codex/AGENTS.md`) に反映し、新しいセッションを開く。ほかのツールには起動時の指示で「`~/.agents/AGENTS.md` を読み、参照先のルールに従う」と指定する。ホームのファイルを読める環境が必要。

Codex では `$review-loop` で手順を指定できる。

Neovim から Claude / Codex のセッションへ選択範囲などを送信する前に、Zellij の左側にあるセッション一覧から送信先のチャットを開いておく。

## フォント

フォントは次を使う。

- Moralerspace: Monaspace と IBM Plex Sans JP などを合成したプログラミング向けフォントで、SIL Open Font License 1.1。出典: [yuru7/moralerspace](https://github.com/yuru7/moralerspace)
- Source Han Sans JP: 源ノ角ゴシックの日本語サブセット OTF で、SIL Open Font License 1.1。出典: [adobe-fonts/source-han-sans](https://github.com/adobe-fonts/source-han-sans)

Moralerspace HWJPDOC は nixpkgs のパッケージ (`moralerspace-hwjpdoc`) から home-manager が `~/.local/share/fonts` に配り、版は nixpkgs の更新に追従する。反映されなければ `fc-cache` を実行する。

Source Han Sans は Linux では配らない。

## 更新

通常の更新ではリポジトリ直下で `just upgrade` を実行する。

```sh
git pull --ff-only
just upgrade
```

`just upgrade` は `git pull` を実行しないので、リモートの変更は事前に手動で取り込む。

flake input (skill の取得元を含む) は Dependabot が PR を出して `flake.lock` を上げる。PR をマージして pull したあとは `just upgrade` で足りる。手元で上げたい input があるときは、`nix flake update <input 名>` でその input だけを上げて `just upgrade` を実行する。input 名を省くと全 input が上がる。`flake.nix` の input を変えたときは、`nix flake lock` を実行して `flake.lock` を更新してから `just upgrade` を実行する。

### skill の管理

skill を足す・外すときは `packages.nix` の `agent-skill` の行を足す・消す。取り出し元のディレクトリに `SKILL.md` が無いと `nix build` が失敗する。

repo を足すときは、`flake.nix` に `skills-<名前>` の input を 1 行足し、`flake.lock` に載せてから、`packages.nix` に行を足す。input に無い名前を `packages.nix` に書くと、input の追加を促すメッセージで評価が失敗する。
