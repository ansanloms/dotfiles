# Termux のセットアップ

Android の Termux に dotfiles を導入する手順。他の OS 向けの導入手順は [../getting-started.md](../getting-started.md) にある。

## 方針

- Nix は使わず、コマンド類は `pkg` で入れる。理由: Nix の対応プラットフォームに Android が無い。
- [../getting-started.md](../getting-started.md) の手順 1 (Nix)・4 (パッケージ)・5 (Agent Skills) は行わず、本書の手順で置き換える。

## パッケージを導入する

シェルと CLI の中核だけを入れる。

```sh
pkg install git gh chezmoi zsh sheldon starship neovim tree-sitter zellij tmux ripgrep fzf eza jq just curl openssh unzip less termux-api
```

`packages.nix` のうち、自作の nix パッケージ (`git-worktree-select`・`agent-skills-sync` 等) と Agent Skills は Termux では入らない。

## clone する

```sh
mkdir -p ~/dev/github.com/ansanloms
git clone https://github.com/ansanloms/dotfiles.git ~/dev/github.com/ansanloms/dotfiles
```

## chezmoi で設定を配る

chezmoi 自身の設定は、リポジトリ直下の `.chezmoi.toml.tmpl` から `chezmoi init` が生成する。生成後は `--source` 無しでよい。

```sh
chezmoi --source ~/dev/github.com/ansanloms/dotfiles init
chezmoi diff
chezmoi apply
```

## ログインシェルを zsh にする

```sh
chsh -s zsh
```

`chsh` は `~/.termux/shell` に zsh へのシンボリックリンクを張る。

## フォント

`chezmoi apply` が Moralerspace Krypton の Regular を `~/.termux/font.ttf` に置く。続けて `run_onchange_after_reload-termux-font.sh` が `termux-reload-settings` を実行する。反映されるのは Termux が前面にあるときだけなので、反映されなければ Termux を前面にして `termux-reload-settings` を実行する。

## クリップボード

Neovim のコピーとペーストは Termux:API (`termux-clipboard-set`・`termux-clipboard-get`) を使う。理由: Termux が OSC 52 の読み取りを実装していない。

パッケージ `termux-api` に加えて、Android アプリの Termux:API を Termux 本体と同じ配布元から入れる。理由: 署名の鍵が違うと動かない。

## 更新

`just upgrade` は使えない (`[linux]` のレシピが Android では一致しない)。`git pull` の後に `chezmoi apply` を実行する。

```sh
cd ~/dev/github.com/ansanloms/dotfiles
git pull --ff-only
chezmoi apply
```
