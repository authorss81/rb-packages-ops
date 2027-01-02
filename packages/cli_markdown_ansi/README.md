# cli_markdown_ansi

Terminal Markdown-to-ANSI renderer written in pure Redblue.

## Features

- Headings (`#` through `######`) with distinct ANSI styling and underlines
- Inline formatting: `**bold**`, `__bold__`, `*italic*`, `_italic_`, `~~strike~~`, `` `code` ``, `[text](url)`, `![alt](url)`
- Fenced code blocks (` ```lang ... ``` `) with language header, line numbers, and box border
- GitHub-style Markdown tables with `:---`, `:---:`, `---:` alignment and Unicode box-drawing borders
- Unordered lists (`-`, `*`, `+`), ordered lists (`1.`, `2.`), task lists (`- [ ]`, `- [x]`), and nested indentation
- Blockquotes (`>`, `>>`) with vertical bar prefixing
- Horizontal rules (`---`, `***`, `___`)
- `NO_COLOR` mode, ANSI escape stripping, visible-width calculation, and word wrapping
