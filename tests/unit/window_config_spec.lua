local window_config = require("goose.ui.window_config")
local config = require("goose.config")

describe("window_config", function()
	local windows

	before_each(function()
		windows = {
			input_win = vim.api.nvim_open_win(vim.api.nvim_create_buf(false, true), true, {}),
			output_win = vim.api.nvim_open_win(vim.api.nvim_create_buf(false, true), true, {}),
			input_buf = vim.api.nvim_create_buf(false, true),
			output_buf = vim.api.nvim_create_buf(false, true),
		}

		config.ui = {
			layout = "split",
			window_width = 0.5,
			input_height = 0.2,
		}
	end)

	after_each(function()
		for _, win in pairs(windows) do
			if vim.api.nvim_buf_is_valid(win) then
				vim.api.nvim_buf_delete(win, { force = true })
			end
		end
	end)

	it("configures split layout correctly", function()
		window_config.configure_window_dimensions(windows)

		local input_config = vim.api.nvim_win_get_config(windows.input_win)
		local output_config = vim.api.nvim_win_get_config(windows.output_win)

		assert.are.same("editor", input_config.relative)
		assert.are.same("editor", output_config.relative)
		assert.is_true(input_config.row > output_config.row)
		assert.are.same(input_config.col, output_config.col)
	end)

	it("sets filetypes for input and output buffers", function()
		window_config.configure_window_dimensions(windows)

		assert.are.same("goose-input", vim.api.nvim_buf_get_option(windows.input_buf, "filetype"))
		assert.are.same("goose-output", vim.api.nvim_buf_get_option(windows.output_buf, "filetype"))
	end)
	
	it("disables sign column and line numbers in both windows", function()
		window_config.setup_options(windows)
		
		-- Input window options
		assert.are.same("no", vim.api.nvim_win_get_option(windows.input_win, "signcolumn"))
		assert.is_false(vim.api.nvim_win_get_option(windows.input_win, "number"))
		assert.is_false(vim.api.nvim_win_get_option(windows.input_win, "relativenumber"))
		
		-- Output window options  
		assert.are.same("no", vim.api.nvim_win_get_option(windows.output_win, "signcolumn"))
		assert.is_false(vim.api.nvim_win_get_option(windows.output_win, "number"))
		assert.is_false(vim.api.nvim_win_get_option(windows.output_win, "relativenumber"))
	end)
	
	it("marks output buffer as markdown content", function()
		window_config.setup_options(windows)
		
		-- Check for the is_markdown_content variable
		local success, value = pcall(vim.api.nvim_buf_get_var, windows.output_buf, "is_markdown_content")
		assert.is_true(success)
		assert.is_true(value)
	end)
