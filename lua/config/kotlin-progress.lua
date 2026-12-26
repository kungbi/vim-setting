local M = {}
local api = vim.api
local active = {}
local batch

-- kotlin.nvim combines the output of concurrent imports in one scratch buffer.
-- Count a batch from the first Importing event until the last one finishes.
local function log_buffer()
  local buf = vim.fn.bufnr("kotlin-lsp://build-log")
  if buf > 0 and api.nvim_buf_is_loaded(buf) then
    -- kotlin.nvim replaces a scratch buffer's initial blank line on first write.
    if api.nvim_buf_line_count(buf) > 1 or api.nvim_buf_get_lines(buf, 0, 1, false)[1] ~= "" then
      return buf
    end
  end
end

local function begin(client, token, resume)
  if not batch then
    local buf = log_buffer()
    batch = {
      buf = buf,
      offset = (not resume and buf) and api.nvim_buf_line_count(buf) or 0,
      expected = 0,
      started = 0,
      success = 0,
      failed = 0,
    }
  end
  if active[client.id] == token then
    return
  end
  active[client.id] = token
  for _, project in ipairs((client.config.init_options or {}).projects or {}) do
    if project.type == "gradle" then
      batch.expected = batch.expected + 1
    end
  end
end

local function update()
  local buf = log_buffer()
  if not buf or (buf == batch.buf and batch.tick == api.nvim_buf_get_changedtick(buf)) then
    return
  end
  if batch.buf ~= buf or api.nvim_buf_line_count(buf) < batch.offset then
    batch.offset = 0
  end
  -- A successful build also emits "Gradle execution complete". Count only
  -- Gradle's final result, never individual tasks or the extra notification.
  for _, line in ipairs(api.nvim_buf_get_lines(buf, batch.offset, -1, false)) do
    if line == "== Gradle import started ==" then
      batch.started = batch.started + 1
    elseif line:match("^BUILD SUCCESSFUL") then
      batch.success = batch.success + 1
    elseif line:match("^BUILD FAILED") then
      batch.failed = batch.failed + 1
    end
  end
  batch.buf = buf
  batch.offset = api.nvim_buf_line_count(buf)
  batch.tick = api.nvim_buf_get_changedtick(buf)
end

function M.status()
  if not batch then
    return ""
  end
  for id, token in pairs(active) do
    local client = vim.lsp.get_client_by_id(id)
    if not client or client.progress.pending[token] ~= "Importing" then
      active[id] = nil
    end
  end
  if not next(active) then
    batch = nil
    return ""
  end
  update()
  local total = math.max(batch.expected, batch.started)
  if total == 0 then
    return ""
  end
  local text = ("Gradle %d/%d"):format(batch.success + batch.failed, total)
  return batch.failed > 0 and (text .. " (" .. batch.failed .. " failed)") or text
end

function M.setup()
  api.nvim_create_autocmd("LspProgress", {
    group = api.nvim_create_augroup("KotlinGradleProgress", { clear = true }),
    pattern = { "begin", "end" },
    callback = function(ev)
      local params = ev.data.params
      if params.value.title ~= "Importing" then
        return
      end
      local client = vim.lsp.get_client_by_id(ev.data.client_id)
      if client and client.name == "kotlin_lsp" then
        if params.value.kind == "begin" then
          begin(client, params.token)
        else
          M.status()
        end
      end
    end,
  })
  -- The statusline can load after the language server has started.
  for _, client in ipairs(vim.lsp.get_clients({ name = "kotlin_lsp" })) do
    for token, title in pairs(client.progress.pending) do
      if title == "Importing" then
        begin(client, token, true)
      end
    end
  end
end

return M
