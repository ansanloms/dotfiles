local wezterm = require("wezterm");
local config = wezterm.config_builder()

function merge(config, new_config)
  for k, v in pairs(new_config) do
    config[k] = v
  end
end

config.automatically_reload_config = true

config.use_ime = true

if wezterm.target_triple == "x86_64-pc-windows-msvc" then
  config.default_prog = { "pwsh.exe", "-NoLogo" }
end
if wezterm.target_triple == "x86_64-apple-darwin" then
  config.default_prog = { "zsh" }
end

-- @see https://github.com/wezterm/wezterm/issues/4881
config.front_end = "WebGpu"
config.webgpu_power_preference = "LowPower"

merge(config, require("appearance"))

merge(config, require("keybinding"))

return config
