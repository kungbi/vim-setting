return {
  {
    "mg979/vim-visual-multi",
    branch = "master",
    dependencies = { { "tpope/vim-surround", branch = "master" } },
    init = function()
      -- Keep the last selection when every occurrence is already selected.
      vim.g.VM_notify_previously_selected = 2
    end,
    config = function()
      local group = vim.api.nvim_create_augroup("visual_multi_search_lens", { clear = true })
      vim.api.nvim_create_autocmd("User", {
        group = group,
        pattern = "visual_multi_start",
        callback = function()
          local lens = package.loaded["hlslens"]
          vim.b.vm_restore_hlslens = lens ~= nil and lens.isEnabled()
          if vim.b.vm_restore_hlslens then
            -- VM owns search highlighting while multiple regions are active.
            lens.disable()
          end
        end,
      })
      vim.api.nvim_create_autocmd("User", {
        group = group,
        pattern = "visual_multi_exit",
        callback = function()
          if vim.b.vm_restore_hlslens then
            vim.b.vm_restore_hlslens = nil
            require("hlslens").enable()
          end
        end,
      })
    end,
  },
}
