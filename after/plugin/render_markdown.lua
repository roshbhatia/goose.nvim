-- This file ensures render-markdown.nvim recognizes goose-output filetype
-- It runs after render-markdown is loaded

local ok, render_markdown = pcall(require, "render-markdown")
if not ok then
	return
end

-- Check if goose-output is already in the file_types
local function contains_filetype(file_types, ft)
	if not file_types then
		return false
	end

	for _, v in ipairs(file_types) do
		if v == ft then
			return true
		end
	end
	return false
end

-- Get current configuration
local config = render_markdown.get_config and render_markdown.get_config() or {}
if not config.file_types then
	config.file_types = { "markdown", "goose-output" }
elseif not contains_filetype(config.file_types, "goose-output") then
	table.insert(config.file_types, "goose-output")
end

-- Apply the updated configuration
render_markdown.setup(config)

-- Create a function to manually trigger rendering
_G.goose_render_markdown = function()
	-- Get the current buffer
	local bufnr = vim.api.nvim_get_current_buf()
	local ft = vim.api.nvim_buf_get_option(bufnr, "filetype")

	-- Only proceed if this is a goose-output buffer
	if ft ~= "goose-output" then
		return
	end

	-- Call render-markdown command if it exists
	if vim.fn.exists(":RenderMarkdown") > 0 then
		vim.cmd(":RenderMarkdown")
	end
end

-- Create a command to manually trigger render
vim.api.nvim_create_user_command("GooseRenderMarkdown", function()
	_G.goose_render_markdown()
end, {})

-- Create an autocommand to try rendering whenever a goose-output buffer is created or loaded
vim.api.nvim_create_augroup("GooseRenderMarkdown", { clear = true })
vim.api.nvim_create_autocmd({ "FileType", "BufEnter", "BufWinEnter" }, {
	group = "GooseRenderMarkdown",
	pattern = "goose-output",
	callback = function()
		-- Schedule the rendering to happen after all other events
		vim.defer_fn(function()
			_G.goose_render_markdown()
		end, 50)
	end,
})
