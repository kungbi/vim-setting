local M = {}
local api = vim.api
local util = vim.lsp.util
-- Loaded at startup so Kotlin can use Neovim's hover after Noice replaces it.
M.hover = vim.lsp.buf.hover

local function goto_type(buf, win, source, client, params, parser)
  local row, col = unpack(api.nvim_win_get_cursor(win))
  local node = parser:named_node_for_range({ row - 1, col, row - 1, col }, { ignore_injections = false })
  if not node or node:type() ~= "type_identifier" then
    return vim.notify("Move the cursor onto a type in the Kotlin hover", vim.log.levels.INFO)
  end
  local name = vim.treesitter.get_node_text(node, buf)
  local source_buf = api.nvim_win_get_buf(source)
  local function active()
    return api.nvim_get_current_win() == win and api.nvim_win_is_valid(source)
  end
  local function jump(location)
    if not api.nvim_win_is_valid(source) or api.nvim_win_get_buf(source) ~= source_buf then return end
    if api.nvim_win_is_valid(win) then api.nvim_win_close(win, true) end
    api.nvim_set_current_win(source)
    require("config.jump-buffers").track(source, function()
      util.show_document(location, client.offset_encoding, { focus = true })
    end)
  end
  local function workspace_type()
    client:request("workspace/symbol", { query = name }, function(err, symbols)
      if not active() then return end
      local kinds = vim.lsp.protocol.SymbolKind
      local matches = vim.tbl_filter(function(s)
        return s.name == name and s.location and s.location.range
          and vim.tbl_contains({ kinds.Class, kinds.Interface, kinds.Enum, kinds.Struct, kinds.TypeParameter }, s.kind)
      end, not err and type(symbols) == "table" and symbols or {})
      if #matches == 1 then return jump(matches[1].location) end
      if #matches == 0 then return vim.notify("Type definition not found: " .. name, vim.log.levels.INFO) end
      vim.ui.select(matches, {
        prompt = "Type definition: " .. name,
        format_item = function(s) return (s.containerName or s.location.uri) .. " — " .. s.name end,
      }, function(s) if s then jump(s.location) end end)
    end, source_buf)
  end

  -- A source typeDefinition for List<Product> points to List, not its type argument.
  local ancestor = node:parent()
  while ancestor do
    if ancestor:type() == "type_arguments" then return workspace_type() end
    ancestor = ancestor:parent()
  end

  client:request("textDocument/typeDefinition", params, function(err, result)
    if not active() then return end
    local locations = not err and type(result) == "table" and result or {}
    if locations.uri or locations.targetUri then locations = { locations } end
    for _, loc in ipairs(locations) do
      local ok, items = pcall(util.locations_to_items, { loc }, client.offset_encoding)
      local item = ok and items[1]
      if item and item.col > 0 and item.lnum == item.end_lnum
        and item.text:sub(item.col, item.end_col - 1) == name then
        return jump(loc)
      end
    end
    workspace_type()
  end, source_buf)
end

local function render_signature(buf, win)
  local lines = api.nvim_buf_get_lines(buf, 0, -1, false)
  local fence = lines[1]:match("^(```[`]*)kotlin%s*$")
  if not fence or #lines < 3 or lines[#lines]:match("^(`+)%s*$") ~= fence then return end
  -- Keep Markdown for hover content with multiple blocks or accompanying documentation.
  for i = 2, #lines - 1 do
    if lines[i]:match("^%s*```") then return end
  end

  if package.loaded["render-markdown"] then
    api.nvim_buf_call(buf, require("render-markdown").buf_disable)
  end
  vim.treesitter.stop(buf)
  vim.bo[buf].modifiable = true
  api.nvim_buf_set_lines(buf, 0, -1, false, vim.list_slice(lines, 2, #lines - 1))
  vim.bo[buf].modifiable = false
  vim.treesitter.start(buf, "kotlin")
  local height = api.nvim_win_text_height(win, { max_height = api.nvim_win_get_height(win) }).all
  api.nvim_win_set_height(win, math.max(height, 1))
  return true
end

function M.setup()
  api.nvim_create_autocmd("FileType", {
    group = api.nvim_create_augroup("KotlinHover", { clear = true }),
    pattern = "markdown",
    -- FileType executes in the new buffer; defer until back in the source window.
    callback = vim.schedule_wrap(function(ev)
      local source = api.nvim_get_current_win()
      local source_buf = api.nvim_win_get_buf(source)
      if vim.bo[source_buf].filetype ~= "kotlin" then return end
      local win = vim.b[source_buf].lsp_floating_preview
      if not win or not api.nvim_win_is_valid(win) or api.nvim_win_get_buf(win) ~= ev.buf
        or vim.w[win]["textDocument/hover"] ~= source_buf or vim.b[ev.buf].kotlin_hover_initialized then return end
      -- Lazy-loading the Markdown renderer can replay the FileType event.
      vim.b[ev.buf].kotlin_hover_initialized = true

      api.nvim_win_set_config(win, { border = "rounded" })
      local hl = vim.wo[win].winhighlight
      vim.wo[win].winhighlight = (hl == "" and "" or hl .. ",") .. "NormalFloat:Pmenu,FloatBorder:Pmenu"
      local lang = render_signature(ev.buf, win) and "kotlin" or "markdown"
      local parser = vim.treesitter.get_parser(ev.buf, lang)
      if not parser then return end
      parser:parse(true)

      local client = vim.lsp.get_clients({ bufnr = source_buf, name = "kotlin_lsp" })[1]
      if not client then return end
      local params = util.make_position_params(source, client.offset_encoding)
      vim.keymap.set("n", "gd", function()
        goto_type(ev.buf, win, source, client, params, parser)
      end, { buffer = ev.buf, desc = "Go to Kotlin hover type definition" })
    end),
  })
end

return M
