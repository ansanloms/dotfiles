" markwhen の最小 syntax。
" 記法の根拠: https://docs.markwhen.com/syntax/
"            https://github.com/mark-when/parser (src/regex.ts)
"
" 既知の制限:
" - `2020:foo` のように `:` の直後に空白が無いイベント行は日付として色が付かない
"   (parser は受け付ける)。
" - `---` で挟まないヘッダは色が付かない。
" - 数字・`now`・`!` (ID 参照) のいずれかで始まり `: ` を含む説明の継続行は
"   日付として色が付く (日付の妥当性は検査しない)。
" - イベント直下のプロパティ (`key: value`)・進捗 (`50%`)・繰り返し (`every ...`)
"   のキーワードは対象外。

if exists("b:current_syntax")
  finish
endif

" parser はイベント行を大文字小文字を区別せず照合する。
syn case ignore

" 日付範囲: 行頭の日付らしい開始から、空白か行末が続く最初の `:` の直前まで。
" ISO 日時 (06:27:00Z) や時刻 (9:45am) の `:` では切らない。
syn match markwhenDate /^\s*\zs\%(\d\|\%(jan\|feb\|mar\|apr\|may\|jun\|jul\|aug\|sep\|oct\|nov\|dec\)\a*\.\=\s\+\d\|now\>\|\%(by\|before\|after\)\s\+\%(!\w\|\d\|\.\%(start\|end\)\>\)\|!\w\|\.\%(start\|end\)\>\).\{-}\ze:\%(\s\|$\)/ contains=markwhenIdRef

" イベント ID と参照。
syn match markwhenIdRef /\%(^\|\W\)\zs!\w\+\%(\.\%(start\|end\)\)\=/ contained
syn match markwhenIdRef /\%(^\|\W\)\zs!\w\+\%(\.\%(start\|end\)\)\=/

" タグ。数字だけのタグは除外する。
syn match markwhenTag /\%(^\|\s\)\zs#\%(\d\+\%(\s\|$\)\)\@!\w\+/

" 見出し (section / group)。
syn match markwhenSection /^\s*#\{1,6}\s\+.*$/ contains=markwhenTag

" リンク・画像・場所。
syn match markwhenLink /!\=\[[^\]]\+\]([^)]\+)/

" チェックリスト。
syn match markwhenCheck /^\s*- \[[xX ]\=\]/

" 行コメント (行頭のみ)。
syn match markwhenComment /^\s*\/\/.*$/ contains=@Spell

" ヘッダ (ファイル先頭の `---` だけを開始とする)。
syn match markwhenHeaderKey /^\s*#\=[[:alnum:]_.-]\+\ze:/ contained
syn region markwhenHeader start=/\%^---\s*$/ end=/^---\s*$/ contains=markwhenHeaderKey,markwhenComment

hi def link markwhenComment Comment
hi def link markwhenHeader PreProc
hi def link markwhenHeaderKey Identifier
hi def link markwhenSection Title
hi def link markwhenTag Tag
hi def link markwhenDate Constant
hi def link markwhenIdRef Identifier
hi def link markwhenLink Underlined
hi def link markwhenCheck Special

let b:current_syntax = "markwhen"
