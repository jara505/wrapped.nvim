---@class Wrapped
local M = {}

local state = require "wrapped.state"
local git = require "wrapped.core.git"
local plugins = require "wrapped.core.plugins"
local files = require "wrapped.core.files"
local loading = require "wrapped.ui.loading"

---Check whether the configured path matches the Neovim config dir.
---@return boolean
local function is_nvim_config_path()
  local p = state.config.path or ""
  if p == "" then return false end
  if p:sub(1, 1) == "~" then p = (os.getenv "HOME" or "") .. p:sub(2) end
  local resolved = vim.fn.resolve(vim.fn.fnamemodify(p, ":p")):gsub("/+$", "")
  local nvim_cfg = vim.fn.resolve(vim.fn.stdpath "config"):gsub("/+$", "")
  return resolved == nvim_cfg
end

---@param opts? WrappedConfig
M.setup = function(opts)
  state.config = vim.tbl_deep_extend("force", state.config, opts or {})
  if not state.config.path or state.config.path == "" then
    local cwd = vim.fn.getcwd()
    local git_dir = cwd .. "/.git"

    if vim.fn.isdirectory(git_dir) == 1 then
      state.config.path = cwd
    else
      vim.notify(
        "[wrapped] No se detectó repositorio git en el directorio actual.\n"
          .. "Por favor especificá una ruta con `require('wrapped').setup({ path = '/tu/repo' })`",
        vim.log.levels.ERROR
      )
      return
    end
  end

  -- Validate keys configuration
  local valid_keys = { close = true, refresh = true, prev_year = true, next_year = true }
  local user_keys = state.config.keys or {}
  for key in pairs(user_keys) do
    if not valid_keys[key] then
      vim.notify(
        "[wrapped] Unknown key: " .. key .. ". Valid keys: close, refresh, prev_year, next_year",
        vim.log.levels.WARN
      )
    end
  end
end

M.run = function()
  -- Validar path antes de ejecutar
  if not state.config.path or state.config.path == "" then
    local cwd = vim.fn.getcwd()
    local git_dir = cwd .. "/.git"

    if vim.fn.isdirectory(git_dir) == 1 then
      state.config.path = cwd
    else
      vim.notify(
        "[wrapped] No se detectó repositorio git en el directorio actual.\n"
          .. "Por favor especificá una ruta con `require('wrapped').setup({ path = '/tu/repo' })`",
        vim.log.levels.ERROR
      )
      return
    end
  end

  state.show_plugins = is_nvim_config_path()

  ---@type Wrapped.Results
  local results = {}
  local total = state.show_plugins and 3 or 2
  local done = 0

  loading.open()

  local function check()
    done = done + 1
    if done == total then
      require("wrapped.ui").open(results)
      loading.close()
    end
  end

  git.get_all_data_async(state.heatmap_year, function(data)
    results.git = data
    check()
  end)

  files.get_stats_async(function(stats)
    results.files = stats
    check()
  end)

  if state.show_plugins then
    plugins.get_history_async(function(history)
      results.plugins = history
      check()
    end)
  end
end

return M
