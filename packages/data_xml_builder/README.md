# data_xml_builder

Streaming-safe XML and SVG builder, validator, pretty-printer, and XPath-lite query engine in pure Redblue.

## Features

- **Tree Construction**: `element`, `text_node`, `cdata_node`, `comment_node`, `pi_node`, `add_child`, `set_attr`, `with_namespace`.
- **SVG Helpers**: `svg_canvas`, `svg_group`, `svg_rect`, `svg_circle`, `svg_line`, `svg_path`, `svg_text`.
- **Streaming-Safe Escaping**: `escape_text`, `escape_attr`, automatic `]]>` CDATA splitting.
- **Validation**: `validate_name` (QName/NCName), `validate_comment`, `validate_tree` (unbound namespace prefixes, invalid names, invalid comments/PIs).
- **Pretty-Printing & Compact Output**: Iterative `to_xml` with `indent`, `pretty`, `xml_declaration`, `self_close_empty`, `sort_attrs`.
- **XPath-lite Queries**: `query` supporting `/root/child`, `//tag`, `tag[@attr='val']`, `tag[@attr]`, `tag[idx]`, `/text()`, `/@attr`.
