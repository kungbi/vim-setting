return {
  {
    "mason-org/mason.nvim",
    opts = { ensure_installed = { "typos" } },
  },
  {
    "mfussenegger/nvim-lint",
    opts = function(_, opts)
      opts.linters_by_ft.kotlin = opts.linters_by_ft.kotlin or {}
      table.insert(opts.linters_by_ft.kotlin, "typos")
      opts.linters.typos = {
        condition = function()
          return vim.fn.executable("typos") == 1
        end,
      }
    end,
  },
}
