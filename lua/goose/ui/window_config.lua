local M = {}

local INPUT_PLACEHOLDER = "Plan, search, build anything"
local config = require("goose.config").get()
local state = require("goose.state")
local ui_util = require("goose.ui.util")

M.base_window_opts = {
	relative = "editor",
	style = "minimal",
	border = config.ui.border or "rounded",
	zindex = 50,
	width = 1,
	height = 1,
	col = 0,
	row = 0,
}

-- Add optional title configuration if enabled
if config.ui.title then
	M.base_window_opts.title = "Goose"
	M.base_window_opts.title_pos = config.ui.title_position or "center"
	-- Set a minimum width for the title to prevent resizing jumps
	M.base_window_opts.title_width = 10
end

function M.setup_options(windows)
	-- Input window/buffer options
	vim.api.nvim_win_set_option(windows.input_win, "winhighlight", "Normal:GooseBackground,FloatBorder:GooseBorder")
	vim.api.nvim_win_set_option(windows.input_win, "signcolumn", "no")
	vim.api.nvim_win_set_option(windows.input_win, "number", false)
	vim.api.nvim_win_set_option(windows.input_win, "relativenumber", false)
	vim.api.nvim_win_set_option(windows.input_win, "cursorline", false)
	vim.api.nvim_buf_set_option(windows.input_buf, "buftype", "nofile")
	vim.api.nvim_buf_set_option(windows.input_buf, "swapfile", false)
	vim.b[windows.input_buf].completion = false

	-- Output window/buffer options
	vim.api.nvim_win_set_option(windows.output_win, "winhighlight", "Normal:GooseBackground,FloatBorder:GooseBorder")
	vim.api.nvim_win_set_option(windows.output_win, "signcolumn", "no")
	vim.api.nvim_win_set_option(windows.output_win, "number", false)
	vim.api.nvim_win_set_option(windows.output_win, "relativenumber", false)

	-- Set buffer options
	vim.api.nvim_buf_set_option(windows.output_buf, "modifiable", false)
	vim.api.nvim_buf_set_option(windows.output_buf, "buftype", "nofile")
	vim.api.nvim_buf_set_option(windows.output_buf, "swapfile", false)

	-- Important: Set filetype last to ensure proper detection
	vim.api.nvim_buf_set_option(windows.output_buf, "filetype", "goose-output")

	-- Mark this buffer as markdown-like for render-markdown.nvim
	vim.api.nvim_buf_set_var(windows.output_buf, "is_markdown_content", true)

	-- Set buffer names for better UX
	vim.api.nvim_buf_set_name(windows.input_buf, "goose://input")
	vim.api.nvim_buf_set_name(windows.output_buf, "goose://output")

	-- Mark buffers with a special variable for easier integration
	vim.api.nvim_buf_set_var(windows.input_buf, "goose_window_type", "input")
	vim.api.nvim_buf_set_var(windows.output_buf, "goose_window_type", "output")
end

function M.refresh_placeholder(windows, input_lines)
	-- show placeholder if input buffer is empty - otherwise clear it
	if not input_lines then
		input_lines = vim.api.nvim_buf_get_lines(windows.input_buf, 0, -1, false)
	end

	if #input_lines == 1 and input_lines[1] == "" then
		local ns_id = vim.api.nvim_create_namespace("input-placeholder")
		vim.api.nvim_buf_set_extmark(windows.input_buf, ns_id, 0, 0, {
			virt_text = { { INPUT_PLACEHOLDER, "Comment" } },
			virt_text_pos = "overlay",
		})
	else
		vim.api.nvim_buf_clear_namespace(windows.input_buf, vim.api.nvim_create_namespace("input-placeholder"), 0, -1)
	end
end

function M.setup_autocmds(windows)
	local group = vim.api.nvim_create_augroup("GooseWindows", { clear = true })

	-- Output window autocmds
	vim.api.nvim_create_autocmd({ "WinEnter", "BufEnter" }, {
		group = group,
		buffer = windows.output_buf,
		callback = function()
			vim.cmd("stopinsert")
			state.last_focused_goose_window = "output"
			M.refresh_placeholder(windows)
		end,
	})

	-- Input window autocmds
	vim.api.nvim_create_autocmd("WinEnter", {
		group = group,
		buffer = windows.input_buf,
		callback = function()
			M.refresh_placeholder(windows)
			state.last_focused_goose_window = "input"
		end,
	})

	vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
		buffer = windows.input_buf,
		callback = function()
			local input_lines = vim.api.nvim_buf_get_lines(windows.input_buf, 0, -1, false)
			state.input_content = input_lines
			M.refresh_placeholder(windows, input_lines)
		end,
	})

	vim.api.nvim_create_autocmd("WinClosed", {
		group = group,
		pattern = tostring(windows.input_win) .. "," .. tostring(windows.output_win),
		callback = function(opts)
			-- Get the window that was closed
			local closed_win = tonumber(opts.match)
			-- If either window is closed, close both
			if closed_win == windows.input_win or closed_win == windows.output_win then
				vim.schedule(function()
					require("goose.ui.ui").close_windows(windows)
				end)
			end
		end,
	})

	vim.api.nvim_create_autocmd("WinLeave", {
		group = group,
		pattern = "*",
		callback = function()
			if not require("goose.ui.ui").is_goose_focused() then
				require("goose.context").load()
				state.last_code_win_before_goose = vim.api.nvim_get_current_win()
			end
		end,
	})

	vim.api.nvim_create_autocmd("WinLeave", {
		group = group,
		buffer = windows.input_buf,
		callback = function()
			state.last_input_window_position = vim.api.nvim_win_get_cursor(0)
		end,
	})

	vim.api.nvim_create_autocmd("WinLeave", {
		group = group,
		buffer = windows.output_buf,
		callback = function()
			state.last_output_window_position = vim.api.nvim_win_get_cursor(0)
		end,
	})
end

function M.configure_window_dimensions(windows)
	local total_width = vim.api.nvim_get_option("columns")
	local total_height = vim.api.nvim_get_option("lines")
	local is_fullscreen = config.ui.fullscreen
	local window_type = config.ui.type or "float"

	local width
	if is_fullscreen then
		width = total_width
	else
		width = math.floor(total_width * config.ui.window_width)
	end

	local layout = config.ui.layout
	local input_height = math.floor(total_height * config.ui.input_height)
	if window_type == "split" then
		-- For actual split windows, adjust their height using resize commands
		local total_window_height = total_height - 1 -- Account for status line
		local split_height_ratio = config.ui.split_height_ratio or 0.7
		local layout = config.ui.layout or "right"

		-- Calculate heights based on the split ratio
		local output_height_lines = math.floor(total_window_height * split_height_ratio)
		local input_height_lines = total_window_height - output_height_lines

		-- Set window options to maintain size
		if vim.api.nvim_win_is_valid(windows.input_win) then
			vim.api.nvim_win_set_option(windows.input_win, "winfixheight", true)
			vim.api.nvim_win_set_height(windows.input_win, input_height_lines)
		end

		if vim.api.nvim_win_is_valid(windows.output_win) then
			vim.api.nvim_win_set_option(windows.output_win, "winfixheight", true)
			vim.api.nvim_win_set_height(windows.output_win, output_height_lines)
		end

		-- Handle width for center and right layouts
		if (layout == "center" or layout == "right") and not is_fullscreen then
			local win_width = math.floor(total_width * config.ui.window_width)

			-- Only apply width if windows are valid
			if vim.api.nvim_win_is_valid(windows.input_win) then
				pcall(function()
					vim.api.nvim_win_set_option(windows.input_win, "winfixwidth", true)
				end)
				pcall(function()
					vim.api.nvim_win_set_width(windows.input_win, win_width)
				end)
			end

			if vim.api.nvim_win_is_valid(windows.output_win) then
				pcall(function()
					vim.api.nvim_win_set_option(windows.output_win, "winfixwidth", true)
				end)
				pcall(function()
					vim.api.nvim_win_set_width(windows.output_win, win_width)
				end)
			end
		end
	else
		-- Float layout - "center" or "right"
		local total_usable_height
		local row, col

		if layout == "center" then
			-- Use a smaller height for floating; allow an optional `floating_height` factor (e.g. 0.8).
			local fh = config.ui.floating_height
			total_usable_height = math.floor(total_height * fh)
			-- Center the floating window vertically and horizontally.
			row = math.floor((total_height - total_usable_height) / 2)
			col = is_fullscreen and 0 or math.floor((total_width - width) / 2)
		else
			-- "right" layout uses the original full usable height.
			total_usable_height = total_height - 3
			row = 0
			col = is_fullscreen and 0 or (total_width - width)
		end

		local output_height = total_usable_height - input_height - 2

		local output_config = {
			relative = "editor",
			width = width,
			height = output_height,
			col = col,
			row = row,
			border = config.ui.border or "rounded",
		}

		local input_config = {
			relative = "editor",
			width = width,
			height = input_height,
			col = col,
			row = row + output_height + 2,
			border = config.ui.border or "rounded",
		}

		-- Add titles if enabled
		if config.ui.title then
			-- Create fixed-width titles to prevent jumping during resize
			local title_width = math.min(20, math.floor(width * 0.4))
			local output_title = "Output"
			local input_title = "Input"

			-- Ensure titles are centered within their allocated space regardless of window size
			output_config.title = output_title
			output_config.title_pos = config.ui.title_position or "center"
			input_config.title = input_title
			input_config.title_pos = config.ui.title_position or "center"
		end

		vim.api.nvim_win_set_config(windows.output_win, output_config)
		vim.api.nvim_win_set_config(windows.input_win, input_config)
	end

	-- Only set the filetype for the input buffer if it hasn't been set already
	if vim.api.nvim_buf_get_option(windows.input_buf, "filetype") ~= "goose-input" then
		vim.api.nvim_buf_set_option(windows.input_buf, "filetype", "goose-input")
	end
end

function M.setup_resize_handler(windows)
	local function cb()
		M.configure_window_dimensions(windows)
		require("goose.ui.topbar").render()
	end

	vim.api.nvim_create_autocmd("VimResized", {
		group = vim.api.nvim_create_augroup("GooseResize", { clear = true }),
		callback = cb,
	})
end

--- Reload window configuration for existing windows
-- This is useful when configuration options like border, title, etc. are changed
function M.reload_window_config(windows)
	if not windows then
		return
	end

	M.configure_window_dimensions(windows)
	require("goose.ui.topbar").render()
end

local function recover_input(windows)
	local input_content = state.input_content
	require("goose.ui.ui").write_to_input(input_content, windows)
	require("goose.ui.mention").highlight_all_mentions(windows.input_buf)
end

function M.setup_after_actions(windows)
	recover_input(windows)

	-- Ensure proper markdown rendering is applied after window setup
	vim.defer_fn(function()
		require("goose.ui.output_renderer").render_markdown()
	end, 100)
end

local function handle_submit(windows)
	local input_content = table.concat(vim.api.nvim_buf_get_lines(windows.input_buf, 0, -1, false), "\n")
	vim.api.nvim_buf_set_lines(windows.input_buf, 0, -1, false, {})
	vim.api.nvim_exec_autocmds("TextChanged", {
		buffer = windows.input_buf,
		modeline = false,
	})

	-- Switch to the output window
	vim.api.nvim_set_current_win(windows.output_win)

	-- Always scroll to the bottom when submitting a new prompt
	local line_count = vim.api.nvim_buf_line_count(windows.output_buf)
	vim.api.nvim_win_set_cursor(windows.output_win, { line_count, 0 })

	-- Run the command with the input content
	require("goose.core").run(input_content)
end

function M.setup_keymaps(windows)
	local window_keymap = config.keymap.window
	local api = require("goose.api")

	vim.keymap.set({ "i", "n" }, window_keymap.submit, function()
		handle_submit(windows)
	end, { buffer = windows.input_buf, silent = false })

	vim.keymap.set("n", window_keymap.close, function()
		api.close()
	end, { buffer = windows.input_buf, silent = true })

	vim.keymap.set("n", window_keymap.close, function()
		api.close()
	end, { buffer = windows.output_buf, silent = true })

	vim.keymap.set("n", window_keymap.next_message, function()
		require("goose.ui.navigation").goto_next_message()
	end, { buffer = windows.output_buf, silent = true })

	vim.keymap.set("n", window_keymap.prev_message, function()
		require("goose.ui.navigation").goto_prev_message()
	end, { buffer = windows.output_buf, silent = true })

	vim.keymap.set("n", window_keymap.next_message, function()
		require("goose.ui.navigation").goto_next_message()
	end, { buffer = windows.input_buf, silent = true })

	vim.keymap.set("n", window_keymap.prev_message, function()
		require("goose.ui.navigation").goto_prev_message()
	end, { buffer = windows.input_buf, silent = true })

	vim.keymap.set({ "n", "i" }, window_keymap.stop, function()
		api.stop()
	end, { buffer = windows.output_buf, silent = true })

	vim.keymap.set({ "n", "i" }, window_keymap.stop, function()
		api.stop()
	end, { buffer = windows.input_buf, silent = true })

	vim.keymap.set("i", window_keymap.mention_file, function()
		require("goose.core").add_file_to_context()
	end, { buffer = windows.input_buf, silent = true })

	vim.keymap.set({ "n", "i" }, window_keymap.toggle_pane, function()
		api.toggle_pane()
	end, { buffer = windows.input_buf, silent = true })

	vim.keymap.set({ "n", "i" }, window_keymap.toggle_pane, function()
		api.toggle_pane()
	end, { buffer = windows.output_buf, silent = true })

	vim.keymap.set(
		{ "n", "i" },
		window_keymap.prev_prompt_history,
		ui_util.navigate_history("prev", window_keymap.prev_prompt_history, api.prev_history, api.next_history),
		{ buffer = windows.input_buf, silent = true }
	)

	vim.keymap.set(
		{ "n", "i" },
		window_keymap.next_prompt_history,
		ui_util.navigate_history("next", window_keymap.next_prompt_history, api.prev_history, api.next_history),
		{ buffer = windows.input_buf, silent = true }
	)
end

return M
