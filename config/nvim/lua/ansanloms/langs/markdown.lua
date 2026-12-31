local augroup_markdown = vim.api.nvim_create_augroup("markdown-setting", { clear = true })

vim.api.nvim_create_autocmd({ "BufNewFile", "BufRead" }, {
  group = augroup_markdown,
  pattern = "*.{md,mdwn,mkd,mkdn,mark*}",
  callback = function()
    vim.opt_local.filetype = "markdown"
  end,
})

vim.api.nvim_create_autocmd("FileType", {
  group = augroup_markdown,
  pattern = "markdown",
  callback = function()
    vim.opt_local.shiftwidth = 2
    vim.opt_local.tabstop = 2
    vim.opt_local.softtabstop = 2
    vim.opt_local.expandtab = true

    -- bun fmt は --stdin-filepath のファイル名から形式を決める。
    -- package.json に fmt script があるとそちらが実行されるので --no-script を付ける。
    -- 散文は折り返されない。
    if vim.fn.executable("bun") == 1 then
      local name = vim.api.nvim_buf_get_name(0)
      if name == "" then
        name = "stdin.md"
      end
      vim.opt_local.formatprg = "bun fmt --no-script --stdin-filepath " .. vim.fn.shellescape(name)
    end
  end,
})

local augroup_markdown_mdx = vim.api.nvim_create_augroup("markdown-mdx-setting", { clear = true })

vim.api.nvim_create_autocmd("FileType", {
  group = augroup_markdown_mdx,
  pattern = "markdown.mdx",
  callback = function()
    vim.opt_local.shiftwidth = 2
    vim.opt_local.tabstop = 2
    vim.opt_local.softtabstop = 2
    vim.opt_local.expandtab = true
  end,
})

do
  local css = vim.fs.joinpath(vim.fn.stdpath("data"), "pandoc", "markdown.css")
  local css_option = vim.fn.filereadable(css) == 1 and (" --css=" .. css) or ""

  -- open は nix で配る自前コマンド (nix/pkgs/host-open/open.sh) で、
  -- WSL・devcontainer・xdg の振り分けはそちらが持つ。
  -- quickrun は exec を quickrun#expand() に通し & や $ を展開トリガとして解釈するため、
  -- シェルに渡したい & と $ はバックスラッシュでエスケープしておく (%s は quickrun の
  -- プレースホルダとして展開させるためエスケープしない)。
  local function browser_command(path)
    return "open " .. path
  end

  local quickrun_config = vim.g.quickrun_config or {}

  if vim.fn.executable("pandoc") == 1 then
    quickrun_config["markdown/pandoc"] = {
      ["hook/cd/directory"] = "%S:p:h",
      outputter = "error",
      ["outputter/error/success"] = "null",
      ["outputter/error/error"] = "buffer",
      exec = "pandoc %s --standalone --self-contained --from markdown --to=html5 --toc-depth=6"
        .. css_option
        .. " --metadata title=%s --output=%s.html \\&\\& "
        .. browser_command("%s.html"),
    }

    quickrun_config["markdown/pandoc-slidy"] = {
      ["hook/cd/directory"] = "%S:p:h",
      outputter = "error",
      ["outputter/error/success"] = "null",
      ["outputter/error/error"] = "buffer",
      exec = "pandoc %s --standalone --self-contained --from markdown --to=slidy --toc-depth=6"
        .. " --metadata title=%s --output=%s.html \\&\\& "
        .. browser_command("%s.html"),
    }

    quickrun_config["markdown/pandoc-docx"] = {
      ["hook/cd/directory"] = "%S:p:h",
      outputter = "null",
      exec = "pandoc %s --standalone --self-contained --from markdown --to=docx --toc-depth=6 --highlight-style=zenburn --output=%s.docx",
    }

    quickrun_config["markdown/pandoc-self-contained"] = {
      ["hook/cd/directory"] = "%S:p:h",
      ["outputter/buffer/filetype"] = "markdown",
      exec = "pandoc %s --standalone --self-contained --from markdown --to=html5 --toc-depth=6 --no-highlight --metadata title=%s | pandoc --from html --to markdown --wrap none --markdown-headings=atx"
        .. ' | sed -r -e "s/```\\s*\\{\\.(.*)\\}/```\\1/g"',
    }
  end

  if vim.fn.executable("md2html") == 1 then
    -- md2html (shiki + mermaid 内蔵) は pandoc より優先する。
    quickrun_config["markdown"] = { type = "markdown/md2html" }

    quickrun_config["markdown/md2html"] = {
      ["hook/cd/directory"] = "%S:p:h",
      outputter = "error",
      ["outputter/error/success"] = "null",
      ["outputter/error/error"] = "buffer",
      exec = "md2html %s" .. css_option .. " --output %s.html \\&\\& " .. browser_command("%s.html"),
    }
  end

  vim.g.quickrun_config = quickrun_config
end
