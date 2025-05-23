-- Tests for the goose-output ftplugin

describe("goose-output ftplugin", function()
	local ftplugin_path = vim.fn.fnamemodify("./../../ftplugin/goose-output.lua", ":p")
	local buffer

	before_each(function()
		-- Create a new buffer
		buffer = vim.api.nvim_create_buf(false, true)

		-- Set up the necessary variables and options
		vim.api.nvim_buf_set_option(buffer, "filetype", "goose-output")
	end)

	after_each(function()
		if vim.api.nvim_buf_is_valid(buffer) then
			vim.api.nvim_buf_delete(buffer, { force = true })
		end
		-- Reset the ftplugin loaded flag
		vim.b.did_ftplugin_goose_output = nil
	end)

	it("marks the buffer as markdown content when loaded", function()
		-- Load the ftplugin manually
		local ftplugin_content = vim.fn.readfile(ftplugin_path)
		local ftplugin_str = table.concat(ftplugin_content, "\n")
		local ftplugin_fn, err = loadstring(ftplugin_str)

		if not ftplugin_fn then
			error("Failed to load ftplugin: " .. err)
		end

		-- Set the buffer as current
		vim.api.nvim_set_current_buf(buffer)

		-- Execute the ftplugin code
		ftplugin_fn()

		-- Check if the did_ftplugin_goose_output flag is set
		local flag_set = vim.b.did_ftplugin_goose_output
		assert.is_true(flag_set)

		-- Check if the is_markdown_content flag is set
		local md_flag_set = vim.b.is_markdown_content
		assert.is_true(md_flag_set)
	end)

	it("does not run twice for the same buffer", function()
		-- Load the ftplugin manually
		local ftplugin_content = vim.fn.readfile(ftplugin_path)
		local ftplugin_str = table.concat(ftplugin_content, "\n")
		local ftplugin_fn, err = loadstring(ftplugin_str)

		if not ftplugin_fn then
			error("Failed to load ftplugin: " .. err)
		end

		-- Set the buffer as current
		vim.api.nvim_set_current_buf(buffer)

		-- Set the did_ftplugin flag manually
		vim.b.did_ftplugin_goose_output = true

		-- Execute the ftplugin code
		ftplugin_fn()

		-- The is_markdown_content should not be set since the plugin should return early
		local md_flag_set = vim.b.is_markdown_content
		assert.is_nil(md_flag_set)
	end)
end)
