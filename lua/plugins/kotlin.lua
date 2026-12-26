return {
  {
    "mason-org/mason.nvim",
    opts = { ensure_installed = { "kotlin-lsp" } },
  },
  {
    "AlexandrosAlexiou/kotlin.nvim",
    commit = "1082a1570138fd97f0ad3f28f0f9e830b1989c9e",
    ft = { "kotlin" },
    init = function() require("config.kotlin-hover") end,
    dependencies = {
      "mason-org/mason.nvim",
      "mason-org/mason-lspconfig.nvim",
      "stevearc/oil.nvim",
      "folke/trouble.nvim",
    },
    opts = {
      data_sharing = "none",
      inlay_hints = { enabled = true },
      file_templates = { enabled = false },
      dap = { configurations = false },
    },
    config = function(_, opts)
      -- kotlin.nvim은 Mason을 먼저 확인하고, 서버가 없으면 Homebrew 경로를 사용한다.
      vim.env.KOTLIN_LSP_DIR = "/opt/homebrew/opt/kotlin-lsp/libexec"
      vim.env.JAVA_HOME = "/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home"
      vim.env.INTELLIJ_DATA_SHARING = "none"
      require("kotlin").setup(opts)
      require("config.kotlin-sources").setup()
      require("config.kotlin-hover").setup()
      require("config.kotlin-unused").setup()
    end,
  },
  {
    "saghen/blink.cmp",
    opts = function(_, opts)
      -- Kotlin 서버가 괄호를 삽입하므로 자동완성 엔진의 중복 삽입을 막는다.
      opts.completion = opts.completion or {}
      opts.completion.accept = opts.completion.accept or {}
      opts.completion.accept.auto_brackets = opts.completion.accept.auto_brackets or {}
      local brackets = opts.completion.accept.auto_brackets
      brackets.blocked_filetypes = brackets.blocked_filetypes or {}
      if not vim.tbl_contains(brackets.blocked_filetypes, "kotlin") then
        table.insert(brackets.blocked_filetypes, "kotlin")
      end
    end,
  },
}
