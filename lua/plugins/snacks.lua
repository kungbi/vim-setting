local jump = require("config.jump-buffers").confirm

return {
  {
    "folke/snacks.nvim",
    opts = {
      explorer = { enabled = false },
      indent = {
        enabled = true,
        indent = {
          hl = {
            "SnacksIndent1",
            "SnacksIndent2",
            "SnacksIndent3",
            "SnacksIndent4",
            "SnacksIndent5",
            "SnacksIndent6",
            "SnacksIndent7",
            "SnacksIndent8",
          },
        },
        animate = { enabled = false },
        scope = {
          enabled = true,
          char = "┃",
          only_current = true,
          cursor = false,
          -- Follow the actual indent even when a syntax node only spans the block's contents.
          treesitter = { enabled = false },
        },
        chunk = { enabled = false },
      },
      picker = {
        layout = {
          layout = {
            box = "horizontal",
            width = 0.8,
            min_width = 120,
            height = 0.8,
            {
              box = "vertical",
              border = true,
              title = "{title} {live} {flags}",
              { win = "input", height = 1, border = "bottom" },
              { win = "list", border = "none" },
            },
            { win = "preview", title = "{preview}", border = true, width = 0.65 },
          },
        },
        win = {
          list = {
            keys = {
              ["<C-h>"] = false,
            },
          },
        },
        sources = {
          lsp_definitions = { confirm = jump },
          lsp_declarations = { confirm = jump },
          lsp_type_definitions = { confirm = jump },
          lsp_implementations = { focus = "list", confirm = jump },
          lsp_references = { confirm = jump },
          lsp_incoming_calls = { confirm = jump },
          lsp_outgoing_calls = { confirm = jump },
          files = {
            hidden = true,
            ignored = true,
            exclude = { "**/*.js" },
          },
          grep = {
            hidden = true,
            ignored = false,
            regex = false,
            toggles = { regex = { icon = "Regex", value = true } },
          },
        },
      },
    },
  },
}
