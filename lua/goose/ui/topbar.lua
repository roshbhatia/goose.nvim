local M = {}

local state = require("goose.state")

local LABELS = {
  NEW_SESSION_TITLE = "New session",
}

local function format_model_info()
  local info = require("goose.info").parse_goose_info()
  local config = require("goose.config").get()
  local parts = {}

  if config.ui.display_model then
    local model = info.goose_model and (info.goose_model:match("[^/]+$") or info.goose_model) or ""
    if model ~= "" then
      table.insert(parts, model)
    end
  end

  if config.ui.display_goose_mode then
    local mode = info.goose_mode
    if mode then
      table.insert(parts, "[" .. mode .. "]")
    end
  end

  return table.concat(parts, " ")
end


local function create_winbar_text(description, model_info, win_width)
  local available_width = win_width - 2 -- 2 padding spaces
  
  -- Ensure minimum width for both components to prevent text jumping during resize
  local min_desc_width = math.min(30, math.floor(available_width * 0.6))
  local min_model_width = math.min(20, math.floor(available_width * 0.4))
  
  -- If we don't have enough space, prioritize the description
  if available_width < min_desc_width + min_model_width then
    min_model_width = math.max(10, available_width - min_desc_width)
  end
  
  -- Truncate description if needed
  local desc_display = description
  if #description > min_desc_width then
    desc_display = description:sub(1, min_desc_width - 3) .. "..."
  end
  
  -- Truncate model info if needed
  local model_display = model_info
  if #model_info > min_model_width then
    model_display = "..." .. model_info:sub(-min_model_width + 3)
  end

  -- Calculate padding to keep components in stable positions
  local padding = string.rep(" ", math.max(0, available_width - #desc_display - #model_display))
  
  return string.format(" %s%s%s ", desc_display, padding, model_display)
end

local function update_winbar_highlights(win_id)
  local current = vim.api.nvim_win_get_option(win_id, 'winhighlight')
  local parts = vim.split(current, ",")

  -- Remove any existing winbar highlights
  parts = vim.tbl_filter(function(part)
    return not part:match("^WinBar:") and not part:match("^WinBarNC:")
  end, parts)

  if not vim.tbl_contains(parts, "Normal:GooseNormal") then
    table.insert(parts, "Normal:GooseNormal")
  end

  table.insert(parts, "WinBar:GooseSessionDescription")
  table.insert(parts, "WinBarNC:GooseSessionDescription")

  vim.api.nvim_win_set_option(win_id, 'winhighlight', table.concat(parts, ","))
end

local function get_session_desc()
  local session_desc = LABELS.NEW_SESSION_TITLE

  if state.active_session then
    local session = require('goose.session').get_by_name(state.active_session.name)
    if session and session.description ~= "" then
      session_desc = session.description
    end
  end

  return session_desc
end

function M.render()
  local win = state.windows.output_win

  vim.schedule(function()
    vim.wo[win].winbar = create_winbar_text(
      get_session_desc(),
      format_model_info(),
      vim.api.nvim_win_get_width(win)
    )

    update_winbar_highlights(win)
  end)
end

return M
