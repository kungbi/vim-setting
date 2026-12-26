return {
  {
    "nvim-neo-tree/neo-tree.nvim",
    branch = "v3.x",
    opts = {
      default_component_configs = {
        indent = { with_markers = false, with_expanders = false },
        icon = {
          folder_closed = "▶",
          folder_open = "▼",
          folder_empty = "▷",
          folder_empty_open = "▽",
        },
        name = { use_git_status_colors = false },
        git_status = { symbols = { ignored = "" } },
      },
      filesystem = {
        group_empty_dirs = true,
        scan_mode = "deep", -- Group folders before rendering to avoid replacing live Nui siblings.
        filtered_items = {
          hide_dotfiles = false,
          hide_gitignored = false,
          hide_by_name = { ".DS_Store", "thumbs.db", ".git", ".gradle", ".kotlin", "build", "node_modules", ".next" },
          show_hidden_count = false,
        },
        components = {
          name = function(config, node, state)
            local label = require("neo-tree.sources.common.components").name(config, node, state)
            if node:get_depth() == 1 then label.text = vim.fs.basename(node.path) or node.name end
            return label
          end,
        },
      },
      window = {
        width = 48,
        mappings = {
          [">"] = function() vim.cmd("vertical resize +5") end,
          ["<"] = function() vim.cmd("vertical resize -5") end,
        },
      },
    },
  },
}
