local function dynamic_require(module)
  local module_path = module:gsub("%.", "/")
  local file_path = vim.fn.stdpath("config") .. "/lua/" .. module_path .. ".lua"

  if vim.fn.filereadable(file_path) == 1 then
    return require(module)
  end
end

require("ansanloms.singleton").setup()

require("ansanloms.general")
require("ansanloms.im")
require("ansanloms.clipboard")

require("ansanloms.mapping")

require("ansanloms.reload")

require("ansanloms.plugins")

require("ansanloms.lsp")

require("ansanloms.langs")

require("ansanloms.appearance.general")
require("ansanloms.appearance.colorscheme")
require("ansanloms.appearance.statusline")

dynamic_require("temp")
dynamic_require("work")
