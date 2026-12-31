vim.g.mapleader = ","

vim.keymap.set("n", "n", "nzz")
vim.keymap.set("n", "N", "Nzz")
vim.keymap.set("n", "*", "*zz")
vim.keymap.set("n", "#", "#zz")
vim.keymap.set("n", "g*", "g*zz")
vim.keymap.set("n", "G", "Gzz")

-- 危険なコマンドは使わせない。
vim.keymap.set("n", "ZZ", "<Nop>")
vim.keymap.set("n", "ZQ", "<Nop>")

vim.keymap.set("n", "<Esc><Esc>", ":<C-u>nohlsearch<CR>", { silent = true })

vim.keymap.set("n", "/", "/\\v")

vim.keymap.set("n", "ft", ":<C-u>bprev<CR>")
vim.keymap.set("n", "<C-w>ft", "<C-w>:<C-u>bprev<CR>")
vim.keymap.set("t", "<C-w>ft", "<C-w>:<C-u>bprev<CR>")

vim.keymap.set("n", "fT", ":<C-u>bnext<CR>")
vim.keymap.set("n", "<C-w>fT", "<C-w>:<C-u>bnext<CR>")
vim.keymap.set("t", "<C-w>fT", "<C-w>:<C-u>bnext<CR>")

vim.keymap.set("n", "gr", "gT")
vim.keymap.set("n", "<C-w>gr", "<C-w>gT")
vim.keymap.set("t", "<C-w>gr", "<C-w>gT")

-- ターミナル特殊キー対策。
vim.keymap.set("t", "<S-space>", "<space>")
vim.keymap.set("t", "<C-BS>", "<BS>")
vim.keymap.set("t", "<C-CR>", "<CR>")

if require("zellij").in_session() then
  local ai_agent = require("ansanloms.ai-agent")
  vim.keymap.set("n", "<Leader>as", function() ai_agent.send_line(true) end,
    { silent = true, desc = "ai-agent: send line" })
  vim.keymap.set("x", "<Leader>as", function() ai_agent.send_selection(true) end,
    { silent = true, desc = "ai-agent: send selection" })
  vim.keymap.set("n", "<Leader>ap", function() ai_agent.send_line(false) end,
    { silent = true, desc = "ai-agent: paste line" })
  vim.keymap.set("x", "<Leader>ap", function() ai_agent.send_selection(false) end,
    { silent = true, desc = "ai-agent: paste selection" })
end
