-- Filetype detection for goose-output

vim.filetype.add({
	filename = {
		["goose://output"] = "goose-output",
	},
	pattern = {
		["goose://output"] = "goose-output",
	},
})
