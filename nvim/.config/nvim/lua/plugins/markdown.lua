return {
  {
    "neovim/nvim-lspconfig",
    opts = function(_, opts)
      opts.servers = opts.servers or {}

      -- LTeX+ provides spelling and grammar diagnostics with code actions for
      -- corrections in Markdown, Quarto, and LaTeX buffers.
      opts.servers.ltex_plus = {
        settings = {
          ltex = {
            language = "en-US",
            enabled = { "markdown", "quarto", "tex", "latex", "bib" },
          },
        },
      }

      -- Marksman adds Markdown navigation and link completion.
      opts.servers.marksman = {}

      -- TexLab is already installed by Mason and handles .tex/.bib buffers.
      opts.servers.texlab = {
        settings = {
          texlab = {
            chktex = {
              onEdit = true,
              onOpenAndSave = true,
            },
          },
        },
      }
    end,
  },
  {
    "nvim-treesitter/nvim-treesitter",
    opts = function(_, opts)
      opts.ensure_installed = opts.ensure_installed or {}
      vim.list_extend(opts.ensure_installed, { "markdown", "markdown_inline" })
    end,
  },
  {
    "iamcco/markdown-preview.nvim",
    cmd = {
      "MarkdownPreviewToggle",
      "MarkdownPreview",
      "MarkdownPreviewStop",
    },
    build = "cd app && npm install",
    ft = { "markdown" },

    config = function()
      vim.g.mkdp_auto_start = 0
      vim.g.mkdp_auto_close = 1
      vim.g.mkdp_refresh_slow = 0
      vim.g.mkdp_browser = ""
    end,
  },
}
