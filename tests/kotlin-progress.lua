-- Run with nvim --headless -n -i NONE -u ./init.lua -l tests/kotlin-progress.lua
local api = vim.api
local log = dofile(vim.fn.stdpath("data") .. "/lazy/kotlin.nvim/lua/kotlin/intellij.lua")
local progress = require("config.kotlin-progress")
local clients = {}
local function mock(id, total)
  local projects = {}
  for i = 1, total do
    projects[i] = { type = "gradle" }
  end
  clients[id] = {
    id = id,
    name = "kotlin_lsp",
    config = { init_options = { projects = projects } },
    progress = { pending = {} },
  }
  return clients[id]
end

local get, list = vim.lsp.get_client_by_id, vim.lsp.get_clients
vim.lsp.get_client_by_id = function(id)
  return clients[id] or get(id)
end
vim.lsp.get_clients = function(filter)
  if filter and filter.name == "kotlin_lsp" then
    return vim.tbl_values(clients)
  end
  return list(filter)
end

local function event(client, kind, token, title)
  client.progress.pending[token] = kind == "begin" and title or nil
  api.nvim_exec_autocmds("LspProgress", {
    group = "KotlinGradleProgress",
    pattern = kind,
    data = { client_id = client.id, params = { token = token, value = { kind = kind, title = title } } },
  })
end

-- Loading mid-import recovers results from the existing kotlin.nvim buffer.
local main = mock(71, 19)
main.progress.pending[1] = "Importing"
for _ = 1, 19 do
  log.append_build_log("== Gradle import started ==")
end
log.append_build_log("BUILD SUCCESSFUL in 40s\nGradle execution complete\n> Task :prepareKotlinIdeaImport UP-TO-DATE")
log.append_build_log("Gradle execution complete\nBUILD SUCCESSFUL in 8m 51s")
require("lazy").load({ plugins = { "lualine.nvim" } })
progress.setup()
assert(progress.status() == "Gradle 2/19")
assert(require("lualine").statusline(true):find("Gradle 2/19", 1, true))
log.append_build_log("BUILD FAILED in 8m 55s")
assert(progress.status() == "Gradle 3/19 (1 failed)")
event(main, "end", 1, "Importing")
event(main, "begin", 2, "Indexing")
assert(progress.status() == "")

-- A fresh batch excludes old results. Concurrent imports share one output log.
event(main, "begin", 3, "Importing")
assert(progress.status() == "Gradle 0/19")
local other = mock(72, 2)
event(other, "begin", 4, "Importing")
log.append_build_log("== Gradle import started ==\nBUILD SUCCESSFUL in 1s")
assert(progress.status() == "Gradle 1/21")
event(other, "end", 4, "Importing")
assert(progress.status() == "Gradle 1/21")
clients[main.id] = nil
assert(progress.status() == "")

local single = mock(73, 0)
api.nvim_buf_set_lines(log.build_log_bufnr(), 0, -1, false, {})
event(single, "begin", 5, "Importing")
assert(progress.status() == "")
log.append_build_log("== Gradle import started ==")
assert(progress.status() == "Gradle 0/1")
log.append_build_log("BUILD SUCCESSFUL in 8s")
assert(progress.status() == "Gradle 1/1")
event(single, "end", 5, "Importing")
assert(progress.status() == "")
print("PASS: Gradle statusline, live resume, failures, grouped imports, reload, and cleanup")
