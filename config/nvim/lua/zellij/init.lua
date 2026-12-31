-- zellij に依存する処理はこのモジュールに集約する。

local M = {}

function M.session_name()
  local name = vim.env.ZELLIJ_SESSION_NAME
  if name == nil or name == "" then
    return nil
  end
  return name
end

function M.in_session()
  return (vim.env.ZELLIJ or "") ~= ""
end

-- layout の `nvim --listen ...` に対応する nvim の listen アドレス。
function M.nvim_socket_path()
  local name = M.session_name()
  if not name then
    return nil
  end
  if vim.fn.has("win32") == 1 then
    return [[\\.\pipe\nvim-]] .. name
  end
  return "/tmp/nvim-" .. name .. ".sock"
end

function M.action(args)
  local cmd = { "zellij", "action" }
  vim.list_extend(cmd, args)
  return vim.system(cmd, { text = true }):wait()
end

function M.list_panes()
  local res = M.action({ "list-panes", "--json", "--all" })
  if res.code ~= 0 then
    return nil, "list-panes failed: " .. (res.stderr or "")
  end

  local ok, panes = pcall(vim.json.decode, res.stdout)
  if not ok or not vim.islist(panes) then
    return nil, "invalid list-panes response"
  end
  return panes
end

function M.find_pane(titles)
  local panes, err = M.list_panes()
  if not panes then
    return nil, err
  end

  local own_id = tonumber(vim.env.ZELLIJ_PANE_ID)
  local tab_id
  for _, pane in ipairs(panes) do
    if type(pane) ~= "table" or type(pane.id) ~= "number" or type(pane.tab_id) ~= "number" then
      return nil, "invalid pane information"
    end
    if pane.is_plugin == false and pane.id == own_id then
      tab_id = pane.tab_id
    end
  end
  if not tab_id then
    return nil, "cannot identify Neovim tab"
  end

  -- Zellij 0.46.1 では畳んだペインも展開中と同じ高さを持ち、is_suppressed で区別できる。
  local target
  for _, pane in ipairs(panes) do
    if pane.tab_id == tab_id
      and pane.id ~= own_id
      and titles[pane.title]
      and pane.is_plugin == false
      and pane.is_floating == false
      and pane.is_suppressed == false
      and pane.is_collapsed == false
      and pane.exited == false
      and pane.is_held == false
    then
      if target then
        return nil, "multiple visible agent panes"
      end
      target = pane
    end
  end
  if not target then
    return nil, "no visible agent pane"
  end
  return target
end

-- 改行を Enter ではなく本文として送るため、bracketed paste を使う。
function M.paste(id, text)
  return M.action({ "paste", "--pane-id", id, "--", text })
end

function M.write(id, ...)
  local args = { "write", "--pane-id", id }
  for _, byte in ipairs({ ... }) do
    table.insert(args, tostring(byte))
  end
  return M.action(args)
end

return M
