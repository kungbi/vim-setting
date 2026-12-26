return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        -- 기존 fwcd 서버는 설치를 보존하되 자동 시작을 막아 중복 연결을 피한다.
        kotlin_language_server = { enabled = false },
        -- 서버 시작과 추가 프로토콜 처리는 kotlin.nvim이 담당한다.
        kotlin_lsp = {
          enabled = false,
          keys = {
            { "K", function() require("config.kotlin-hover").hover() end, desc = "Kotlin Hover", has = "hover" },
          },
        },
        bashls = {
          -- dotenv 변수는 외부에서 소비되므로 shellcheck의 "미사용 변수"(SC2034) 오탐을 끈다.
          settings = {
            bashIde = {
              shellcheckArguments = "--exclude=SC2034",
            },
          },
          -- Skip dotenv before starting/attaching: never send its text to bashls.
          root_dir = function(bufnr, on_dir)
            local name = vim.api.nvim_buf_get_name(bufnr)
            local base = vim.fn.fnamemodify(name, ":t")
            if base == ".env" or base:match("^%.env%.") then
              return
            end
            on_dir(vim.fs.root(bufnr, { ".git" }))
          end,
        },
        ["*"] = {
          keys = {
            { "gD", function() Snacks.picker.lsp_declarations() end, desc = "Goto Declaration" },
            { "gr", false },
            { "grr", function() Snacks.picker.lsp_references() end, desc = "References" },
          },
        },
      },
    },
  },
  {
    "nvim-treesitter/nvim-treesitter",
    opts = function(_, opts)
      vim.list_extend(opts.ensure_installed, { "kotlin", "java" })
    end,
  },
}
