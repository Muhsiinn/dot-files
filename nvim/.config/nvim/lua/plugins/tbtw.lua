return {
  {
    name = "tbtw-local",
    dir = vim.fn.stdpath("data") .. "/tbtw/nvim-plugin",
    lazy = false,
    config = function()
      require("tbtw").setup()
    end,
  },
}
