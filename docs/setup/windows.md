# Windows のセットアップ

Windows 端末を CLI で整え、Windows 側に dotfiles を適用する手順。dotfiles の導入全体は [../getting-started.md](../getting-started.md)、WSL ディストリビューションの初期設定は [wsl-archlinux.md](wsl-archlinux.md) にある。

## 方針

- セットアップは原則 CLI で完結させる。GUI 操作が避けられない手順は、その理由とともに記録する。
- 開発作業は WSL 上で行う。Windows 側に入れる開発系ツールは、Windows 側で必要な用途に限定する。

## 開発者向け設定

開発者モードと Sudo for Windows を有効化する前に、ポリシーで制御されていないことを確認する。「指定されたレジストリ キーまたは値が見つかりませんでした」と出ればポリシー未構成。

```powershell
reg query HKLM\SOFTWARE\Policies\Microsoft\Windows\Appx /v AllowDevelopmentWithoutDevLicense
reg query HKLM\SOFTWARE\Policies\Microsoft\Windows\Sudo /v EnableSudo
```

Sudo for Windows をインラインモード (`normal`) で有効化する (管理者ターミナルで実行)。以降の手順の `sudo` はこれを使う。

```powershell
sudo config --enable normal
```

開発者モードを有効化する。シンボリックリンクを管理者権限なしで作成できるようになる。

```powershell
sudo reg add "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock" /v AllowDevelopmentWithoutDevLicense /t REG_DWORD /d 1 /f
```

## アプリの導入 (winget)

| パッケージ ID               | 用途                                                                                               |
| --------------------------- | -------------------------------------------------------------------------------------------------- |
| AmanThanvi.noctty           | ターミナル (Ghostty のターミナルコアを使う Windows ネイティブ実装。旧名 winghostty)。              |
| nathancorvussolis.corvusskk | 日本語入力 (SKK 方式の IME)。インストーラはマシンスコープ。                                        |
| Git.Git                     | Git for Windows                                                                                    |
| Neovim.Neovim               | エディタ (Neovim 安定版)                                                                           |
| Microsoft.PowerShell        | PowerShell 7 (pwsh)。dotfiles の PowerShell プロファイルはこちらの場所に置く。                     |
| Microsoft.PowerToys         | Windows ユーティリティ集。winget の既定はユーザースコープ (`%LOCALAPPDATA%\Microsoft\PowerToys`)。 |
| Microsoft.Coreutils         | Windows ネイティブの UNIX 系コマンド群 (uutils/coreutils ベース。findutils と grep を同梱)。       |
| 7zip.7zip                   | 圧縮・展開。Windows 11 標準の圧縮機能はパスワード付きアーカイブを扱えない。                        |
| Microsoft.VisualStudioCode  | VS Code。開発は WSL で行うため、WSL 拡張機能 `ms-vscode-remote.remote-wsl` も導入する。            |
| Microsoft.WSL               | WSL 本体 (Store 版)。管理者権限が要る。                                                            |

```powershell
winget install --id AmanThanvi.noctty -e
winget install --id nathancorvussolis.corvusskk -e
winget install --id Git.Git -e --source winget
winget install --id Neovim.Neovim -e
winget install --id Microsoft.PowerShell -e
winget install --id Microsoft.PowerToys -e --source winget
winget install --id Microsoft.Coreutils -e
winget install --id 7zip.7zip -e --source winget
winget install --id Microsoft.VisualStudioCode -e
sudo winget install --id Microsoft.WSL -e
```

仕上げに `winget upgrade` で対象一覧を確認してから `winget upgrade --all` で導入済みパッケージを更新する。

## WSL

WSL 本体 (上記の `Microsoft.WSL`) を入れた後、仮想マシン プラットフォームを有効化する。再起動が要る。

```powershell
sudo wsl --install --no-distribution
Restart-Computer
```

再起動後に状態を確認する。

```powershell
wsl --status
wsl --list --online
```

ディストリビューションの導入と初期設定は [wsl-archlinux.md](wsl-archlinux.md) に続く。

## OpenSSH Authentication Agent

SSH の秘密鍵は Windows 側の ssh-agent サービス (OpenSSH Authentication Agent) に持たせ、WSL からは [wsl2-ssh-agent](https://github.com/mame/wsl2-ssh-agent) で橋渡しして使う ([wsl-archlinux.md](wsl-archlinux.md))。WSL 内の ssh-agent は鍵をメモリにしか持たず、WSL インスタンスは最後の端末を閉じると停止するため、WSL 側に agent を置くと端末を閉じるごとに鍵が消える。Windows 側のサービスに持たせれば WSL の停止や再起動の影響を受けない。

サービスの構成変更には管理者権限が要る。

```powershell
sudo sc.exe config ssh-agent start= auto
sudo sc.exe start ssh-agent
```

`Get-Service ssh-agent` で `Status` が `Running`、`StartType` が `Automatic` になっていることを確認する。

鍵をサービスに登録する。

```powershell
ssh-add "$env:USERPROFILE\.ssh\id_ed25519"
ssh-add -l
ssh -T git@github.com
```

登録した鍵は Windows のログオンに紐づけて保存され、再起動後も残る。鍵をすべて外すときは `ssh-add -D`。

## dotfiles の適用

リポジトリを clone する (または必要なファイルだけ取得する)。

```powershell
git clone https://github.com/ansanloms/dotfiles.git "$env:USERPROFILE\dev\github.com\ansanloms\dotfiles"
```

下の表のとおりコピーする。

| コピー元                                                                                          | コピー先                                                                                   |
| ------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------ |
| `windows/AppData/Local/Packages/Microsoft.WindowsTerminal_8wekyb3d8bbwe/LocalState/settings.json` | `%LOCALAPPDATA%\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json` |
| `windows/AppData/Roaming/CorvusSKK/config.xml`                                                    | `%APPDATA%\CorvusSKK\config.xml`                                                           |
| `config/alacritty/alacritty.toml`                                                                 | `%APPDATA%\alacritty\alacritty.toml`                                                       |
| `config/alacritty/windows.toml`                                                                   | `%APPDATA%\alacritty\os.toml`                                                              |
| `config/alacritty/themes/`                                                                        | `%APPDATA%\alacritty\themes\`                                                              |
| `config/ghostty/config.ghostty`                                                                   | `%LOCALAPPDATA%\noctty\config.ghostty`                                                     |
| `config/ghostty/windows.ghostty`                                                                  | `%LOCALAPPDATA%\noctty\os.ghostty`                                                         |
| `windows/Documents/PowerShell/profile.ps1`                                                        | `%USERPROFILE%\Documents\PowerShell\profile.ps1`                                           |
| `windows/wslconfig`                                                                               | `%USERPROFILE%\.wslconfig`                                                                 |

フォントは [Moralerspace](https://github.com/yuru7/moralerspace/releases) の HWJPDOC と [Source Han Sans](https://github.com/adobe-fonts/source-han-sans/releases) の JP を取得し、zip 内の `.ttf` / `.otf` ファイルを `%LOCALAPPDATA%\Microsoft\Windows\Fonts` の直下に置いて、リポジトリの `windows/` で `register-fonts.ps1` を実行する。

```powershell
.\register-fonts.ps1
```
