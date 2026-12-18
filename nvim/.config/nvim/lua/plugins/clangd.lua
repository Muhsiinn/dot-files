-- Enable clangd for C and C++ buffers.
return {
  {
    "neovim/nvim-lspconfig",
    opts = function(_, opts)
      opts.servers = opts.servers or {}
      opts.servers.clangd = {
        -- Use the system clangd instead of waiting for Mason to install one.
        mason = false,
        cmd = { "clangd", "--background-index", "--clang-tidy" },
        -- Standalone exercises often have no project marker; use the file's
        -- directory as the root in that case.
        root_dir = function(bufnr, on_dir)
          local path = vim.api.nvim_buf_get_name(bufnr)
          local root = vim.fs.root(path, { "compile_commands.json", "compile_flags.txt", "Makefile", ".git" })
          -- Ignore a dotfiles repository in the user's home directory.
          if root == vim.fn.expand("~") then
            root = nil
          end
          on_dir(root or vim.fs.dirname(path))
        end,
      }
    end,
  },
  {
    "nvim-treesitter/nvim-treesitter",
    opts = function(_, opts)
      opts.ensure_installed = opts.ensure_installed or {}
      vim.list_extend(opts.ensure_installed, { "c", "cpp" })
    end,
  },
}
