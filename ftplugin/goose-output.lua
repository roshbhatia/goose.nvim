-- Filetype detection for goose-output filetype
-- This ensures proper filetype detection for goose-output buffers

-- Ensure this ftplugin only runs once per buffer
if vim.b.did_ftplugin_goose_output then
	return
end
vim.b.did_ftplugin_goose_output = true

-- Mark this buffer as markdown-like content for render-markdown.nvim
vim.b.is_markdown_content = true

-- Ensure proper rendering
vim.schedule(function()
	if vim.fn.exists(":RenderMarkdown") > 0 then
		vim.cmd(":RenderMarkdown")
	end
end)
