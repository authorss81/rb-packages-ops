# cli_diff_side

Pure-Redblue side-by-side terminal diff formatter.

## Features

- LCS-based line alignment pairing deletions and insertions into side-by-side `replace` rows
- Intra-line word-level diff highlight markers (`[-deleted-]` and `[+inserted+]`)
- Configurable `context_lines` folding with `@@ ... N unchanged lines ... @@` separators
- Fixed-width column padding and ellipsis (`...`) truncation
- Left/right line numbers, header bar, and diff summary statistics
