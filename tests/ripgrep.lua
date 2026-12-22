-- Run from the config root with nvim --headless -u NONE -l tests/ripgrep.lua
-- Only the fake brew and rg in this temporary directory are visible to the installer.
local bin = vim.fn.tempname()
vim.fn.mkdir(bin)
vim.env.PATH = bin

local messages = {}
vim.notify = function(msg, level)
  table.insert(messages, { msg = msg, level = level })
end

local function enter()
  messages = {}
  dofile("lua/config/ripgrep.lua")
  assert(#messages == 0, "headless startup should skip installation")
  vim.api.nvim_exec_autocmds("UIEnter", {})
end

enter()
assert(#messages == 1 and messages[1].level == vim.log.levels.WARN, "missing Homebrew should show a hint")

vim.fn.writefile({
  "#!/bin/sh",
  'echo "$@" >> "$PATH/calls"',
  'if [ "$FAKE_BREW" = fail ]; then exit 1; fi',
  'if [ "$FAKE_BREW" = install ]; then /bin/ln -s /usr/bin/true "$PATH/rg"; fi',
}, bin .. "/brew")
vim.fn.setfperm(bin .. "/brew", "rwx------")

for _, mode in ipairs({ "fail", "unlinked", "install" }) do
  vim.env.FAKE_BREW = mode
  enter()
  vim.api.nvim_exec_autocmds("UIEnter", {})
  assert(
    vim.wait(3000, function()
      return #messages == 2
    end),
    "expected a single completion for " .. mode
  )
  if mode == "install" then
    assert(vim.fn.executable("rg") == 1 and messages[2].level ~= vim.log.levels.WARN)
  else
    assert(messages[2].level == vim.log.levels.WARN)
    assert(messages[2].msg:find(mode == "fail" and "brew install ripgrep" or "PATH", 1, true))
  end
end

enter()
assert(#messages == 0, "existing rg should skip Homebrew")
local calls = vim.fn.readfile(bin .. "/calls")
assert(vim.deep_equal(calls, { "install ripgrep", "install ripgrep", "install ripgrep" }), vim.inspect(calls))
print("PASS: headless, no brew, failed install, missing link, successful install, existing rg")
