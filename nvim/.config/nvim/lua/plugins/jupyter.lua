local jupyter_venv = vim.fn.expand("~/Projects/jupyter/.venv/bin")
local jupytext = jupyter_venv .. "/jupytext"

if vim.fn.executable(jupyter_venv .. "/python") == 1 then
  vim.g.python3_host_prog = jupyter_venv .. "/python"
end

return {
  {
    "goerz/jupytext.nvim",
    version = "0.2.0",
    opts = {
      jupytext = vim.fn.executable(jupytext) == 1 and jupytext or "jupytext",
      format = "markdown",
      update = true,
    },
  },
  {
    "neovim/nvim-lspconfig",
    opts = function(_, opts)
      opts.servers = opts.servers or {}
      opts.servers.pyright = {}
    end,
  },
  {
    "benlubas/molten-nvim",
    build = ":UpdateRemotePlugins",
    init = function()
      vim.g.molten_auto_open_output = true
      vim.g.molten_image_provider = "image.nvim"
      vim.g.molten_virt_text_output = true
      vim.g.molten_virt_lines_off_by_1 = true
      vim.g.molten_wrap_output = true
    end,
    keys = {
      { "<leader>mi", "<cmd>MoltenInit<cr>", desc = "Initialize Jupyter kernel" },
      { "<leader>mr", "<cmd>MoltenEvaluateOperator<cr>", desc = "Run cell or selection" },
      { "<leader>ml", "<cmd>MoltenEvaluateLine<cr>", desc = "Run current line" },
      { "<leader>mo", "<cmd>noautocmd MoltenEnterOutput<cr>", desc = "Show cell output" },
      { "<leader>mh", "<cmd>MoltenHideOutput<cr>", desc = "Hide cell output" },
      { "<leader>mI", "<cmd>MoltenImportOutput<cr>", desc = "Import saved notebook outputs" },
      { "<leader>mE", "<cmd>MoltenExportOutput!<cr>", desc = "Save outputs to notebook" },
      { "<leader>mx", "<cmd>MoltenDeinit<cr>", desc = "Stop Jupyter kernel" },
    },
  },
  {
    "3rd/image.nvim",
    build = false,
    opts = {
      backend = "sixel",
      processor = "magick_cli",
      max_width = 100,
      max_height = 12,
      max_height_window_percentage = math.huge,
      max_width_window_percentage = math.huge,
      window_overlap_clear_enabled = true,
    },
  },
}
