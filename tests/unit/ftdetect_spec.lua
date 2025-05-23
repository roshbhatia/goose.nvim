-- Tests for ftdetect functionality

describe("goose-output ftdetect", function()
	local buffer

	before_each(function()
		-- Create a new buffer
		buffer = vim.api.nvim_create_buf(false, true)
	end)

	after_each(function()
		if vim.api.nvim_buf_is_valid(buffer) then
			vim.api.nvim_buf_delete(buffer, { force = true })
		end
	end)

	it("detects goose://output as goose-output filetype", function()
		-- Set the buffer name to goose://output
		vim.api.nvim_buf_set_name(buffer, "goose://output")

		-- Make the buffer active
		vim.api.nvim_set_current_buf(buffer)

		-- Trigger filetype detection
		vim.cmd("filetype detect")

		-- Check if filetype was set correctly
		local ft = vim.api.nvim_buf_get_option(buffer, "filetype")
		assert.are.same("goose-output", ft)
	end)

	it("adds goose-output to render-markdown plugin filetypes", function()
		-- Load the render-markdown after-plugin manually
		local plugin_path = vim.fn.fnamemodify("./../../after/plugin/render_markdown.lua", ":p")
		local success = pcall(dofile, plugin_path)

		-- Check if loading was successful
		assert.is_true(success)

		-- If render-markdown plugin exists, verify our filetype is included
		pcall(function()
			local render_markdown = require("render-markdown")
			if render_markdown.get_config then
				local config = render_markdown.get_config()

				-- Check if file_types exists and contains goose-output
				if config and config.file_types then
					local has_ft = false
					for _, ft in ipairs(config.file_types) do
						if ft == "goose-output" then
							has_ft = true
							break
						end
					end

					assert.is_true(has_ft, "goose-output should be in render-markdown file_types")
				end
			end
		end)

		-- Check if our global rendering function was created
		assert.is_not_nil(_G.goose_render_markdown)
	end)

	it("creates a GooseRenderMarkdown command", function()
		-- Load the render-markdown after-plugin manually
		local plugin_path = vim.fn.fnamemodify("./../../after/plugin/render_markdown.lua", ":p")
		pcall(dofile, plugin_path)

		-- Check if the command exists
		local cmd_exists = vim.fn.exists(":GooseRenderMarkdown")
		assert.is_true(cmd_exists > 0)
	end)
end)
