-- Termux は OSC 52 の読み取りを実装していないので Termux:API を使う。
vim.g.clipboard = vim.fn.executable("termux-clipboard-set") == 1 and "termux" or "osc52"

-- @todo https://github.com/neovim/neovim/issues/2325
-- VimEnter 後に設定することで shada 復元時の OSC 52 copy 発火を防ぐ。
-- shada 読み込みフェーズで clipboard=unnamed,unnamedplus が有効だと unnamed register の
-- 内容が即座に + register に sync され OSC 52 copy が走り、起動時に意図しないペーストが発生する。
vim.api.nvim_create_autocmd("VimEnter", {
  once = true,
  callback = function()
    vim.opt.clipboard = "unnamed,unnamedplus"
  end,
})
