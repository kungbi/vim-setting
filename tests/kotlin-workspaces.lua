-- Run from the config root with nvim --headless -n -i NONE -u NONE -l tests/kotlin-workspaces.lua
-- Use the installed kotlin.nvim and Neovim client, replacing only the server transport.
local data = vim.fn.stdpath("data")
vim.env.MASON = data .. "/mason"
vim.opt.rtp:prepend(data .. "/lazy/kotlin.nvim")
local dir = vim.fn.tempname()
vim.fn.mkdir(dir)
dir = assert(vim.uv.fs_realpath(dir))
local path = dir .. "/groups.json"
local a, b = dir .. "/alpha", dir .. "/beta"
local function build(name, file)
  local root = dir .. "/" .. name
  vim.fn.mkdir(root, "p")
  vim.fn.writefile({}, root .. "/settings.gradle.kts")
  vim.fn.writefile({}, root .. "/" .. file)
end
build("alpha/products/api", "build.gradle.kts")
build("alpha/products/app", "build.gradle")
build("alpha/products-extra/api", "build.gradle.kts")
build("alpha/platform/worker", "build.gradle")
build("alpha/unlisted", "build.gradle.kts")
build("beta/api", "build.gradle.kts")
build("beta/worker", "build.gradle.kts")
build("single/api", "build.gradle.kts")
local workspaces = dofile("lua/config/kotlin-workspaces.lua")
for _, invalid in ipairs({ "", "/api", "~/api", "../api", "products/../api", "./api", "products//api", "api/" }) do
  vim.fn.writefile({ vim.json.encode({ [a] = { invalid } }) }, path)
  assert(not pcall(workspaces.read, path, dir), "accepted invalid path " .. invalid)
end
vim.fn.writefile({
  vim.json.encode({
    [dir] = { "alpha/products/api", "beta/api" },
    [a] = { "products/api", "platform/worker" },
  }),
}, path)
assert(not pcall(workspaces.read, path, dir), "accepted a project in multiple groups")
vim.fn.writefile({
  vim.json.encode({
    [a] = { "products/api", "products/app", "products-extra/api", "platform/worker", "products/api", "missing" },
    [b] = { "api", "worker" },
    [dir .. "/single"] = { "api", "missing" },
  }),
}, path)

local products = a .. "/products"
local scoped = workspaces.read(path, products)
local group = scoped[products .. "/api"]
assert(vim.tbl_count(scoped) == 2 and group == scoped[products .. "/app"])
assert(group.root == products and #group.projects == 2)
assert(vim.uri_to_fname(group.projects[1].path) == products .. "/api/build.gradle.kts")
assert(vim.uri_to_fname(group.projects[2].path) == products .. "/app/build.gradle")
assert(vim.tbl_count(workspaces.read(path, a)) == 4)
for _, cwd in ipairs({ products .. "/api", products .. "/api/src", a .. "/platform", dir .. "/other" }) do
  assert(not next(workspaces.read(path, cwd)), "expected per-project roots in " .. cwd)
end

local imports = {}
vim.lsp.rpc.start = function(cmd, dispatchers, opts)
  local closed = false
  assert(cmd[3] == "--system-path=" .. require("kotlin").workspace_dir_for_root(opts.cwd))
  assert(not imports[opts.cwd], "duplicate client for " .. opts.cwd)
  return {
    request = function(method, params, callback)
      if method == "initialize" then
        assert(params.rootUri == vim.uri_from_fname(opts.cwd))
        imports[opts.cwd] = vim.tbl_map(function(project)
          assert(project.type == "gradle")
          return vim.uri_to_fname(project.path)
        end, params.initializationOptions.projects or {})
        vim.schedule(function()
          callback(nil, { capabilities = {} })
        end)
      end
      return true, 1
    end,
    notify = function()
      return true
    end,
    is_closing = function()
      return closed
    end,
    terminate = function()
      closed = true
      dispatchers.on_exit(0, 0)
    end,
  }
end

-- LazyVim normally enables other language configurations before the first Kotlin file.
vim.lsp.config("test_unused", { cmd = { "true" }, filetypes = { "unused" } })
vim.lsp.enable("test_unused")
workspaces.setup(dir, path)
require("kotlin").setup({ dap = { configurations = false }, file_templates = { enabled = false } })
vim.cmd("filetype on")
local function open(name, root, ext)
  vim.cmd.edit(dir .. "/" .. name .. "/Example." .. (ext or "kt"))
  assert(
    vim.wait(1500, function()
      return #vim.lsp.get_clients({ bufnr = 0 }) > 0
    end),
    "no client for " .. name
  )
  local clients = vim.lsp.get_clients({ bufnr = 0 })
  assert(#clients == 1 and clients[1].root_dir == root, "wrong client for " .. name)
  return clients[1].id
end

vim.cmd.edit(a .. "/unlisted/Prior.java")
local unlisted_java = vim.api.nvim_get_current_buf()
vim.cmd.edit(a .. "/platform/worker/Prior.java")
local member_java = vim.api.nvim_get_current_buf()
local first = open("alpha/products/api", a)
assert(vim.lsp.buf_is_attached(member_java, first))
assert(not vim.lsp.buf_is_attached(unlisted_java, first), "unlisted Java buffer joined the shared server")
local second = open("beta/worker", b)
assert(first ~= second)
local independent = open("alpha/unlisted", a .. "/unlisted")
assert(vim.lsp.buf_is_attached(unlisted_java, independent))
assert(open("beta/api", b) == second)
assert(open("alpha/platform/worker", a) == first)
assert(open("alpha/products/api", a, "java") == first)
open("single/api", dir .. "/single/api")
assert(vim.tbl_count(imports) == 4)
assert(vim.deep_equal(imports[a], {
  a .. "/products/api/build.gradle.kts",
  a .. "/products/app/build.gradle",
  a .. "/products-extra/api/build.gradle.kts",
  a .. "/platform/worker/build.gradle",
}))
assert(vim.deep_equal(imports[b], { b .. "/api/build.gradle.kts", b .. "/worker/build.gradle.kts" }))
assert(#imports[a .. "/unlisted"] == 0 and #imports[dir .. "/single/api"] == 0)
for _, client in ipairs(vim.lsp.get_clients()) do
  client:stop(true)
end
print("PASS: launch directory scopes, Kotlin group reuse, distinct imports, Java attachment, standalone fallback")
