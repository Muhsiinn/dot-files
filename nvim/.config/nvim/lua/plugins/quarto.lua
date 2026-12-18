return {
  {
    "quarto-dev/quarto-nvim",
    dependencies = {
      "jmbuhr/otter.nvim",
      "nvim-treesitter/nvim-treesitter",
    },
    ft = { "quarto", "markdown" },
    opts = {
      lspFeatures = {
        languages = { "python", "fortran" },
        chunks = "all",
        diagnostics = { enabled = true, triggers = { "BufWritePost" } },
        completion = { enabled = true },
      },
      codeRunner = {
        enabled = true,
        default_method = "molten",
      },
    },
    config = function(_, opts)
      require("quarto").setup(opts)
      if vim.bo.filetype == "markdown" then
        require("quarto").activate()
      end

      local runner = require("quarto.runner")
      vim.keymap.set("n", "<leader>qc", runner.run_cell, { desc = "Run notebook cell" })
      vim.keymap.set("n", "<leader>qa", runner.run_above, { desc = "Run cells above" })
      vim.keymap.set("n", "<leader>qA", runner.run_all, { desc = "Run all notebook cells" })
      vim.keymap.set("n", "<leader>ql", runner.run_line, { desc = "Run notebook line" })
      vim.keymap.set("v", "<leader>qr", runner.run_range, { desc = "Run notebook selection" })
    end,
  },
}
