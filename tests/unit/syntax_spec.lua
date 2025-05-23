-- Tests for syntax file detection

describe("goose-output syntax", function()
	local buffer

	before_each(function()
		-- Create a new buffer
		buffer = vim.api.nvim_create_buf(false, true)

		-- Set some markdown content
		vim.api.nvim_buf_set_lines(buffer, 0, -1, false, {
			"# Heading 1",
			"",
			"Some **bold** and *italic* text",
			"",
			"```lua",
			"local function test()",
			"  return 'code block'",
			"end",
			"```",
			"",
			"- List item 1",
			"- List item 2",
		})

		-- Focus the buffer
		vim.api.nvim_set_current_buf(buffer)
	end)

	after_each(function()
		if vim.api.nvim_buf_is_valid(buffer) then
			vim.api.nvim_buf_delete(buffer, { force = true })
		end
	end)

	it("sets markdown-based syntax highlighting for goose-output filetype", function()
		-- Set the filetype to goose-output
		vim.api.nvim_buf_set_option(buffer, "filetype", "goose-output")

		-- This will ensure the syntax file is loaded
		vim.cmd("syntax on")

		-- Check if markdown syntax groups are available
		local markdown_groups = {
			"markdownH1",
			"markdownBold",
			"markdownItalic",
			"markdownCode",
			"markdownListMarker",
		}

		-- We'll use a helper to check for syntax groups at specific positions
		local function has_syntax_group_at(line, col, group_pattern)
			local syntax_id = vim.fn.synID(line, col, true)
			local syntax_name = vim.fn.synIDattr(syntax_id, "name")
			return syntax_name:match(group_pattern) ~= nil
		end

		-- Allow some time for syntax highlighting to take effect
		vim.wait(100, function()
			return false
		end)

		-- Check for header syntax (line 1, col 3 - inside heading)
		assert.is_true(has_syntax_group_at(1, 3, "^markdown.*Head"))

		-- Check for bold syntax (line 3, col 8 - inside bold)
		assert.is_true(has_syntax_group_at(3, 8, "^markdown.*Bold"))

		-- Check for code block syntax (line 6, col 1 - inside code block)
		assert.is_true(has_syntax_group_at(6, 3, "^markdown.*"))

		-- Check for list marker syntax (line 11, col 1 - at list marker position)
		assert.is_true(has_syntax_group_at(11, 1, "^markdown.*List"))
	end)
end)
