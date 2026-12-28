# cli_tree_render

Pure-Redblue Unicode/ASCII directory and AST tree renderer.

## Features

- Box-drawing Unicode guides (`├── `, `└── `, `│   `) and pure ASCII fallback (`|-- `, `+-- `, `|   `)
- Configurable `max_depth` truncation with ellipsis indicator
- Human-readable byte size formatting (`B`, `KB`, `MB`, `GB`) and `[badge]` annotations
- Node filtering by `filter_kind` or `filter_text` and `dirs_first` sorting
- Flat path list builder (`from_paths`) and tree statistics (`tree_stats`)
