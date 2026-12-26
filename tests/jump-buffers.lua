-- Run from the config root with nvim --headless -n -i NONE -u ./init.lua -l tests/jump-buffers.lua
local api = vim.api
require("lazyvim.config").load("keymaps")
local dir = vim.fn.tempname()
vim.fn.mkdir(dir)
dir = assert(vim.uv.fs_realpath(dir))

local function file(name)
  local path = dir .. "/" .. name .. ".txt"
  vim.fn.writefile({ name, "second line", "third line", "fourth line" }, path)
  return path
end

local function press(keys)
  api.nvim_feedkeys(vim.keycode(keys), "mx", false)
end

local function jump(path, row, source)
  Snacks.picker.pick(source or "lsp_definitions", {
    finder = function()
      return { { file = path, text = path, pos = { row, 2 } } }
    end,
  })
  assert(
    vim.wait(2000, function()
      return api.nvim_buf_get_name(0) == path
    end),
    "missing jump to " .. path
  )
  return api.nvim_get_current_buf()
end

local function expect(buf, row)
  assert(api.nvim_get_current_buf() == buf and vim.bo[buf].buflisted, "wrong buffer")
  assert(vim.deep_equal(api.nvim_win_get_cursor(0), { row, 2 }), "wrong cursor position")
end

vim.cmd.edit(file("a"))
local a = api.nvim_get_current_buf()
api.nvim_win_set_cursor(0, { 3, 2 })
vim.cmd.clearjumps()
local b = jump(file("b"), 2)
local c = jump(file("c"), 4, "lsp_implementations")
press("gg")
press("<C-o>")
expect(c, 4)
for _ = 1, 2 do
  press("<C-o>")
  expect(b, 2)
  assert(not vim.bo[c].buflisted)
  press("<C-o>")
  expect(a, 3)
  assert(not vim.bo[b].buflisted)
  press("<C-i>")
  expect(b, 2)
  press("<C-i>")
  expect(c, 4)
end

local existing = file("existing")
vim.cmd.badd(existing)
local d = jump(existing, 2, "lsp_references")
press("<C-o>")
expect(c, 4)
assert(vim.bo[d].buflisted, "previously listed file closed")

local edited = jump(file("edited"), 2)
api.nvim_buf_set_lines(edited, 0, 1, false, { "unsaved" })
press("<C-o>")
expect(c, 4)
assert(vim.bo[edited].buflisted and vim.bo[edited].modified, "edited file closed")
assert(api.nvim_buf_get_lines(edited, 0, 1, false)[1] == "unsaved")

local shared = jump(file("split"), 2)
local win = api.nvim_get_current_win()
vim.cmd.vsplit()
local other = api.nvim_get_current_win()
api.nvim_set_current_win(win)
press("<C-o>")
expect(c, 4)
assert(vim.bo[shared].buflisted and api.nvim_win_get_buf(other) == shared, "split closed")
api.nvim_win_close(other, false)

vim.cmd.edit(file("manual"))
local manual = api.nvim_get_current_buf()
press("<C-o>")
assert(vim.bo[manual].buflisted, "manually opened file closed")
print("PASS: local jumps, repeated back/forward, existing files, edits, splits, manual opens")
