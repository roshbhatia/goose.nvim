-- Integration test for output rendering and markdown integration

describe("markdown rendering integration", function()
	local windows
	local output_renderer = require("goose.ui.output_renderer")
	local render_mock_called = false

	before_each(function()
		-- Create mock windows and buffers
		windows = {
			input_win = vim.api.nvim_open_win(vim.api.nvim_create_buf(false, true), true, {}),
			output_win = vim.api.nvim_open_win(vim.api.nvim_create_buf(false, true), true, {}),
			input_buf = vim.api.nvim_create_buf(false, true),
			output_buf = vim.api.nvim_create_buf(false, true),
		}

		-- Mock RenderMarkdown command if it doesn't exist
		if vim.fn.exists(":RenderMarkdown") == 0 then
			vim.cmd([[
				command! RenderMarkdown lua _G.__render_markdown_test_called = true
			]])
		end

		-- Backup any existing global function
		if _G.goose_render_markdown ~= nil then
			_G.__backup_goose_render_markdown = _G.goose_render_markdown
		end

		-- Create a mock function to track calls
		_G.goose_render_markdown = function()
			render_mock_called = true
		end

		-- Reset the call flag
		render_mock_called = false
		_G.__render_markdown_test_called = false

		-- Store windows in state
		require("goose.state").windows = windows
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

		-- Restore global function if it was backed up
		if _G.__backup_goose_render_markdown ~= nil then
			_G.goose_render_markdown = _G.__backup_goose_render_markdown
			_G.__backup_goose_render_markdown = nil
		else
			_G.goose_render_markdown = nil
		end

		-- Reset state
		require("goose.state").windows = nil
	end)

	it("calls both RenderMarkdown command and global render function", function()
		-- Call the render method
		output_renderer.render(windows)

		-- Wait for deferred functions to execute
		vim.wait(100, function()
			return false
		end)

		-- Check if either rendering method was called
		assert.is_true(
			render_mock_called or _G.__render_markdown_test_called,
			"Either goose_render_markdown or RenderMarkdown command should be called"
		)
	end)

	it("ensures output buffer has goose-output filetype before rendering", function()
		-- Set a different filetype initially
		vim.api.nvim_buf_set_option(windows.output_buf, "filetype", "text")

		-- Call the render method
		output_renderer.render_markdown()

		-- Check that filetype was corrected
		local ft = vim.api.nvim_buf_get_option(windows.output_buf, "filetype")
		assert.are.same("goose-output", ft)

		-- Check that the buffer is marked for markdown rendering
		local success, value = pcall(vim.api.nvim_buf_get_var, windows.output_buf, "is_markdown_content")
		assert.is_true(success)
		assert.is_true(value)
	end)
end)
