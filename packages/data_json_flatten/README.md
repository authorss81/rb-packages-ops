# data_json_flatten

Deep, pure-Redblue JSON and record flattening/unflattening engine.

## Features

- **Flatten**: Converts nested records and lists into flat key-value maps using iterative stack traversal with configurable `separator` (default `"."`), `array_mode` (`"index"`, `"bracket"`, `"skip"`), `max_depth`, `prefix`, and `empty_container_mode` (`"preserve"`, `"omit"`, `"null"`).
- **Unflatten**: Reconstructs nested records and lists from flat maps, with configurable `conflict_mode` (`"error"`, `"first_wins"`, `"last_wins"`), `sparse_arrays`, and full key-collision detection.
- **Path Accessors**: `get_path`, `has_path`, `set_path`, `delete_path` over nested structures.
- **Wildcard Pick & Omit**: Glob-based filtering (`*`, `**`, `?`) over flattened paths, reconstructed back to nested structures.
- **Structural Diff**: `diff` and `diff_summary` computing `added`, `removed`, `changed`, and `unchanged_count` between two nested values.
- **JSON Helpers**: `parse_and_flatten` and `unflatten_to_json`.
