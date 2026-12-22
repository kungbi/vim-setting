-- Prefer cached Java sources for types and enum constants. Preserve other server results.
local M = {}
local cache = {}
local type_nodes = {
  annotation_type_declaration = true,
  class_declaration = true,
  interface_declaration = true,
  enum_declaration = true,
  record_declaration = true,
}

local function split_uri(uri)
  local archive, entry = uri:match("^(jar://.-)!/(.+)$")
  if not archive or entry:find("%%") then
    return
  end
  return vim.uri_to_fname(archive:gsub("^jar:", "file:")), entry
end

local function read_source(uri)
  if cache[uri] then
    return cache[uri]
  end
  local archive, entry = split_uri(uri)
  if not archive or not archive:match("%-sources%.jar$") or not entry:match("%.java$") then
    return
  end
  local result = vim.system({ "/usr/bin/unzip", "-p", archive, entry }, { text = true }):wait(2000)
  if result.code ~= 0 or not result.stdout or #result.stdout > 1024 * 1024 then
    return
  end
  local text = result.stdout:gsub("\r\n", "\n")
  cache[uri] = { text = text, lines = vim.split(text, "\n", { plain = true }) }
  return cache[uri]
end

local function source_uri(binary_uri)
  local archive, entry = split_uri(binary_uri)
  if not archive or not entry:match("%.class$") or entry:find("$", 1, true) then
    return
  end
  local name = vim.fs.basename(archive):gsub("%.jar$", "-sources.jar")
  local directory = vim.fs.dirname(archive)
  local candidates = { directory .. "/" .. name }
  -- Gradle stores the binary and sources under different content-hash directories.
  if archive:find("/caches/modules-2/files-2.1/", 1, true) then
    local version_dir = vim.fs.dirname(directory)
    for child, kind in vim.fs.dir(version_dir) do
      if kind == "directory" then
        candidates[#candidates + 1] = version_dir .. "/" .. child .. "/" .. name
      end
    end
  end
  local found = {}
  for _, candidate in ipairs(candidates) do
    if vim.uv.fs_stat(candidate) and not vim.tbl_contains(found, candidate) then
      found[#found + 1] = candidate
    end
  end
  if #found ~= 1 then
    return
  end
  local uri = vim.uri_from_fname(found[1]):gsub("^file:", "jar:") .. "!/" .. entry:gsub("%.class$", ".java")
  return uri, entry:match("([^/]+)%.class$")
end

local function declaration(source, name, member)
  local parser = vim.treesitter.get_string_parser(source.text, "java")
  local matches = {}
  local function walk(node)
    if type_nodes[node:type()] then
      local identifier = node:field("name")[1]
      if identifier and vim.treesitter.get_node_text(identifier, source.text) == name then
        if not member then
          matches[#matches + 1] = identifier
        elseif node:type() == "enum_declaration" then
          for child in node:field("body")[1]:iter_children() do
            if child:type() == "enum_constant" then
              local id = child:field("name")[1]
              if id and vim.treesitter.get_node_text(id, source.text) == member then
                matches[#matches + 1] = id
              end
            end
          end
        end
      end
    end
    for child in node:iter_children() do
      walk(child)
    end
  end
  walk(parser:parse()[1]:root())
  if #matches ~= 1 then
    return
  end
  local row, col, end_row, end_col = matches[1]:range()
  return row, col, end_row, end_col
end

local function prefer_source(client, location)
  local binary_uri = location.targetUri or location.uri
  local selection = location.targetSelectionRange or location.range
  if not binary_uri or not selection then
    return location
  end
  local uri, name = source_uri(binary_uri)
  M.last_error = nil
  M.last_attempt = { binary_uri = binary_uri, source_uri = uri, name = name, phase = "source lookup" }
  if not uri then
    return location
  end
  local source = read_source(uri)
  M.last_attempt.source_found = source ~= nil
  if not source then
    return location
  end
  -- Check the server's target before changing a definition location.
  local response = client:request_sync("workspace/executeCommand", {
    command = "decompile",
    arguments = { binary_uri },
  }, 3000, 0)
  local code = response and response.result and response.result.code
  local line = code and vim.split(code, "\n", { plain = true })[selection.start.line + 1]
  M.last_attempt.compiled_line = line
  local escaped = name:gsub("(%W)", "%%%1")
  if not line then
    return location
  end
  local member
  if
    not line:find("%f[%w](class)%s+" .. escaped .. "%f[%W]")
    and not line:find("%f[%w]interface%s+" .. escaped .. "%f[%W]")
    and not line:find("%f[%w]enum%s+" .. escaped .. "%f[%W]")
    and not line:find("%f[%w]record%s+" .. escaped .. "%f[%W]")
  then
    local col = vim.str_byteindex(line, client.offset_encoding, selection.start.character, false)
    member = line:sub(col + 1):match("^([%a_][%w_]*)")
    if not member then
      return location
    end
  end
  local row, col, end_row, end_col = declaration(source, name, member)
  M.last_attempt.source_row = row
  if not row then
    return location
  end
  local encoding = client.offset_encoding
  local range = {
    start = { line = row, character = vim.str_utfindex(source.lines[row + 1], encoding, col, false) },
    ["end"] = { line = end_row, character = vim.str_utfindex(source.lines[end_row + 1], encoding, end_col, false) },
  }
  local result = vim.deepcopy(location)
  if result.targetUri then
    result.targetUri, result.targetRange, result.targetSelectionRange = uri, range, range
  else
    result.uri, result.range = uri, range
  end
  M.last_resolution = { binary_uri = binary_uri, source_uri = uri, range = range }
  return result
end

function M.attach(client)
  if client.name ~= "kotlin_lsp" or client._kotlin_original_sources then
    return
  end
  client._kotlin_original_sources = true
  local request = client.request
  client.request = function(self, method, params, handler, bufnr)
    if handler and (method == "textDocument/definition" or method == "textDocument/typeDefinition") then
      local original = handler
      handler = function(err, result, ctx, config)
        if not err and type(result) == "table" then
          local function rewrite(location)
            local ok, mapped = pcall(prefer_source, self, location)
            if not ok then
              M.last_error = tostring(mapped)
            end
            return ok and mapped or location
          end
          if result.uri or result.targetUri then
            result = rewrite(result)
          else
            result = vim.tbl_map(rewrite, result)
          end
        end
        return original(err, result, ctx, config)
      end
    end
    return request(self, method, params, handler, bufnr)
  end
end

function M.setup()
  local decompiler = require("kotlin.decompiler")
  if not decompiler._original_java_sources then
    decompiler._original_java_sources = true
    local open = decompiler.open_classfile
    decompiler.open_classfile = function(uri)
      local source = read_source(uri)
      if not source then
        return open(uri)
      end
      local buf = vim.fn.bufnr(uri)
      if buf < 0 then
        return open(uri)
      end
      vim.bo[buf].modifiable = true
      vim.api.nvim_buf_set_lines(buf, 0, -1, false, source.lines)
      vim.bo[buf].modifiable = false
      vim.bo[buf].modified = false
      vim.bo[buf].readonly = true
      vim.bo[buf].swapfile = false
      vim.bo[buf].buflisted = true
      vim.bo[buf].buftype = "nowrite"
      vim.bo[buf].filetype = "java"
      pcall(vim.treesitter.start, buf, "java")
    end
  end
  local group = vim.api.nvim_create_augroup("KotlinOriginalSources", { clear = true })
  vim.api.nvim_create_autocmd("LspAttach", {
    group = group,
    callback = function(args)
      local client = vim.lsp.get_client_by_id(args.data.client_id)
      if client then
        M.attach(client)
      end
    end,
  })
  for _, client in ipairs(vim.lsp.get_clients({ name = "kotlin_lsp" })) do
    M.attach(client)
  end
end

return M
