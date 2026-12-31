" 上流 quint-co/quint の syntax を使う (plugin spec は lua/ansanloms/plugins/specs/quint.lua)。
let s:syntax_file = stdpath('data') .. '/lazy/quint/editor-plugins/vim/quint.vim'

if filereadable(s:syntax_file)
  execute 'source' fnameescape(s:syntax_file)
endif
