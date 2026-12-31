return {
  "saghen/blink.cmp",
  version = "1.*",
  config = function()
    require("blink.cmp").setup({
      fuzzy = {
        implementation = "prefer_rust_with_warning",
      },

      snippets = {
        preset = "vsnip",
      },

      keymap = {
        preset = "none",
        ["<C-p>"] = { "select_prev", "fallback" },
        ["<C-n>"] = { "select_next", "fallback" },
        ["<Up>"] = { "select_prev", "fallback" },
        ["<Down>"] = { "select_next", "fallback" },
        ["<C-l>"] = { "show", "fallback" },
        ["<C-e>"] = { "hide", "fallback" },
        ["<CR>"] = { "accept", "fallback" },
        ["<Space>"] = {} -- Required: skkelua に Space を渡す
      },

      sources = {
        default = function()
          -- skkelua 有効中は blink を黙らせ、skkelua 組み込みの補完メニューに任せる。
          local ok, skkelua = pcall(require, "skkelua")
          if ok and skkelua.is_enabled() then
            return {}
          end
          return { "lsp", "path", "snippets" }
        end,
        providers = {
          path = {
            opts = {
              get_cwd = function(context)
                local col = context.bounds.start_col - (context.bounds.length == 0 and 1 or 0)
                local before = context.line:sub(1, col)

                if before:match('%./$') or before:match('%.%./$') then
                  return vim.fn.expand(('#%d:p:h'):format(context.bufnr))
                end

                return vim.fn.getcwd()
              end,
              -- / をルート(/)ではなく get_cwd() 起点にする
              ignore_root_slash = true,
              show_hidden_files_by_default = true,
            },
          },
        },
      },

      completion = {
        ghost_text = {
          enabled = true,
        },
        menu = {
          auto_show = true,
        },
      },

      signature = {
        enabled = true,
        trigger = {
          enabled = true,
          show_on_trigger_character = true,
        },
      },
    })
  end,
}
