vim.env.PATH = "/opt/homebrew/bin:/usr/bin:/bin:" .. vim.env.PATH

-- bootstrap lazy.nvim, LazyVim and your plugins
require("config.lazy")
require("config.ripgrep")
require("config.english-input")

local ts_filetypes = { "typescript", "typescriptreact", "javascript", "javascriptreact" }
local ts_root_markers = { "tsconfig.json", "jsconfig.json", "package.json", ".git" }

local tsc = vim.fn.exepath("tsc")

if tsc == "" then
  vim.notify("TypeScript 7 LSP requires the TypeScript 7 `tsc` executable", vim.log.levels.WARN)
else
  vim.lsp.config("ts7", {
    cmd = { tsc, "--lsp", "--stdio" },
    filetypes = ts_filetypes,
    root_markers = ts_root_markers,
  })

  vim.lsp.enable("ts7")
end
