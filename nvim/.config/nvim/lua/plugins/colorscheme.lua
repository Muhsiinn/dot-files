-- Use the shared fixed rice theme. Retro presets are opaque; crimson keeps
-- the established transparent Kanagawa look.
local theme_path = vim.fn.expand("~/.config/anya-rice/theme.json")
local function read_rice_theme()
  local file = io.open(theme_path, "r")
  if not file then return {} end
  local contents = file:read("*a")
  file:close()
  local ok, parsed = pcall(vim.json.decode, contents)
  return ok and type(parsed) == "table" and parsed or {}
end

local rice_theme = read_rice_theme()
local active_theme_id = rice_theme.id
local theme_accent = rice_theme.accent or "#df7188"
local theme_accent_light = rice_theme.accentLight or "#ffb6c4"
local theme_accent_dark = rice_theme.accentDark or "#9e4757"
local theme_background = rice_theme.background or "#13080d"
local theme_foreground = rice_theme.foreground or "#f2e9ec"
local opaque = rice_theme.opaque == true
local window_bg = opaque and theme_background or "none"

-- Running Neovim sessions follow theme changes, including opaque backgrounds.
local function refresh_rice_theme()
  local palette = read_rice_theme()
  local accent = palette.accent or "#df7188"
  local light = palette.accentLight or "#ffb6c4"
  local dark = palette.accentDark or "#9e4757"
  local foreground = palette.foreground or "#f2e9ec"
  local yellow = palette.yellow or "#ffd17c"
  local muted = palette.muted or "#9d6c78"
  local bg = palette.opaque and (palette.background or "#13080d") or "none"
  for _, group in ipairs({
    "FloatBorder", "CursorLineNr", "Keyword", "Statement", "Conditional",
    "Repeat", "Label", "Exception", "Structure", "Typedef", "PreProc",
    "Include", "Define", "Macro", "Special", "@keyword", "@keyword.function",
    "@keyword.return", "@keyword.conditional", "@keyword.repeat", "@keyword.import",
    "@keyword.exception", "@tag", "@punctuation.special", "DiagnosticError",
    "DiagnosticVirtualTextError", "BlinkCmpMenuBorder", "BlinkCmpDocBorder",
    "BlinkCmpSignatureHelpBorder", "TreesitterContextLineNumber",
  }) do
    vim.api.nvim_set_hl(0, group, { fg = accent, default = false })
  end
  for _, group in ipairs({ "Operator", "@operator", "@string.escape" }) do
    vim.api.nvim_set_hl(0, group, { fg = light, default = false })
  end
  for _, group in ipairs({ "PmenuSel", "PmenuThumb", "Visual" }) do
    vim.api.nvim_set_hl(0, group, { bg = dark, default = false })
  end
  for _, group in ipairs({ "IncSearch", "CurSearch" }) do
    vim.api.nvim_set_hl(0, group, { fg = palette.background or "#13080d", bg = accent, bold = true, default = false })
  end
  for _, group in ipairs({ "Normal", "NormalNC", "NormalFloat", "Pmenu", "BlinkCmpMenu", "BlinkCmpDoc", "BlinkCmpSignatureHelp", "StatusLine", "StatusLineNC", "TabLine", "TabLineFill", "WinSeparator", "VertSplit", "SignColumn", "FoldColumn", "CursorLine", "CursorColumn", "ColorColumn", "TreesitterContext" }) do
    vim.api.nvim_set_hl(0, group, { fg = foreground, bg = bg, default = false })
  end
  for _, group in ipairs({ "String", "Character", "Number", "Boolean", "Float", "Function", "Constant", "Type", "SpecialComment", "@string", "@character", "@number", "@boolean", "@constant", "@function", "@type", "BlinkCmpLabelMatch" }) do
    vim.api.nvim_set_hl(0, group, { fg = yellow, default = false })
  end
  for _, group in ipairs({ "Comment", "Folded", "StatusLineNC", "TabLine", "DiagnosticVirtualTextHint", "@comment" }) do
    vim.api.nvim_set_hl(0, group, { fg = muted, default = false })
  end

  -- The built-in `default` scheme gives many syntax groups the same blue.
  -- Keep the monochrome rice, but use distinct gray levels so code structure
  -- is easy to scan instead of looking like plain white text with blue marks.
  if palette.id == "black-white" then
    local red = "#ff6b6b"
    local yellow = "#ffd166"
    local blue = "#78a9ff"
    local syntax = {
      { "@comment", "Comment", "#858585", { italic = true } },
      { "@keyword", "@keyword.function", "@keyword.return", "@keyword.conditional", "@keyword.repeat", "@keyword.import", "@keyword.exception", "Keyword", "Statement", "Conditional", "Repeat", "PreProc", "Include", "Define", "Macro", red, { bold = true } },
      { "@function", "@function.call", "@function.method", "@function.method.call", "Function", yellow, { bold = true } },
      { "@function.builtin", "@constructor", "Special", "#c5c5c5", {} },
      { "@type", "@type.builtin", "@type.definition", "Type", "Structure", "Typedef", blue, {} },
      { "@string", "@character", "String", "Character", yellow, {} },
      { "@string.escape", "@string.special", "SpecialChar", "#ffffff", { bold = true } },
      { "@number", "@number.float", "@boolean", "@constant", "@constant.builtin", "Number", "Float", "Boolean", "Constant", blue, {} },
      { "@variable", "@variable.parameter", "@variable.member", "@property", "Identifier", "#f0f0f0", {} },
      { "@operator", "Operator", "Delimiter", "@punctuation.delimiter", "@punctuation.bracket", "#c9c9c9", {} },
      { "@tag", "@tag.attribute", "@tag.delimiter", "#dedede", {} },
    }
    for _, entry in ipairs(syntax) do
      local style = entry[#entry]
      local color = entry[#entry - 1]
      for i = 1, #entry - 2 do
        vim.api.nvim_set_hl(0, entry[i], vim.tbl_extend("force", { fg = color }, style, { default = false }))
      end
    end
  end
end

vim.api.nvim_create_autocmd("ColorScheme", { callback = refresh_rice_theme })
local palette_watcher = vim.uv.new_fs_event()
palette_watcher:start(vim.fn.fnamemodify(theme_path, ":h"), {}, function(_, filename)
  if filename == vim.fn.fnamemodify(theme_path, ":t") then
    vim.schedule(function()
      local palette = read_rice_theme()
      if palette.id ~= active_theme_id then
        active_theme_id = palette.id
        vim.cmd.colorscheme(active_theme_id == "black-white" and "default" or "kanagawa")
      end
      refresh_rice_theme()
    end)
  end
end)
_G.rice_theme_watcher = palette_watcher

return {
  {
    "rebelot/kanagawa.nvim",
    lazy = false,
    priority = 1000,

    opts = {
      compile = false,
      transparent = not opaque,
      dimInactive = false,
      colors = {
        palette = {
          -- Red tones (from your theme)
          samuraiRed = theme_accent,
          autumnRed = theme_accent_dark,
          sakuraPink = theme_accent_light,

          -- Yellow / Amber / Peach tones (from your theme)
          carpYellow = rice_theme.yellow or "#ffd17c",
          autumnYellow = rice_theme.yellow or "#e0ad96",
          boatYellow1 = rice_theme.yellow or "#c18c78",
          boatYellow2 = rice_theme.yellow or "#e0ad96",

          -- White / Foreground tones (from your theme)
          fujiWhite = theme_foreground,
          oldWhite = theme_foreground,
          fujiGray = rice_theme.muted or "#9d6c78",

          -- Accents
          oniViolet = theme_accent_light,
          springViolet1 = theme_accent,
          waveAqua1 = rice_theme.blue or theme_accent_light,
          waveAqua2 = theme_foreground,
          winterGreen = rice_theme.green or theme_accent,

          -- Use a glass surface for Crimson and solid retro backgrounds otherwise.
          sumiInk0 = window_bg,
          sumiInk1 = window_bg,
          sumiInk2 = window_bg,
          sumiInk3 = window_bg,
          sumiInk4 = window_bg,
          sumiInk5 = window_bg,
          sumiInk6 = window_bg,
        },
        theme = {
          all = {
            ui = {
              bg = window_bg,
              bg_gutter = window_bg,
              bg_p1 = window_bg,
              bg_p2 = window_bg,
              bg_m1 = window_bg,
              bg_m2 = window_bg,
              bg_m3 = window_bg,
              fg = theme_foreground,
              fg_dim = "#d7c7cb",
            },
            syn = {
              string = rice_theme.yellow or "#ffd17c",
              variable = theme_foreground,
              number = rice_theme.yellow or "#ffd17c",
              constant = rice_theme.yellow or "#ffd17c",
              identifier = theme_foreground,
              parameter = theme_foreground,
              fun = rice_theme.yellow or "#ffd17c",
              statement = theme_accent,
              keyword = theme_accent,
              operator = theme_accent_light,
              preproc = theme_accent,
              type = rice_theme.yellow or "#ffd17c",
              regex = rice_theme.yellow or "#e0ad96",
              deprecated = rice_theme.muted or "#9d6c78",
              comment = rice_theme.muted or "#9d6c78",
              punct = theme_foreground,
              special1 = theme_accent_light,
              special2 = rice_theme.yellow or "#ffd17c",
              special3 = theme_accent,
            },
            diag = {
              error = theme_accent,
              warning = rice_theme.yellow or "#ffd17c",
              info = theme_foreground,
              hint = rice_theme.muted or "#bd8fa8",
            },
          },
        },
      },

      overrides = function(colors)
        local red = theme_accent
        local yellow = rice_theme.yellow or "#ffd17c"
        local white = theme_foreground
        local muted_rose = rice_theme.muted or "#9d6c78"
        local dark_wine = theme_accent_dark

        return {
          -- Text & main windows follow the selected solid or glass palette.
          Normal = { fg = white, bg = window_bg },
          NormalNC = { fg = white, bg = window_bg },
          NormalFloat = { fg = white, bg = window_bg },
          FloatBorder = { fg = red, bg = window_bg },
          FloatTitle = { fg = yellow, bg = window_bg, bold = true },

          -- Transparent while typing & navigating code
          CursorLine = { bg = window_bg },
          CursorColumn = { bg = window_bg },
          ColorColumn = { bg = window_bg },

          -- Line Numbers and Gutters
          LineNr = { fg = "#7a5866", bg = window_bg },
          CursorLineNr = { fg = red, bg = window_bg, bold = true },
          SignColumn = { bg = window_bg },
          FoldColumn = { bg = window_bg },
          Folded = { fg = muted_rose, bg = window_bg },
          EndOfBuffer = { fg = "none", bg = "none" },

          -- Splits & Status Lines
          WinSeparator = { fg = muted_rose, bg = window_bg },
          VertSplit = { fg = muted_rose, bg = window_bg },
          StatusLine = { fg = white, bg = window_bg },
          StatusLineNC = { fg = muted_rose, bg = window_bg },
          TabLine = { fg = muted_rose, bg = window_bg },
          TabLineFill = { bg = window_bg },
          TabLineSel = { fg = yellow, bg = window_bg, bold = true },

          -- Syntax: Red, White, and Yellow
          Keyword = { fg = red, bold = true },
          Statement = { fg = red, bold = true },
          Conditional = { fg = red, bold = true },
          Repeat = { fg = red, bold = true },
          Label = { fg = red },
          Exception = { fg = red, bold = true },
          Operator = { fg = theme_accent_light },

          String = { fg = yellow },
          Character = { fg = yellow },
          Number = { fg = yellow },
          Boolean = { fg = yellow, bold = true },
          Float = { fg = yellow },

          Function = { fg = yellow, bold = true },
          Identifier = { fg = white },
          Constant = { fg = yellow },
          Type = { fg = yellow },
          Structure = { fg = red },
          Typedef = { fg = red },
          PreProc = { fg = red },
          Include = { fg = red },
          Define = { fg = red },
          Macro = { fg = red },

          Comment = { fg = muted_rose, italic = true },
          SpecialComment = { fg = yellow, italic = true },
          Delimiter = { fg = "#d7c7cb" },
          Special = { fg = red },

          -- Treesitter Syntax (Precise token coloring)
          ["@keyword"] = { fg = red, bold = true },
          ["@keyword.function"] = { fg = red, bold = true },
          ["@keyword.return"] = { fg = red, bold = true },
          ["@keyword.operator"] = { fg = red },
          ["@keyword.conditional"] = { fg = red, bold = true },
          ["@keyword.repeat"] = { fg = red, bold = true },
          ["@keyword.import"] = { fg = red },
          ["@keyword.coroutine"] = { fg = red },
          ["@keyword.exception"] = { fg = red, bold = true },

          ["@function"] = { fg = yellow, bold = true },
          ["@function.builtin"] = { fg = yellow },
          ["@function.call"] = { fg = yellow },
          ["@function.method"] = { fg = yellow },
          ["@function.method.call"] = { fg = yellow },

          ["@variable"] = { fg = white },
          ["@variable.builtin"] = { fg = red, italic = true },
          ["@variable.parameter"] = { fg = white },
          ["@variable.member"] = { fg = white },

          ["@string"] = { fg = yellow },
          ["@string.regex"] = { fg = "#e0ad96" },
          ["@string.escape"] = { fg = red, bold = true },
          ["@character"] = { fg = yellow },
          ["@number"] = { fg = yellow },
          ["@number.float"] = { fg = yellow },
          ["@boolean"] = { fg = yellow, bold = true },
          ["@constant"] = { fg = yellow },
          ["@constant.builtin"] = { fg = yellow, bold = true },

          ["@type"] = { fg = yellow },
          ["@type.builtin"] = { fg = yellow },
          ["@type.definition"] = { fg = yellow },
          ["@property"] = { fg = white },
          ["@operator"] = { fg = theme_accent_light },
          ["@punctuation.delimiter"] = { fg = "#d7c7cb" },
          ["@punctuation.bracket"] = { fg = "#d7c7cb" },
          ["@punctuation.special"] = { fg = red },
          ["@comment"] = { fg = muted_rose, italic = true },
          ["@tag"] = { fg = red },
          ["@tag.attribute"] = { fg = yellow },
          ["@tag.delimiter"] = { fg = "#d7c7cb" },

          -- Completion & Typing Popups (Blink.cmp & Pmenu)
          Pmenu = { fg = white, bg = window_bg },
          PmenuSel = { fg = "#fff1f4", bg = dark_wine, bold = true },
          PmenuSbar = { bg = window_bg },
          PmenuThumb = { bg = dark_wine },
          BlinkCmpMenu = { fg = white, bg = window_bg },
          BlinkCmpMenuBorder = { fg = red, bg = window_bg },
          BlinkCmpDoc = { fg = white, bg = window_bg },
          BlinkCmpDocBorder = { fg = red, bg = window_bg },
          BlinkCmpDocSeparator = { fg = dark_wine, bg = window_bg },
          BlinkCmpSignatureHelp = { fg = white, bg = window_bg },
          BlinkCmpSignatureHelpBorder = { fg = red, bg = window_bg },
          BlinkCmpLabel = { fg = white, bg = window_bg },
          BlinkCmpLabelMatch = { fg = yellow, bold = true, bg = window_bg },

          -- Diagnostics Virtual Text (Inline text while coding)
          DiagnosticVirtualTextError = { fg = red, bg = window_bg },
          DiagnosticVirtualTextWarn = { fg = yellow, bg = window_bg },
          DiagnosticVirtualTextInfo = { fg = white, bg = window_bg },
          DiagnosticVirtualTextHint = { fg = muted_rose, bg = window_bg },

          -- Treesitter Context
          TreesitterContext = { bg = window_bg },
          TreesitterContextLineNumber = { fg = red, bg = window_bg },
          TreesitterContextBottom = { underline = true, sp = red, bg = window_bg },

          -- Visual Selection
          Visual = { bg = dark_wine },

          -- Search Highlights
          Search = { fg = "#13080d", bg = yellow, bold = true },
          IncSearch = { fg = "#13080d", bg = red, bold = true },
          CurSearch = { fg = "#13080d", bg = red, bold = true },
        }
      end,
    },

    config = function(_, opts)
      require("kanagawa").setup(opts)
      vim.cmd.colorscheme(active_theme_id == "black-white" and "default" or "kanagawa")
    end,
  },
}
