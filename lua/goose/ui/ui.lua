local M = {}

local state = require("goose.state")
local renderer = require("goose.ui.output_renderer")

function M.scroll_to_bottom()
	local line_count = vim.api.nvim_buf_line_count(state.windows.output_buf)
	vim.api.nvim_win_set_cursor(state.windows.output_win, { line_count, 0 })

	vim.defer_fn(function()
		renderer.render_markdown()
	end, 200)
end

function M.close_windows(windows)
	if not windows then
		return
	end

	if M.is_goose_focused() then
		M.return_to_last_code_win()
	end

	renderer.stop()

	local config = require("goose.config").get()
	local window_type = config.ui.type or "float"

	-- Close windows and delete buffers
	if window_type == "split" then
		-- For split windows, we need to be more careful when closing
		local layout = config.ui.layout or "right"

		-- Identify and store all windows related to goose
		local goose_windows = { windows.input_win, windows.output_win }

		-- If we're using center layout, we may have padding windows to close
		if layout == "center" then
			-- Find and close padding windows (empty buffers to the sides of goose windows)
			local all_windows = vim.api.nvim_list_wins()

			for _, win in ipairs(all_windows) do
				local buf = vim.api.nvim_win_get_buf(win)
				local buf_name = vim.api.nvim_buf_get_name(buf)

				-- Check if this is a padding window (empty buffer)
				local line_count = vim.api.nvim_buf_line_count(buf)
				if line_count <= 1 and buf_name == "" then
					-- Check if window is adjacent to one of our windows
					local win_pos = vim.api.nvim_win_get_position(win)
					if win ~= windows.input_win and win ~= windows.output_win then
						table.insert(goose_windows, win)
					end
				end
			end
		end

		-- Close all goose windows
		for _, win in ipairs(goose_windows) do
			if vim.api.nvim_win_is_valid(win) then
				vim.api.nvim_win_close(win, true)
			end
		end
	else
		-- For floating windows, use pcall as before
		pcall(vim.api.nvim_win_close, windows.input_win, true)
		pcall(vim.api.nvim_win_close, windows.output_win, true)
	end

	-- Delete buffers
	pcall(vim.api.nvim_buf_delete, windows.input_buf, { force = true })
	pcall(vim.api.nvim_buf_delete, windows.output_buf, { force = true })

	-- Clear autocmd groups
	pcall(vim.api.nvim_del_augroup_by_name, "GooseResize")
	pcall(vim.api.nvim_del_augroup_by_name, "GooseWindows")

	state.windows = nil
end

function M.return_to_last_code_win()
	local last_win = state.last_code_win_before_goose
	if last_win and vim.api.nvim_win_is_valid(last_win) then
		vim.api.nvim_set_current_win(last_win)
	end
end

function M.create_windows()
	local configurator = require("goose.ui.window_config")
	local config = require("goose.config").get()
	local input_buf = vim.api.nvim_create_buf(false, true)
	local output_buf = vim.api.nvim_create_buf(false, true)
	local window_type = config.ui.type or "float"

	require("goose.ui.highlight").setup()

	-- Set buffer options early
	vim.api.nvim_buf_set_option(input_buf, "filetype", "goose-input")
	vim.api.nvim_buf_set_option(output_buf, "filetype", "goose-output")

	local input_win, output_win

	if window_type == "split" then
		-- Create actual split windows
		local original_win = vim.api.nvim_get_current_win()
		local layout = config.ui.layout or "right"
		local split_cmd_prefix = ""

		-- Determine split position based on layout
		if layout == "center" then
			-- For center layout, we'll create windows in the center of the screen
			-- First get the total columns
			local total_width = vim.api.nvim_get_option("columns")
			local win_width = math.floor(total_width * config.ui.window_width)

			-- Calculate padding on each side
			local padding = math.floor((total_width - win_width) / 2)
			if padding > 0 then
				-- First create a vertical split to set the width
				vim.cmd("vnew")
				vim.cmd("wincmd H") -- Move to the left edge
				vim.cmd("vertical resize " .. padding)

				-- Now create the output window
				vim.cmd("vnew")
				vim.cmd("vertical resize " .. win_width)
				output_win = vim.api.nvim_get_current_win()
				vim.api.nvim_win_set_buf(output_win, output_buf)

				-- Create input window
				vim.cmd("split")
				input_win = vim.api.nvim_get_current_win()
				vim.api.nvim_win_set_buf(input_win, input_buf)

				-- Create the right padding window
				vim.cmd("wincmd l")
				vim.cmd("vnew")
				vim.cmd("vertical resize " .. padding)
			else
				-- If we can't do padding (screen too small), just do a regular split
				vim.cmd("botright split")
				output_win = vim.api.nvim_get_current_win()
				vim.api.nvim_win_set_buf(output_win, output_buf)

				vim.cmd("botright split")
				input_win = vim.api.nvim_get_current_win()
				vim.api.nvim_win_set_buf(input_win, input_buf)
			end
		else
			-- For right layout, put splits on the right side
			split_cmd_prefix = "botright "

			-- Create windows with botright to put them on the right
			vim.cmd(split_cmd_prefix .. "vsplit")
			output_win = vim.api.nvim_get_current_win()
			vim.api.nvim_win_set_buf(output_win, output_buf)

			vim.cmd("split")
			input_win = vim.api.nvim_get_current_win()
			vim.api.nvim_win_set_buf(input_win, input_buf)
		end

		-- Restore focus to original window
		vim.api.nvim_set_current_win(original_win)
	else
		-- Use floating windows
		input_win = vim.api.nvim_open_win(input_buf, false, configurator.base_window_opts)
		output_win = vim.api.nvim_open_win(output_buf, false, configurator.base_window_opts)
	end

	local windows = {
		input_buf = input_buf,
		output_buf = output_buf,
		input_win = input_win,
		output_win = output_win,
	}

	configurator.setup_options(windows)
	configurator.refresh_placeholder(windows)
	configurator.setup_autocmds(windows)
	configurator.setup_resize_handler(windows)
	configurator.setup_keymaps(windows)
	configurator.setup_after_actions(windows)
	configurator.configure_window_dimensions(windows)
	return windows
end

function M.focus_input(opts)
	opts = opts or {}
	local windows = state.windows
	vim.api.nvim_set_current_win(windows.input_win)

	if opts.restore_position and state.last_input_window_position then
		vim.api.nvim_win_set_cursor(0, state.last_input_window_position)
	end
end

function M.focus_output(opts)
	opts = opts or {}

	local windows = state.windows
	vim.api.nvim_set_current_win(windows.output_win)

	if opts.restore_position and state.last_output_window_position then
		vim.api.nvim_win_set_cursor(0, state.last_output_window_position)
	end
end

function M.is_goose_focused()
	if not state.windows then
		return false
	end
	-- are we in a goose window?
	local current_win = vim.api.nvim_get_current_win()
	return M.is_goose_window(current_win)
end

function M.is_goose_window(win)
	local windows = state.windows
	return win == windows.input_win or win == windows.output_win
end

function M.is_output_empty()
	local windows = state.windows
	if not windows or not windows.output_buf then
		return true
	end
	local lines = vim.api.nvim_buf_get_lines(windows.output_buf, 0, -1, false)
	return #lines == 0 or (#lines == 1 and lines[1] == "")
end

function M.clear_output()
	local windows = state.windows

	-- Clear any extmarks/namespaces first
	local ns_id = vim.api.nvim_create_namespace("loading_animation")
	vim.api.nvim_buf_clear_namespace(windows.output_buf, ns_id, 0, -1)

	-- Stop any running timers in the output module
	if renderer._animation.timer then
		pcall(vim.fn.timer_stop, renderer._animation.timer)
		renderer._animation.timer = nil
	end
	if renderer._refresh_timer then
		pcall(vim.fn.timer_stop, renderer._refresh_timer)
		renderer._refresh_timer = nil
	end

	-- Reset animation state
	renderer._animation.loading_line = nil

	-- Clear cache to force refresh on next render
	renderer._cache = {
		last_modified = 0,
		output_lines = nil,
		session_path = nil,
		check_counter = 0,
	}

	-- Clear all buffer content
	vim.api.nvim_buf_set_option(windows.output_buf, "modifiable", true)
	vim.api.nvim_buf_set_lines(windows.output_buf, 0, -1, false, {})
	vim.api.nvim_buf_set_option(windows.output_buf, "modifiable", false)

	require("goose.ui.topbar").render()
	renderer.render_markdown()
end

function M.render_output()
	renderer.render(state.windows, false)
end

function M.stop_render_output()
	renderer.stop()
end

function M.toggle_fullscreen()
	local windows = state.windows
	if not windows then
		return
	end

	local ui_config = require("goose.config").get("ui")
	ui_config.fullscreen = not ui_config.fullscreen
	-- For split windows, fullscreen means maximizing the window size
	if ui_config.type == "split" then
		if ui_config.fullscreen then
			-- Save original window layout
			state.original_win_layout = {}

			-- Safely store the current dimensions
			pcall(function()
				state.original_win_layout.input_height = vim.api.nvim_win_get_height(windows.input_win)
				state.original_win_layout.output_height = vim.api.nvim_win_get_height(windows.output_win)
				state.original_win_layout.input_width = vim.api.nvim_win_get_width(windows.input_win)
				state.original_win_layout.output_width = vim.api.nvim_win_get_width(windows.output_win)
			end)

			-- Maximize windows safely
			local total_height = vim.api.nvim_get_option("lines")
			local total_width = vim.api.nvim_get_option("columns")
			local input_height = math.floor(total_height * ui_config.input_height)
			local output_height = total_height - input_height - 1 -- Account for status line

			-- Apply dimensions safely
			if vim.api.nvim_win_is_valid(windows.input_win) then
				pcall(function()
					vim.api.nvim_win_set_height(windows.input_win, input_height)
				end)
				pcall(function()
					vim.api.nvim_win_set_width(windows.input_win, total_width)
				end)
			end

			if vim.api.nvim_win_is_valid(windows.output_win) then
				pcall(function()
					vim.api.nvim_win_set_height(windows.output_win, output_height)
				end)
				pcall(function()
					vim.api.nvim_win_set_width(windows.output_win, total_width)
				end)
			end
		else
			-- Restore original window layout if it exists
			if state.original_win_layout then
				if vim.api.nvim_win_is_valid(windows.input_win) and state.original_win_layout.input_height then
					pcall(function()
						vim.api.nvim_win_set_height(windows.input_win, state.original_win_layout.input_height)
					end)
					if state.original_win_layout.input_width then
						pcall(function()
							vim.api.nvim_win_set_width(windows.input_win, state.original_win_layout.input_width)
						end)
					end
				end

				if vim.api.nvim_win_is_valid(windows.output_win) and state.original_win_layout.output_height then
					pcall(function()
						vim.api.nvim_win_set_height(windows.output_win, state.original_win_layout.output_height)
					end)
					if state.original_win_layout.output_width then
						pcall(function()
							vim.api.nvim_win_set_width(windows.output_win, state.original_win_layout.output_width)
						end)
					end
				end
			end
		end
	else
		-- For floating windows, use the standard window config
		require("goose.ui.window_config").configure_window_dimensions(windows)
	end
	require("goose.ui.topbar").render()

	if not M.is_goose_focused() then
		vim.api.nvim_set_current_win(windows.output_win)
	end
end

function M.select_session(sessions, cb)
	local util = require("goose.util")

	vim.ui.select(sessions, {
		prompt = "",
		format_item = function(session)
			local parts = {}

			if session.description then
				table.insert(parts, session.description)
			end

			if session.message_count then
				table.insert(parts, session.message_count .. " messages")
			end

			local modified = util.time_ago(session.modified)
			if modified then
				table.insert(parts, modified)
			end

			return table.concat(parts, " ~ ")
		end,
	}, function(session_choice)
		cb(session_choice)
	end)
end

function M.toggle_pane()
	local current_win = vim.api.nvim_get_current_win()
	if current_win == state.windows.input_win then
		-- When moving from input to output, exit insert mode first
		vim.cmd("stopinsert")
		vim.api.nvim_set_current_win(state.windows.output_win)
	else
		-- When moving from output to input, just change window
		-- (don't automatically enter insert mode)
		vim.api.nvim_set_current_win(state.windows.input_win)

		-- Fix placeholder text when switching to input window
		local lines = vim.api.nvim_buf_get_lines(state.windows.input_buf, 0, -1, false)
		if #lines == 1 and lines[1] == "" then
			-- Only show placeholder if the buffer is empty
			require("goose.ui.window_config").refresh_placeholder(state.windows)
		else
			-- Clear placeholder if there's text in the buffer
			vim.api.nvim_buf_clear_namespace(
				state.windows.input_buf,
				vim.api.nvim_create_namespace("input-placeholder"),
				0,
				-1
			)
		end
	end
end

function M.write_to_input(text, windows)
	if not windows then
		windows = state.windows
	end
	if not windows then
		return
	end

	-- Check if input_buf is valid
	if
		not windows.input_buf
		or type(windows.input_buf) ~= "number"
		or not vim.api.nvim_buf_is_valid(windows.input_buf)
	then
		return
	end

	local lines

	-- Check if text is already a table/list of lines
	if type(text) == "table" then
		lines = text
	else
		-- If it's a string, split it into lines
		lines = {}
		for line in (text .. "\n"):gmatch("(.-)\n") do
			table.insert(lines, line)
		end

		-- If no newlines were found (empty result), use the original text
		if #lines == 0 then
			lines = { text }
		end
	end

	vim.api.nvim_buf_set_lines(windows.input_buf, 0, -1, false, lines)
end

return M
