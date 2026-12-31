# Windows のセットアップ

Windows 端末を CLI で整え、Windows 側に dotfiles を適用する手順。dotfiles の導入全体は [../getting-started.md](../getting-started.md)、WSL ディストリビューションの初期設定は [wsl-archlinux.md](wsl-archlinux.md) にある。

## 方針

- セットアップは原則 CLI で完結させる。GUI 操作が避けられない手順は、その理由とともに記録する。
- 開発作業は WSL 上で行う。Windows 側に入れる開発系ツールは、Windows 側で必要な用途に限定する。

## ポリシーの確認

次節の適用で開発者モードと Sudo for Windows が有効化される。その前に、ポリシーで制御されていないことを確認する。「指定されたレジストリ キーまたは値が見つかりませんでした」と出ればポリシー未構成。

```powershell
reg query HKLM\SOFTWARE\Policies\Microsoft\Windows\Appx /v AllowDevelopmentWithoutDevLicense
reg query HKLM\SOFTWARE\Policies\Microsoft\Windows\Sudo /v EnableSudo
```

## アプリと設定の適用 (winget configure)

昇格していないシェルから次を実行すると、アプリの導入、WSL 本体と仮想マシン プラットフォームの有効化、開発者モード、Sudo for Windows、エクスプローラーやタスクバーの設定、ssh-agent サービスの設定が適用される。適用される内容は [windows/winget.yaml](../../windows/winget.yaml) にある。

```powershell
winget configure -f https://raw.githubusercontent.com/ansanloms/dotfiles/main/windows/winget.yaml
```

> [!WARNING]
>
> - この configuration は、管理者の昇格を確認なしで通す設定 (`UacAdminConsentPrompt`) を含む。
> - Windows 側にはリポジトリを clone しないので URL を渡す。URL が指す `main` の内容が、昇格つきでそのまま適用される。

仮想マシン プラットフォームを有効化するため、適用後に再起動する。

```powershell
Restart-Computer
```

VS Code には WSL 拡張機能 `ms-vscode-remote.remote-wsl` も導入する。

仕上げに `winget upgrade` で対象一覧を確認してから `winget upgrade --all` で導入済みパッケージを更新する。

`windows/winget.yaml` を変えた後は同じコマンドを実行し直して適用する。`just upgrade` では適用されない。

## WSL

再起動後に状態を確認する。

```powershell
wsl --status
wsl --list --online
```

ディストリビューションの導入と初期設定は [wsl-archlinux.md](wsl-archlinux.md) に続く。

## OpenSSH Authentication Agent

SSH の秘密鍵は Windows 側の ssh-agent サービス (OpenSSH Authentication Agent) に持たせ、WSL からは [wsl2-ssh-agent](https://github.com/mame/wsl2-ssh-agent) で橋渡しして使う ([wsl-archlinux.md](wsl-archlinux.md))。WSL 内の ssh-agent は鍵をメモリにしか持たず、WSL インスタンスは最後の端末を閉じると停止するため、WSL 側に agent を置くと端末を閉じるごとに鍵が消える。Windows 側のサービスに持たせれば WSL の停止や再起動の影響を受けない。

鍵をサービスに登録する。

```powershell
ssh-add "$env:USERPROFILE\.ssh\id_ed25519"
ssh-add -l
ssh -T git@github.com
```

登録した鍵は Windows のログオンに紐づけて保存され、再起動後も残る。鍵をすべて外すときは `ssh-add -D`。

## dotfiles の適用

WSL 側で [導入](../getting-started.md) を済ませ、リポジトリ直下で `just upgrade` を実行する。Windows 側の設定ファイルとフォントも配られる。配るファイルとコピー先は、設定は `windows/apply-config.sh`、フォントは `windows/apply-fonts.sh` にある。

コピー先のファイルはすべて `just upgrade` のたびに上書きされる。Windows 側で変えた設定 (Windows Terminal や CorvusSKK の設定画面での変更等) を残すには、リポジトリへ戻す。
