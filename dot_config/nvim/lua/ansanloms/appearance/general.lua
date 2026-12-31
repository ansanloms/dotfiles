vim.opt.list = true
vim.opt.listchars = { tab = "| ", trail = "_", extends = ">", precedes = "<", nbsp = "%" }

vim.opt.cursorline = false
vim.opt.showcmd = false
vim.opt.ruler = false

vim.opt.number = true

vim.opt.cursorline = false

vim.opt.cursorcolumn = false
vim.opt.relativenumber = false

vim.opt.wrap = true

vim.opt.display = "lastline"

vim.opt.breakindent = true

vim.opt.ambiwidth = "single"

vim.opt.scrolloff = 4

vim.opt.sidescrolloff = 8

-- LSP のアイコンがでたりでなかったりでガタガタするから。
vim.opt.signcolumn = "yes:4"

vim.opt.sidescroll = 1

vim.opt.cmdheight = 1

vim.opt.showmatch = true

vim.opt.matchtime = 2

vim.opt.pumheight = 0

vim.opt.laststatus = 3
vim.opt.cmdheight = 0

if vim.lsp.document_color then
  vim.lsp.document_color.enable(true, { }, { style = "virtual" })
end
