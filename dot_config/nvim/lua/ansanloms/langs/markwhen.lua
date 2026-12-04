-- markwhen の設定
vim.filetype.add({
  extension = {
    mw = "markwhen",
    markwhen = "markwhen",
  },
})

local augroup_markwhen = vim.api.nvim_create_augroup("markwhen-setting", { clear = true })

vim.api.nvim_create_autocmd("FileType", {
  group = augroup_markwhen,
  pattern = "markwhen",
  callback = function()
    vim.opt_local.shiftwidth = 2
    vim.opt_local.tabstop = 2
    vim.opt_local.softtabstop = 2
    vim.opt_local.expandtab = true
    vim.opt_local.commentstring = "// %s"
  end,
})
