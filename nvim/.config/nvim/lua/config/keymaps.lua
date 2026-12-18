vim.keymap.set("n", "<leader>rf", function()
  require("conform").format()
end, { desc = "Format file" })
-- Half-page scroll down and center cursor
vim.keymap.set("n", "<C-d>", "<C-d>zz", { desc = "Scroll down and center" })
vim.keymap.set("n", "<Esc>", function()
  if vim.bo.modified and vim.bo.buftype == "" then
    vim.cmd("write")
  end
end, { desc = "Save modified file" })
