return {
  "folke/flash.nvim",
  -- Leave Visual S to vim-surround while preserving Flash in other modes.
  keys = { { "S", mode = "x", false } },
  opts = {
    modes = {
      char = { enabled = false },
    },
  },
}
