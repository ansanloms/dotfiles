local langs_dir = vim.fn.stdpath("config") .. "/lua/ansanloms/langs"
for _, file in ipairs(vim.fn.readdir(langs_dir)) do
  local name = file:match("^(.+)%.lua$")
  if name and name ~= "init" then
    require("ansanloms.langs." .. name)
  end
end
