local M = {}
local api = vim.api
local ns = api.nvim_create_namespace("kotlin_unused_functions")
local query

local function enabled(buf)
  return api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype == "kotlin" and vim.bo[buf].buftype == ""
    and vim.b[buf].kotlin_unused_enabled ~= false
end

local function clear(buf)
  vim.b[buf].kotlin_unused_scan = (vim.b[buf].kotlin_unused_scan or 0) + 1
  api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  return vim.b[buf].kotlin_unused_scan
end

local function scan(buf)
  if not enabled(buf) then return end
  local client = vim.lsp.get_clients({ bufnr = buf, name = "kotlin_lsp", method = "textDocument/references" })[1]
  if not client then return end
  local scan_id = clear(buf)
  local parser = vim.treesitter.get_parser(buf, "kotlin", { error = false })
  if not parser then return end
  local tree = parser:parse()[1]
  if not tree then return end

  -- ponytail: only plain private functions; annotations and special modifiers may have implicit callers.
  query = query or vim.treesitter.query.parse("kotlin", [[
    ((function_declaration (modifiers) @_modifiers (simple_identifier) @name)
     (#eq? @_modifiers "private"))
  ]])
  local ranges = {}
  for id, node in query:iter_captures(tree:root(), buf) do
    if query.captures[id] == "name" then ranges[#ranges + 1] = { node:range() } end
  end
  local tick = api.nvim_buf_get_changedtick(buf)
  vim.b[buf].kotlin_unused_tick = tick
  local doc = vim.lsp.util.make_text_document_params(buf)
  local function current()
    return api.nvim_buf_is_loaded(buf) and vim.b[buf].kotlin_unused_scan == scan_id
      and api.nvim_buf_get_changedtick(buf) == tick
  end
  -- Issue one reference request at a time per buffer.
  local function check(i)
    if not ranges[i] or not current() then return end
    local row, col, end_row, end_col = unpack(ranges[i])
    local line = api.nvim_buf_get_lines(buf, row, row + 1, false)[1]
    local char = vim.str_utfindex(line, client.offset_encoding, col)
    client:request("textDocument/references", {
      textDocument = doc,
      position = { line = row, character = char },
      context = { includeDeclaration = true },
    }, function(err, locations)
      if not current() then return end
      -- A lone verified declaration means no references; an empty reply proves nothing.
      local only = not err and type(locations) == "table" and #locations == 1 and locations[1]
      local pos = only and only.uri == doc.uri and only.range.start
      if pos and pos.line == row and pos.character == char then
        api.nvim_buf_set_extmark(buf, ns, row, col, {
          end_row = end_row, end_col = end_col,
          hl_group = "DiagnosticUnnecessary", priority = vim.hl.priorities.diagnostics,
        })
      end
      check(i + 1)
    end, buf)
  end
  check(1)
end

function M.setup()
  api.nvim_create_user_command("KotlinUnusedFunctions", function(opts)
    local buf = api.nvim_get_current_buf()
    if vim.bo[buf].filetype ~= "kotlin" or vim.bo[buf].buftype ~= "" then return end
    vim.b[buf].kotlin_unused_enabled = not opts.bang
    if opts.bang then clear(buf) else scan(buf) end
  end, { bang = true, force = true, desc = "Dim unreferenced private Kotlin functions in this buffer (! to disable)" })

  local group = api.nvim_create_augroup("KotlinUnusedFunctions", { clear = true })
  api.nvim_create_autocmd("LspAttach", {
    group = group,
    callback = function(ev)
      local client = vim.lsp.get_client_by_id(ev.data.client_id)
      if client and client.name == "kotlin_lsp" then
        -- Neovim records the attached buffer after LspAttach returns.
        vim.schedule(function() scan(ev.buf) end)
      end
    end,
  })
  local indexing = {}
  api.nvim_create_autocmd("LspProgress", {
    group = group,
    callback = function(ev)
      local client = vim.lsp.get_client_by_id(ev.data.client_id)
      if not client or client.name ~= "kotlin_lsp" then return end
      local params = ev.data.params
      indexing[client.id] = indexing[client.id] or {}
      local pending = indexing[client.id]
      if params.value.kind == "begin" and params.value.title == "Indexing" then
        pending[params.token] = true
      elseif params.value.kind == "end" and pending[params.token] then
        pending[params.token] = nil
        if next(pending) == nil then
          for buf in pairs(client.attached_buffers) do scan(buf) end
        end
      end
    end,
  })
  api.nvim_create_autocmd("BufWritePost", {
    group = group, pattern = "*.kt",
    callback = function(ev) scan(ev.buf) end,
  })
  api.nvim_create_autocmd({ "BufEnter", "CursorHold" }, {
    group = group, pattern = "*.kt",
    callback = function(ev)
      if vim.b[ev.buf].kotlin_unused_tick ~= api.nvim_buf_get_changedtick(ev.buf) then scan(ev.buf) end
    end,
  })
  api.nvim_create_autocmd({ "TextChanged", "TextChangedI", "TextChangedP" }, {
    group = group, pattern = "*.kt",
    callback = function(ev)
      if enabled(ev.buf) and vim.b[ev.buf].kotlin_unused_tick
        and vim.b[ev.buf].kotlin_unused_tick ~= api.nvim_buf_get_changedtick(ev.buf) then
        clear(ev.buf)
      end
    end,
  })
  scan(api.nvim_get_current_buf())
end

return M
