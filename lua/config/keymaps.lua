-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here
local jumps = require("config.jump-buffers")
vim.keymap.set("n", "<C-o>", jumps.back, { desc = "Jump back and close temporary sources" })
vim.keymap.set("n", "<C-i>", jumps.forward, { desc = "Jump forward and reopen sources" })

vim.keymap.set("n", "0", "^", { desc = "Go to first non-blank character" })
vim.keymap.set("n", "^", "0", { desc = "Go to start of line" })
vim.keymap.set("n", "<M-j>", ":m+1<CR>==", { desc = "Move line down" })
vim.keymap.set("n", "<M-k>", ":m-2<CR>==", { desc = "Move line up" })
vim.keymap.set("v", "J", ":m '>+1<CR>gv=gv", { desc = "Move selection down" })
vim.keymap.set("v", "K", ":m '<-2<CR>gv=gv", { desc = "Move selection up" })
vim.keymap.set("n", "<leader>fy", function() vim.fn.setreg("+", vim.fn.expand("%:t")) end, { desc = "Copy filename" })
vim.keymap.set("n", "<leader>fY", function() vim.fn.setreg("+", vim.fn.expand("%:p")) end, { desc = "Copy absolute path" })
vim.keymap.set("n", "<F6>", function()
  local path = vim.fn.expand("%:p")
  local source = path:gsub("%.d%.ts$", ".js")
  if source == path or vim.fn.filereadable(source) ~= 1 then
    vim.notify("같은 폴더의 .d.ts 대응 .js 파일이 없습니다", vim.log.levels.WARN)
    return
  end
  vim.cmd.edit(vim.fn.fnameescape(source))
end, { desc = "Go from .d.ts to .js" })

if vim.fn.executable("lazygit") == 0 then
  local function missing_lazygit()
    local hint = "LazyGit을 설치하거나 PATH를 확인한 뒤 Neovim을 다시 열어 주세요."
    if vim.fn.executable("brew") == 1 then
      hint = hint .. "\n`brew install lazygit`"
    end
    vim.notify(hint, vim.log.levels.WARN)
  end
  vim.keymap.set("n", "<leader>gg", missing_lazygit, { desc = "LazyGit (install required)" })
  vim.keymap.set("n", "<leader>gG", missing_lazygit, { desc = "LazyGit (install required)" })
end
