local M = {}
local api = vim.api

-- Only a file newly opened by this jump belongs to the return trip.
function M.track(win, jump)
  local from = api.nvim_win_get_buf(win)
  local listed = {}
  for _, buf in ipairs(api.nvim_list_bufs()) do
    listed[buf] = vim.fn.buflisted(buf) == 1
  end

  jump()
  local buf = api.nvim_get_current_buf()
  if api.nvim_get_current_win() ~= win or buf == from then
    return
  end
  if not listed[buf] and vim.bo[buf].buflisted then
    vim.b[buf].jump_origin = { win = win, buf = from, tick = api.nvim_buf_get_changedtick(buf) }
  elseif vim.b[buf].jump_origin then
    vim.b[buf].jump_origin = nil
  end
end

function M.confirm(picker, item, action)
  -- Snacks otherwise schedules the jump when confirming from the input field.
  picker:norm(function()
    M.track(picker.main, function()
      Snacks.picker.actions.jump(picker, item, action)
    end)
  end)
end

function M.back()
  local buf = api.nvim_get_current_buf()
  local origin = vim.b[buf].jump_origin
  vim.cmd.normal({ bang = true, args = { vim.v.count1 .. vim.keycode("<C-o>") } })
  if not origin or origin.win ~= api.nvim_get_current_win() or origin.buf ~= api.nvim_get_current_buf() then
    return
  end
  if not api.nvim_buf_is_loaded(buf) or #vim.fn.win_findbuf(buf) > 0 then
    return
  end
  if vim.bo[buf].modified or api.nvim_buf_get_changedtick(buf) ~= origin.tick then
    return
  end
  local groups = package.loaded["bufferline.groups"]
  if groups and groups._is_pinned and groups._is_pinned({ id = buf }) then
    return
  end

  local file = vim.bo[buf].buftype == "" and vim.fn.filereadable(api.nvim_buf_get_name(buf)) == 1
  local virtual = vim.bo[buf].buftype == "nowrite" and vim.bo[buf].readonly
  -- With 'jumpoptions' clean, unloading would remove the forward jump.
  if file and not vim.tbl_contains(vim.opt.jumpoptions:get(), "clean") then
    vim.cmd.bdelete(buf)
  elseif file or virtual then
    vim.bo[buf].buflisted = false
  end
end

function M.forward()
  local count = vim.v.count1
  M.track(api.nvim_get_current_win(), function()
    vim.cmd.normal({ bang = true, args = { count .. vim.keycode("<C-i>") } })
  end)
end

return M
