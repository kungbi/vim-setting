local M = {}

local function valid_member(path)
  if type(path) ~= "string" or path == "" or vim.startswith(path, "~") then
    return false
  end
  for part in vim.gsplit(path, "/", { plain = true }) do
    if part == "" or part == "." or part == ".." then
      return false
    end
  end
  return true
end

local function gradle_build(dir)
  if vim.uv.fs_stat(dir .. "/.disable-kotlin-lsp") then
    return
  end
  for _, name in ipairs({ "build.gradle.kts", "build.gradle" }) do
    local file = vim.fs.joinpath(dir, name)
    if vim.fn.filereadable(file) == 1 then
      return file
    end
  end
end

-- Limit each configured group to the subtree Neovim was started in. Starting
-- above a group still uses its own root for the server and index directory.
function M.read(path, launch_dir)
  local groups = {}
  local data = vim.json.decode(table.concat(vim.fn.readfile(path), "\n"))
  for parent, members in pairs(data) do
    assert(type(parent) == "string" and vim.islist(members), "Expected a map of parent paths to project lists")
    local root = vim.fs.normalize(parent)
    assert(vim.startswith(root, "/"), "Expected an absolute path or ~/path")
    local group = { root = vim.fs.relpath(root, launch_dir) and launch_dir or root, projects = {} }
    local dirs = {}
    for _, name in ipairs(members) do
      assert(valid_member(name), "Expected a relative Gradle project path under " .. root)
      local dir = vim.fs.joinpath(root, name)
      if not dirs[dir] and vim.fs.relpath(launch_dir, dir) then
        local file = gradle_build(dir)
        if file then
          dirs[dir] = true
          table.insert(group.projects, { type = "gradle", path = vim.uri_from_fname(file) })
        end
      end
    end
    if #group.projects > 1 then
      for dir in pairs(dirs) do
        assert(not groups[dir], "Gradle project belongs to multiple groups: " .. dir)
        groups[dir] = group
      end
    end
  end
  return groups
end

function M.setup(launch_dir, path)
  path = path or vim.fn.stdpath("config") .. "/kotlin-workspaces.json"
  if M.enabled or vim.fn.filereadable(path) == 0 then
    return
  end
  local ok, groups = pcall(M.read, path, launch_dir)
  if not ok then
    vim.notify(path .. "\n" .. tostring(groups), vim.log.levels.WARN)
    return
  end
  if not next(groups) then
    return
  end
  M.enabled = true
  local kotlin = require("kotlin")

  -- kotlin.nvim rebuilds its config on every FileType, including for buffers
  -- from other groups. Route only after it resolves the individual Gradle root,
  -- before Neovim chooses a client and kotlin.nvim chooses its index directory.
  local start = vim.lsp.start
  vim.lsp.start = function(config, opts)
    local group = config.name == "kotlin_lsp" and groups[config.root_dir]
    if group and type(config.cmd) == "function" and config.init_options then
      local before_init = config.before_init
      local on_init = config.on_init
      config = vim.tbl_extend("force", config, {
        root_dir = group.root,
        init_options = vim.deepcopy(config.init_options),
        before_init = function(params, client_config)
          if before_init then
            before_init(params, client_config)
          end
          client_config.init_options.projects = vim.deepcopy(group.projects)
          params.initializationOptions = client_config.init_options
        end,
        on_init = function(client, result)
          if on_init then
            on_init(client, result)
          end
          -- kotlin.nvim automatically attaches all open Java files below the
          -- common parent. Keep only those whose Gradle root is in this group.
          for buf in pairs(client.attached_buffers) do
            if vim.bo[buf].filetype == "java" and groups[kotlin.resolve_root_for_buffer(buf)] ~= group then
              vim.lsp.buf_detach_client(buf, client.id)
            end
          end
        end,
      })
    end
    return start(config, opts)
  end

  -- Java buffers may join an existing Kotlin server, but never start one.
  local running = kotlin.running_client_for
  kotlin.running_client_for = function(root, buf)
    return running(groups[root] and groups[root].root or root, buf)
  end
end

return M
