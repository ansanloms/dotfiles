# dotfiles

個人用 dotfiles。設定は [chezmoi](https://www.chezmoi.io/) (コピー方式) で配り、コマンド類は Nix flake (home-manager) で入れる。

## ドキュメント

- [導入](docs/getting-started.md): Nix・chezmoi・パッケージ・Agent Skills・フォントの導入と更新
- [Windows のセットアップ](docs/setup/windows.md): Windows 端末のアプリ導入と WSL の有効化
- [Arch Linux のセットアップ](docs/setup/archlinux.md): 環境を問わない共通の初期設定
- [WSL (Arch Linux) のセットアップ](docs/setup/wsl-archlinux.md): ディストリビューションの導入と WSL 固有の手順
- [Ubuntu のセットアップ](docs/setup/ubuntu.md): 環境を問わない共通の初期設定
- [Termux のセットアップ](docs/setup/termux.md): Android の Termux に ssh とフォントを用意する手順
- [Claude Code Remote Control の常駐](docs/setup/claude-remote-control.md): サーバで Remote Control を常駐させ、外出先から新しいセッションを始める
- [devcontainer からホスト側で open する](docs/setup/host-open.md): コンテナの `open` を WSL 側の受け口に渡し、Windows の既定ハンドラで開く
