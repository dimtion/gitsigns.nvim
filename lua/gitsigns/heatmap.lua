local async = require('gitsigns.async')
local debounce = require('gitsigns.debounce')
local cache = require('gitsigns.cache').cache
local config = require('gitsigns.config').config
local get_temp_hl = require('gitsigns.highlight').get_temp_hl

local api = vim.api

local M = {}

M.enabled = false

local ns = api.nvim_create_namespace('gitsigns_heatmap')

--- @param bufnr integer
function M.clear(bufnr)
  api.nvim_buf_clear_namespace(bufnr, ns, 0, -1)
end

--- @async
--- @param bufnr integer
local function update(bufnr)
  async.schedule()
  if not api.nvim_buf_is_valid(bufnr) then
    return
  end

  local bcache = cache[bufnr]
  if not bcache or not bcache.git_obj.object_name then
    return
  end

  if not M.enabled then
    M.clear(bufnr)
    return
  end

  bcache:get_blame(nil)

  if not cache[bufnr] then
    return
  end

  local blame = bcache.blame
  if not blame then
    return
  end

  local min_time, max_time = bcache:get_blame_times()

  api.nvim_buf_clear_namespace(bufnr, ns, 0, -1)

  for lnum, info in pairs(blame.entries) do
    if info then
      local hl = get_temp_hl(min_time, max_time, info.commit.author_time, 0.5, true)
      pcall(api.nvim_buf_set_extmark, bufnr, ns, lnum - 1, 0, {
        id = lnum,
        sign_text = '┃',
        sign_hl_group = hl,
        priority = math.max(1, config.sign_priority - 1),
      })
    end
  end
end

local update_throttled = debounce.throttle_async({ hash = 1 }, update)

M.update = debounce.debounce_trailing(
  function()
    return config.update_debounce * 5
  end,
  --- @param bufnr integer
  function(bufnr)
    async.run(update_throttled, bufnr):raise_on_error()
  end
)

--- @param value boolean|nil Value to set. If `nil` the current value is inverted.
--- @return boolean : Current value
function M.toggle(value)
  if value ~= nil then
    M.enabled = value
  else
    M.enabled = not M.enabled
  end
  for bufnr in pairs(cache) do
    if M.enabled then
      M.update(bufnr)
    else
      M.clear(bufnr)
    end
  end
  return M.enabled
end

return M
