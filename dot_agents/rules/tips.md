# Tips

シェル操作での環境依存の注意点を集めるルール。

## rm / mv には -f をつけ、cp は `command cp -f` で呼ぶ

環境によっては rm・cp・mv に対話 alias (例: `alias rm="rm -i"`) が設定されており、そのままだと確認メッセージで処理が止まるため。

cp は `-f` をつけても止まる。GNU coreutils 9.12 の `cp -i -f` は上書きの確認を出すので、`command cp -f` で alias を通さずに呼ぶ。
