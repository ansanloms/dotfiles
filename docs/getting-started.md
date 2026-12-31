# 導入

この dotfiles を新しい環境へ導入する手順。

Windows 端末そのものの整備 (アプリの導入・WSL の作成・Windows 側での chezmoi の設定) は [setup/windows.md](setup/windows.md)、Arch Linux の共通の初期設定は [setup/archlinux.md](setup/archlinux.md)、Ubuntu の共通の初期設定は [setup/ubuntu.md](setup/ubuntu.md)、WSL 固有の手順は [setup/wsl-archlinux.md](setup/wsl-archlinux.md)、Claude Code Remote Control の常駐は [setup/claude-remote-control.md](setup/claude-remote-control.md)、devcontainer からホスト側で `open` する手順は [setup/host-open.md](setup/host-open.md) にある。Android の Termux では Nix を使わないため、手順は [setup/termux.md](setup/termux.md) にある。

## 方針

- リポジトリは Linux 側のファイルシステムに置き、`~/dev/<service>/<owner>/<repo>` の構成で clone する (例: `~/dev/github.com/ansanloms/dotfiles`)。
- 設定は [chezmoi](https://www.chezmoi.io/) で配り、コマンド類は原則すべて Nix flake (home-manager) で入れる。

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

### 3. chezmoi で設定を配る

chezmoi 自身の設定 `~/.config/chezmoi/chezmoi.toml` は、リポジトリ直下の `.chezmoi.toml.tmpl` から `chezmoi init` が生成する。

source に `.git` があるので clone はされず、config の生成だけ行われる。

```sh
nix run nixpkgs#chezmoi -- --source ~/dev/github.com/ansanloms/dotfiles init
```

生成後は `--source` 無しでよい。差分を確認して適用する。

```sh
nix run nixpkgs#chezmoi -- diff
nix run nixpkgs#chezmoi -- apply
```

### 4. パッケージを導入する

`dot_config/nix/` の flake で定義したパッケージを home-manager で導入する。

```sh
nix run home-manager/master -- switch --flake ~/.config/nix#$USER --impure
```

`nix profile add` で導入済みの環境は、次の順で移行する。同じファイルを持つ 2 つの profile 要素が衝突して switch が失敗するため、旧エントリを先に外す。remove の後に switch が失敗するとログインシェルの zsh が profile から消えて新しい端末を起動できなくなるので、外す前にビルドが通ることを確かめる。switch が失敗したときは、開いたままのシェルから `/nix/var/nix/profiles/default/bin/nix profile rollback` を実行して戻す。

```sh
chezmoi apply
nix build ~/.config/nix#homeConfigurations.$USER.activationPackage --impure --no-link
nix profile remove nix
nix run home-manager/master -- switch --flake ~/.config/nix#$USER --impure
```

### 5. Agent Skills を導入する

リポジトリ直下で実行する。

```sh
just sync-skills
```

`agent-skill` と `agent-skills-sync` は `skills-ansanloms` の input (ansanloms/skills) の `nix/` ディレクトリにあり、`dot_config/nix/flake.nix` が取り込む。skill は `~/.claude/skills/<name>` と `~/.agents/skills/<name>` へコピーで配置する。入れる skill は `dot_config/nix/packages.nix` の `(agent-skill "<input 名>" "<path>")` の行で 1 件ずつ宣言する。取得元は `dot_config/nix/flake.nix` の `skills-*` の input で、rev と hash は `dot_config/nix/flake.lock` に持つ。skill の実行時の依存 (`node_modules` など) は nix では入れず、skill が自分で用意する。skill が `.gitignore` に挙げたファイルは同期で消さない。

配置した skill のディレクトリには `.nix-managed` というファイルを置く。中身は `<input 名>:<path>` で、取得元ごとに異なる。この印は同期元 (`~/.nix-profile/share/agent-skills`) から無くなった skill を掃除するときに、消してよいディレクトリを見分けるためのものである。`packages.nix` から外した skill は、印があるので次の同期で消える。同期元に無い名前のディレクトリは、印が無ければ触れない (`review-loop` や `synced` など)。同期元にある skill と同名の symlink と、同名で印の無いディレクトリやファイルは、上書きせずに警告を出して飛ばす。

### コーディングエージェントの共通設定

行動原則・口調・開発手順・review-loop は `dot_agents/` で編集する。`chezmoi apply` で Claude Code と Codex (既定の `~/.codex/AGENTS.md`) に反映し、新しいセッションを開く。ほかのツールには起動時の指示で「`~/.agents/AGENTS.md` を読み、参照先のルールに従う」と指定する。ホームのファイルを読める環境が必要。

Codex では `$review-loop` で手順を指定できる。レビューの level は確認項目の範囲を表す。独立した担当を使えない場合は自己レビューになる。

新規の worktree は Codex では `.codex/worktrees/`、Claude Code では `.claude/worktrees/`、その他のツールでは `.worktrees/` に置く。既存の worktree は移動しない。

Zellij の左側では Claude と Codex がそれぞれセッション一覧を開く。初期表示は Claude。右上の Neovim からは `Ctrl+Space` → `p` → `h` で左に移動し、`j` で Codex、`k` で Claude に切り替える。`Esc` でペイン操作モードを抜ける。

Neovim から送信する前に、送信先の一覧からチャットを開いておく。`Ctrl+Space` → `p` → `l` → `Esc` で Neovim に戻ると、`<Leader>as` と `<Leader>ap` の送信先は同じタブで展開中のエージェントになる。

## フォント

フォントは次の 2 つを使う。

- Moralerspace: Monaspace と IBM Plex Sans JP などを合成したプログラミング向けフォントで、SIL Open Font License 1.1。出典: [yuru7/moralerspace](https://github.com/yuru7/moralerspace)
- Source Han Sans JP: 源ノ角ゴシックの日本語サブセット OTF で、SIL Open Font License 1.1。出典: [adobe-fonts/source-han-sans](https://github.com/adobe-fonts/source-han-sans)

導入は chezmoi に任せる。`chezmoi apply` が `.chezmoiexternal.toml` に従って各フォントの zip を取得し、OS ごとのユーザーフォントディレクトリへ展開する。管理者権限は要らない。

| OS      | 展開先                                   | 補足                                                                                          |
| ------- | ---------------------------------------- | --------------------------------------------------------------------------------------------- |
| Linux   | `~/.local/share/fonts`                   | fontconfig の既定設定が見るディレクトリ。反映されなければ `fc-cache` を実行する。             |
| macOS   | `~/Library/Fonts`                        | この repo では未検証。                                                                        |
| Windows | `%LOCALAPPDATA%\Microsoft\Windows\Fonts` | 続けて `run_onchange_after_register-fonts.ps1` が HKCU の Fonts キーへ登録する。              |
| Termux  | `~/.termux/font.ttf`                     | Krypton の Regular のみ。続けて `run_onchange_after_reload-termux-font.sh` が再読み込みする。 |

バージョンはフォントごとに `.chezmoiexternal.toml` の `url` と `checksum.sha256` の 2 箇所で固定している。GitHub Actions の `font-bump` workflow が毎週 latest release を見て 2 箇所を書き換え、展開を検証したうえで main にコミットする。各機では `chezmoi apply --refresh-externals` で取り直す。

手動で上げるときは新しい zip の SHA-256 を `Get-FileHash -Algorithm SHA256 <zip>` (PowerShell) または `sha256sum <zip>` で求め、同じ 2 箇所を書き換える。

## 更新

通常の更新ではリポジトリ直下で `just upgrade` を実行する。

```sh
git pull --ff-only
just upgrade
```

`just upgrade` は `chezmoi apply`、`home-manager switch --flake ~/.config/nix#$USER --impure`、`just sync-skills` を順に実行する。`git pull` は実行しないので、リモートの変更は事前に手動で取り込む。引数は `chezmoi apply` へ渡すので、`just upgrade --force` は `chezmoi apply --force` となり、上書きの確認なしで適用する。flake input の手動更新は `just upgrade` の対象外で、次の個別コマンドを使う。

```sh
# chezmoi 管理分の差分確認と適用
chezmoi diff
chezmoi apply

# パッケージ定義 (packages.nix / *.nix / flake.lock) の変更を反映し、skill を配置する。先に chezmoi apply で届ける
chezmoi apply
home-manager switch --flake ~/.config/nix#$USER --impure
just sync-skills

# flake input (nixpkgs / llm-agents / skill の取得元) を更新 (リポジトリ直下が cwd の前提)。手元へ反映するには、続けて上の chezmoi apply から just sync-skills までを実行する
nix flake update --flake path:dot_config/nix
chezmoi apply
```

skill は `home-manager switch` で `~/.nix-profile/share/agent-skills` に入り、`just sync-skills` を実行すると `~/.claude/skills` と `~/.agents/skills` へ配置される。flake input (skill の取得元を含む) は Dependabot が週次で PR を出して `flake.lock` を上げる。自分のリポジトリ以外の input には 7 日の cooldown が掛かる。PR をマージして pull したあとは `just upgrade` で足りる。待たずに上げたい input があるときは、`nix flake update <input 名> --flake path:dot_config/nix` でその input だけを手元で上げる。input 名を省くと全 input が上がり、cooldown で待たせている input も取り込まれる。`dot_config/nix/flake.nix` の input を変えたときは、リポジトリ側で `nix flake lock path:dot_config/nix` を実行して `flake.lock` を更新してから `just upgrade` を実行する。

先に `home-manager switch` すると nix が `~/.config/nix` 側に lock を書き、source と食い違う。

### skill の管理

skill を足す・外すときは `packages.nix` の `agent-skill` の行を足す・消す。取り出し元のディレクトリに `SKILL.md` が無いと `nix build` が失敗する。

repo を足すときは、`dot_config/nix/flake.nix` に `skills-<名前>` の input を 1 行足し、`nix flake lock path:dot_config/nix` を実行して `flake.lock` に載せてから、`packages.nix` に行を足す。input に無い名前を `packages.nix` に書くと、input の追加を促すメッセージで評価が失敗する。

```sh
# repo を足したあと、flake.lock へ載せる (リポジトリ直下が cwd の前提)
nix flake lock path:dot_config/nix
```
