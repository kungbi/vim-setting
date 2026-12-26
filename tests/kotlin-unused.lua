-- Run from the config root: nvim --headless -u NONE -l tests/kotlin-unused.lua
local api = vim.api
local buf = api.nvim_get_current_buf()
api.nvim_buf_set_name(buf, "UnusedProbe.kt")
vim.bo[buf].filetype = "kotlin"
api.nvim_buf_set_lines(buf, 0, -1, false, {
  "private fun used() = 1",
  "private fun unused() = 2",
  "private fun unresolved() = 3",
  "@Example private fun annotated() = 4",
  "fun publicApi() = used()",
})
local requests = {}
local client = { offset_encoding = "utf-16" }
function client:request(method, params, callback)
  assert(method == "textDocument/references" and params.context.includeDeclaration)
  local row = params.position.line
  requests[#requests + 1] = row
  local ref = { uri = params.textDocument.uri, range = { start = params.position } }
  local use = { uri = params.textDocument.uri, range = { start = { line = 4, character = 18 } } }
  vim.schedule(function() callback(nil, row == 0 and { ref, use } or row == 1 and { ref } or {}) end)
  return true
end
local get_clients = vim.lsp.get_clients
local attached = false
client.id = 123
client.name = "kotlin_lsp"
client.attached_buffers = { [buf] = true }
vim.lsp.get_clients = function(filter)
  if filter and filter.name == "kotlin_lsp" then return attached and { client } or {} end
  return get_clients(filter)
end
vim.lsp.get_client_by_id = function(id) return id == 123 and client or nil end
local feature = dofile("lua/config/kotlin-unused.lua")
feature.setup()
assert(#requests == 0)
attached = true
api.nvim_exec_autocmds("LspAttach", { buffer = buf, data = { client_id = 123 } })
local ns = assert(api.nvim_get_namespaces().kotlin_unused_functions)
local function marks() return api.nvim_buf_get_extmarks(buf, ns, 0, -1, { details = true }) end
assert(vim.wait(1000, function() return #requests == 3 and #marks() == 1 end))
assert(vim.deep_equal(requests, { 0, 1, 2 }))
local mark = marks()[1]
assert(mark[2] == 1 and mark[3] == 12 and mark[4].end_col == 18 and mark[4].hl_group == "DiagnosticUnnecessary")
-- Saving should refresh an enabled buffer; bang clears and disables further refreshes.
api.nvim_exec_autocmds("BufWritePost", { buffer = buf })
assert(vim.wait(1000, function() return #requests == 6 and #marks() == 1 end))
api.nvim_buf_set_lines(buf, 5, 5, false, { "" })
api.nvim_exec_autocmds("TextChanged", { buffer = buf })
assert(#marks() == 0)
api.nvim_exec_autocmds("CursorHold", { buffer = buf })
assert(vim.wait(1000, function() return #requests == 9 and #marks() == 1 end))
local function progress(kind, title)
  api.nvim_exec_autocmds("LspProgress", { data = {
    client_id = 123, params = { token = "project", value = { kind = kind, title = title } },
  } })
end
progress("begin", "Indexing")
progress("end")
assert(vim.wait(1000, function() return #requests == 12 and #marks() == 1 end))
vim.cmd("KotlinUnusedFunctions!")
api.nvim_exec_autocmds("BufWritePost", { buffer = buf })
api.nvim_exec_autocmds("LspAttach", { buffer = buf, data = { client_id = 123 } })
progress("begin", "Indexing")
progress("end")
assert(not vim.wait(30, function() return #requests > 12 end) and #marks() == 0)
print("PASS: automatic attach, idle, save and indexing refresh; buffer opt-out and exclusions")
