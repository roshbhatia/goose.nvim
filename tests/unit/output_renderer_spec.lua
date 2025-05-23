local output_renderer = require("goose.ui.output_renderer")
local state = require("goose.state")

describe("output_renderer", function()
	local windows

	before_each(function()
		-- Create mock state and windows
		windows = {
			input_win = vim.api.nvim_open_win(vim.api.nvim_create_buf(false, true), true, {}),
			output_win = vim.api.nvim_open_win(vim.api.nvim_create_buf(false, true), true, {}),
			input_buf = vim.api.nvim_create_buf(false, true),
			output_buf = vim.api.nvim_create_buf(false, true),
		}

		-- Save original state
		state._original_windows = state.windows

		-- Mock state.windows
		state.windows = windows

		-- Mock the render markdown command if it doesn't exist
		if vim.fn.exists(":RenderMarkdown") == 0 then
			vim.cmd("command! RenderMarkdown echo 'Render markdown called'")
		end
	end)

	after_each(function()
		-- Clean up
		for _, win in pairs(windows) do
			if vim.api.nvim_win_is_valid(win) then
				pcall(vim.api.nvim_win_close, win, true)
			end
		end

		for _, buf in pairs({ windows.input_buf, windows.output_buf }) do
			if vim.api.nvim_buf_is_valid(buf) then
				pcall(vim.api.nvim_buf_delete, buf, { force = true })
			end
		end

		-- Restore original state
		state.windows = state._original_windows
		state._original_windows = nil

		-- Clean up the global function if we created it
		if _G.goose_render_markdown then
			_G.goose_render_markdown = nil
		end
	end)

	it("sets filetype for output buffer when rendering markdown", function()
		-- Set a different filetype initially
		vim.api.nvim_buf_set_option(windows.output_buf, "filetype", "text")

		-- Call render_markdown
		output_renderer.render_markdown()

		-- Check that filetype was changed
		local ft = vim.api.nvim_buf_get_option(windows.output_buf, "filetype")
		assert.are.same("goose-output", ft)
	end)

	it("sets is_markdown_content variable when rendering markdown", function()
		-- Call render_markdown
		output_renderer.render_markdown()

		-- Check for the is_markdown_content variable
		local success, value = pcall(vim.api.nvim_buf_get_var, windows.output_buf, "is_markdown_content")
		assert.is_true(success)
		assert.is_true(value)
	end)

	it("handles global render function if available", function()
		-- Create a mock global render function with a test flag
		_G.test_render_called = false
		_G.goose_render_markdown = function()
			_G.test_render_called = true
		end

		-- Call render_markdown
		output_renderer.render_markdown()

		-- Wait for deferred function to run
		vim.wait(100, function()
			return _G.test_render_called
		end)

		-- Check that global function was called
		assert.is_true(_G.test_render_called)

		-- Clean up
		_G.test_render_called = nil
	end)
end)
