" Syntax file for goose-output filetype
" This helps render-markdown.nvim properly recognize the content

if exists("b:current_syntax")
  finish
endif

" Include markdown syntax as the base
runtime! syntax/markdown.vim

" Add any goose-specific syntax highlighting here if needed

let b:current_syntax = "goose-output"
