# Termux のセットアップ

Android の Termux に ssh とフォントを用意する手順。Linux への dotfiles の導入手順は [../getting-started.md](../getting-started.md) にある。

## 方針

- dotfiles の設定は配らない。必要なファイルは手動でコピーする。

## パッケージを導入する

```sh
pkg install openssh unzip
```

## フォント

[Moralerspace](https://github.com/yuru7/moralerspace/releases) の HWJPDOC の zip から `MoralerspaceKryptonHWJPDOC-Regular.ttf` を取り出して `~/.termux/font.ttf` に置き、`termux-reload-settings` を実行する。

フォントが反映されるのは Termux が前面にあるときだけなので、反映されなければ Termux を前面にして `termux-reload-settings` を実行する。
