-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua

vim.api.nvim_create_autocmd("FileType", {
  pattern = { "markdown", "quarto", "tex", "plaintex" },
  callback = function()
    vim.opt_local.spell = true
    vim.opt_local.spelllang = "en_us"
  end,
  desc = "Enable English spelling suggestions in prose and LaTeX",
})

vim.api.nvim_create_autocmd("ColorScheme", {
  callback = function()
    local file = io.open(vim.fn.expand("~/.config/anya-rice/theme.json"), "r")
    local bg = "none"
    if file then
      local contents = file:read("*a")
      file:close()
      local ok, theme = pcall(vim.json.decode, contents)
      if ok and type(theme) == "table" and theme.opaque then
        bg = theme.background or "#13080d"
      end
    end
    local transparent_groups = {
      "Normal",
      "NormalNC",
      "NormalFloat",
      "FloatBorder",
      "FloatTitle",
      "FloatFooter",
      "SignColumn",
      "FoldColumn",
      "EndOfBuffer",
      "CursorLine",
      "CursorColumn",
      "ColorColumn",
      "MsgArea",
      "StatusLine",
      "StatusLineNC",
      "WinBar",
      "WinBarNC",
      "WinSeparator",
      "VertSplit",
      "TabLine",
      "TabLineFill",
      "Pmenu",
      "PmenuSbar",
      "PmenuThumb",
      "BlinkCmpMenu",
      "BlinkCmpMenuBorder",
      "BlinkCmpDoc",
      "BlinkCmpDocBorder",
      "BlinkCmpDocSeparator",
      "BlinkCmpSignatureHelp",
      "BlinkCmpSignatureHelpBorder",
      "DiagnosticVirtualTextError",
      "DiagnosticVirtualTextWarn",
      "DiagnosticVirtualTextInfo",
      "DiagnosticVirtualTextHint",
      "TreesitterContext",
      "TreesitterContextLineNumber",
      "SnacksNormal",
      "SnacksBackdrop",
      "WhichKeyNormal",
    }

    for _, group in ipairs(transparent_groups) do
      vim.api.nvim_set_hl(0, group, { bg = bg })
    end
  end,
})
