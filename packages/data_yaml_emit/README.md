# data_yaml_emit

YAML 1.2 serializer and anchor/alias validator in pure Redblue.

## Features

- **Block & Flow Styles**: Configurable `indent`, `flow_level`, `emit_flow`, and `emit_block`.
- **YAML 1.2 Core Schema Quoting**: Automatically quotes booleans, nulls, numbers, hex/octal literals, `.inf`/`.nan`, indicator-prefixed strings, and control characters.
- **Multiline Block Scalars**: Supports literal (`|`, `|-`, `|+`) and folded (`>`, `>-`) styles with configurable `line_width` word-wrapping.
- **Key Sorting & Type Tags**: Optional `sort_keys` and `canonical_tags` (`!!str`, `!!int`, `!!float`, `!!bool`, `!!null`).
- **Anchors & Aliases**: `anchor_node`, `alias_node`, `validate_anchors` (detects duplicate anchors, undefined aliases, and cyclic references), and `emit_with_anchors`.
- **Document Streams**: `emit_document` (`---`/`...`) and `emit_stream`.
