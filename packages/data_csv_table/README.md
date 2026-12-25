# data_csv_table

Pure Redblue RFC 4180 header-indexed CSV tables: parsing, filtering,
grouping, immutable cell updates, and deterministic serialization.

## API

Required table operations:

- `from_rows(rows, options)` builds a table from a list of rows. The first row
  is the header unless `has_header: no` is supplied.
- `select_col(table, column)` returns one column as a list. `column` may be a
  header name or a zero-based index.
- `filter_eq(table, column, value, options)` returns a table containing only
  rows whose cell equals `value` exactly.
- `group_count(table, column, options)` returns a record mapping each distinct
  cell to its occurrence count, in first-seen order. Distinct groups are capped
  by `max_groups` (default `10000`).
- `to_csv(table, options)` renders a table as RFC 4180 text.

Additional helpers:

- `parse_csv(source, options)` / `parse` / `parse_table` / `from_csv` parse
  CSV text into a table.
- `parse_rows(source, options)` returns the raw parsed rows without applying a
  header.
- `headers` / `columns` / `column_names`, `rows`, `row_count`,
  `column_count`, and `has_column` describe a table.
- `column_values` is an alias for `select_col`; `select_columns` projects a
  subset of columns. Entries may be header names or zero-based indexes, and the
  projected header always uses the source column names.
- `filter_contains(table, column, needle, options)` keeps rows whose cell
  contains a substring.
- `group_counts` / `value_counts` return grouped results as a list of
  `{value, count}` records and accept the same optional `max_groups` options.
- `get_cell`, `set_cell`, `add_row`, and `add_column` provide immutable
  mutations.
- `to_records` / `from_records` convert between tables and record lists.
  With an explicit `header`, `from_records` rejects record keys that are not in
  the header unless `{allow_lossy_projection: yes}` is supplied.
- `stringify`, `serialize`, and `format_csv` are aliases for `to_csv`.

## Quick example

```redblue
import data_csv_table as C

set table to C.from_rows([
    ["name", "city", "units"],
    ["Ada", "London", "10"],
    ["Bob", "Paris", "5"],
    ["Ada", "Paris", "7"]
])

expect C.select_col(table, "name") to be ["Ada", "Bob", "Ada"]
expect C.group_count(table, "city") to be {London: 1, Paris: 2}
expect C.filter_eq(table, "name", "Ada").rows to be [["Ada", "London", "10"], ["Ada", "Paris", "7"]]

set text to C.to_csv(C.filter_eq(table, "city", "Paris"))
set again to C.parse_csv(text)
expect again.rows to be [["Bob", "Paris", "5"], ["Ada", "Paris", "7"]]
```

## Parsed representation

A table is a record with these fields:

- `kind` is always `"data_csv_table.table"`.
- `version` is the table schema version.
- `header` is the ordered list of column names.
- `rows` is the ordered list of data rows; every cell is text.
- `headers`, `columns`, `names`, and `data` are aliases for the header and rows.
- `index` maps each unique header name to its first zero-based position. Headers
  may be empty or contain arbitrary text; lookups fall back to the ordered
  header list if the host record representation cannot expose a header key.
- `options` stores the normalized parser and writer settings.

Tables never depend on record hash order, so serialization and grouping are
stable across repeated round-trips. Table helpers also accept a raw list of
rows, in which case the first row is treated as the header. When `to_csv`
receives a raw list of rows without an explicit `header` option it writes every
row as data, including the first (so `include_header` has no effect on that
legacy raw-row form); pass `header: [...]` to attach an explicit header that
is emitted only when `include_header` is enabled.

## Accepted CSV syntax

- RFC 4180 comma-separated records with quoted fields.
- Quoted fields may contain delimiters, doubled quotes, CR, LF, and CRLF.
- LF, CRLF, and lone CR record separators, including mixed input.
- Optional UTF-8 BOM at the beginning of the input.
- Empty fields, trailing delimiters, blank records, and ragged rows.
- Unicode text, including multi-byte characters and emoji.
- Configurable delimiter, quote, escape, and full-line comment characters.
- Optional field trimming and empty-line skipping.

Malformed input is rejected by default: unterminated quoted fields, stray
quotes inside unquoted fields, text after a closing quote, and dangling escape
characters all raise a normal Redblue runtime failure that can be handled with
`try` / `catch`.

## Options

Both parsers and `to_csv` accept an optional options record. Unknown option
keys are ignored and preserved by table operations.

| Option | Default | Meaning |
| --- | --- | --- |
| `delimiter` / `separator` | `","` | Single-character field separator. |
| `quote` / `quote_char` | `"\""` | Single-character quote. Use `nothing` or `""` to disable quoting. |
| `escape` / `escape_char` | `nothing` | Optional single-character escape used inside quoted fields. |
| `comment` / `comment_prefix` | `nothing` | Skip full lines beginning with this prefix. |
| `strict` | `yes` | Reject malformed quoting and text after a closing quote. |
| `trim_fields` / `trim` | `no` | Trim surrounding whitespace from every parsed cell. |
| `skip_empty_lines` | `no` | Drop blank records during parsing. |
| `has_header` | `yes` | Treat the first row as the header. |
| `header` | `nothing` | Explicit header list; when set with `has_header: yes`, all rows are data. |
| `include_header` | same as `has_header` | Emit the header row from `to_csv`. |
| `zero_width_rows` | `no` | Enable `""` zero-width rows in parser/table/writer round-trips. Zero-column tables with rows require this option for `to_csv`; quote-empty-only documents parse back as zero-column tables with zero-width data rows instead of consuming the first row as a header. |
| `strict_width` | `no` | Reject rows whose width differs from the header width. |
| `allow_duplicate_headers` | `no` | Permit duplicate names; lookups use the first occurrence. |
| `allow_space_after_quote` | `no` | Ignore spaces and tabs between a closing quote and the delimiter. |
| `quote_all` | `no` | Quote every field on output. |
| `trailing_newline` | `yes` | Append a final line ending on output. |
| `line_ending` / `newline` | `"\r\n"` | `CRLF`, `LF`, `CR`, or the literal line ending. |
| `neutralize_formulas` | `yes` | Neutralize CSV formula-injection prefixes on output by default; set to `no` to emit raw legacy output. |
| `formula_prefix` | `"'"` | Non-empty prefix inserted before formula-like fields when `neutralize_formulas` is enabled. |
| `case_sensitive` | `yes` | Default case sensitivity for `filter_eq` and `filter_contains`; persists in table settings and accepts per-call overrides. |
| `max_input_chars` | `10000000` | Maximum parsed input length in characters (at most `100000000`). |
| `max_rows` | `1000000` | Maximum rows/records accepted or emitted (at most `100000000`). |
| `max_columns` | `100000` | Maximum header/row width in columns (at most `10000000`). |
| `max_field_chars` | `1000000` | Maximum characters in any header name or cell (at most `100000000`). |
| `max_output_chars` | `20000000` | Maximum serialized CSV output length in characters (at most `200000000`). |
| `max_groups` | `10000` | Maximum distinct groups accepted by `group_count`, `group_counts`, and `value_counts` (at most `1000000`). |
| `max_total_cells` / `max_cells` | `10000000` | Maximum total header plus data cells accepted by a table, constructor, parser row list, or writer document (at most `100000000`). |
| `max_total_chars` / `max_total_field_chars` / `max_total_cell_chars` | `20000000` | Maximum combined character length of all header and data cells accepted by constructors, parsers, and writers (at most `200000000`). |
| `allow_lossy_projection` | `no` | Permit `from_records` explicit-header projection to discard record keys not present in the header. |

The writer quotes fields containing the delimiter, the quote character, CR,
LF, or leading/trailing whitespace of any Unicode whitespace character. Quotes are doubled by default; when an
escape character is configured it is used instead. If quoting is disabled and
a field cannot be represented safely, `to_csv` raises instead of emitting a
lossy record.

Formula neutralization is enabled by default and prefixes output fields whose
first non-whitespace character is `=`, `+`, `-`, or `@`, or that begin with a
tab, CR, or LF, with `formula_prefix` (default `'`). The prefix counts toward
`max_field_chars`, so neutralized output stays within the same field cap and
round-trips through `parse_csv` with the same options. Parsed and in-memory
table values are left unchanged; pass `{neutralize_formulas: no}` only for a
trusted raw-output path. All numeric resource caps must be safe non-negative
whole numbers within the documented upper bounds and fail fast with a normal
runtime failure when an input, row, column, field, or output boundary is
exceeded. For raw row lists, constructor and reader `max_rows` counts data rows
after the first header row, matching table semantics. The raw-list `to_csv`
form writes every raw row as data (including the first, and an explicit
`header` is emitted separately), so its `max_rows` counts every row in the raw
list. Explicit `header` values supplied to `to_csv` enforce the duplicate
header policy just like constructors. Error fragments quoting untrusted names escape
control, ANSI, C1, bidi, and invisible format characters as `\xNN`, `\uNNNN`,
or `\UNNNNNNNN` sequences.

## Filtering and grouping

`filter_eq` compares text exactly and matches a stored empty cell when the
requested value is `nothing` or `""`. Pass `{case_sensitive: no}` as the fourth
argument for case-insensitive matching. Numbers and booleans are converted to
their canonical text form before comparison.

```redblue
set paris to C.filter_eq(table, "city", "PARIS", {case_sensitive: no})
set cities to C.group_count(table, "city")
set city_entries to C.group_counts(table, "city")
```

`group_count` returns a record whose keys are the distinct cell values and
whose values are counts, with distinct cardinality bounded by `max_groups`.
`group_counts` returns the same information as a list of `{value, count}`
records, which is convenient when group values are not valid identifiers.
Non-finite numeric scalars (`NaN`, `Infinity`, `-Infinity`) are rejected by
constructors, mutators, filters, grouping, and the writer.

## Mutation

`set_cell(table, row_index, column, value)` returns a new table and leaves the
original unchanged. Missing intermediate cells are padded with empty text.
`add_row` appends a row, and `add_column` appends a column with an optional
fill value for rows without a supplied value. Duplicate column names are
rejected unless the table was created with duplicate headers enabled. Every
mutation normalizes hand-built header cells and row cells to text before
returning the new table, so derived tables keep the documented text-only
representation.

## Tests

Run from the package directory:

```sh
rb test tests/data_csv_table_test.rb
for f in tests/*.rbl; do rb test "$f"; done
```

Or run the delta gate from the workspace root:

```sh
bash ops-core/verify.sh data_csv_table target-repo
```

The canonical source is `src/data_csv_table.rbl`; `src/data_csv_table.rb`
remains an identical compatibility mirror for existing `.rb` consumers.

The original suite covers nominal parsing and serialization, BOM and mixed line
endings, quoted delimiters and embedded newlines, custom delimiters and
escapes, malformed input, duplicate headers, ragged rows, empty tables,
Unicode, immutable mutations, record conversion, and large stress tables.
Slice 2 hardening cases additionally cover explicit and generated headers,
strict width checks, multi-character comment markers, BOM placement,
whitespace and multibyte delimiters, quote-disabled failures, lenient
recovery, unusual record keys, unknown option preservation, 50k-character
field and 1200-row round-trip stress, multi-thousand-column tables, and 10k-key
group counts.

Slice 3 hardening adds:

- Structural-character rejection for the UTF-8 BOM, so the BOM can never be
  confused with a delimiter, quote, escape, or comment prefix.
- Defensive table-shape validation, whole-number index validation, and
  deterministic handling of malformed table records.
- Empty, delimiter-only, CR-only, mixed-line-ending, comment-at-EOF,
  multibyte-quote, control-character, combining-mark, and embedded-BOM cases.
- Strict and lenient malformed-quote matrices, quote-disabled unsafe-field
  matrices, invalid option/type combinations across every entry point, and
  mutation payload validation.
- Bounded stress coverage for 5,000 mixed rows, a 120k-character quoted field,
  thousands of columns and group keys, six repeated custom-option round-trips,
  and adversarial quote/escape runs that must fail without hanging.
- Extra API misuse/edge-path checks for bad source/option types, selector/index
  validation, empty/header-only behavior, mutation immutability, and record
  normalization/ordering.
- RFC 4180 reading vectors plus byte-stable idempotence over LF/CRLF/CR,
  custom quote/escape/delimiter/comment, quote-all, and backslash-escape
  option sets.
- Consistent default option normalization for hand-built table records, so
  `add_row` and `add_column` apply the same `strict_width` and
  `allow_duplicate_headers` defaults as constructor-built tables.
- Large mixed-table coverage (1,500 rows) across parsing, serialization,
  filtering, grouping, selection, and column mutation.
- Defensive raw-row validation so a list containing scalars is rejected by
  every read-only helper instead of being silently treated as an empty or
  partial table.
- Header cells on hand-built table records are normalized to text by the
  read-side helpers, matching constructor output and raw-list behavior so
  `headers`, selectors, projections, record conversion, and mutations agree.
- Mutation-time normalization of hand-built header and row cells, with
  duplicate column checks performed against normalized names, so `add_row`,
  `add_column`, and `set_cell` never crash on non-text cells or bypass
  duplicate detection.
- Contract coverage for integral-float selectors across selection, filtering,
  grouping, projection, and mutation, plus alias entry-point equivalence and
  quote-disabled literal quote/backslash fields.
- Rejection of malformed table records whose `rows` contain non-list entries,
  and writer-side `strict_width` enforcement for table records and raw row
  lists so ragged rows cannot be serialized when the option is enabled.
- Final composition coverage for BOM/comment/trim/skip options, quote-all
  escape/comment byte stability, comment-looking raw cells, projection and
  mutation option preservation, and scalar filter/group/fill normalization.
- Extra5 alias and edge coverage for parse/writer entry points, descriptor
  probes, constructor header modes, record raggedness, mutation padding and
  duplicate policy, scalar filter/group normalization, parser option
  composition, and writer strict-width/comment-quoting failures.
- Extra6 coverage provides at least one distinct edge or failure case for
  every public entry point, including partial comment prefixes, tab
  delimiters, explicit empty headers, normalized duplicate rejection,
  ragged raw reads, normalized hand-built cells, float selector failures,
  empty group keys, alias-specific option errors, and `to_csv` raw-list
  `strict_width` enforcement.
- A canonical `src/data_csv_table.rbl` mirror registered through the package
  and repository module paths, while the existing `.rb` source stays valid.

- Final edge coverage for `allow_space_after_quote` (spaces and tabs accepted,
  other trailing characters rejected), tab delimiters, custom quote
  characters, explicit-header raw-row emission, exact `max_output_chars` and
  multibyte character budgets, empty column projections, `max_groups`
  boundaries, and scalar fill normalization.

Adversarial security coverage adds opt-in CSV formula-injection
neutralization (including custom prefixes and quoted/raw-row output),
configurable parser/constructor/mutation/serializer resource caps at exact
boundaries, full control/ANSI/C1/bidi/invisible-character escaping in error
tokens, and normalized record-key duplicate validation in `from_records`.

## Attribution

RFC 4180 quoting, embedded newline handling, header indexing, filtering,
grouping, and canonical emission are modelled on Python `csv` (PSF-2.0), the
Rust `csv` crate (Unlicense OR MIT), Go `encoding/csv` (BSD-3-Clause), and Node
`csv-parse` (MIT). The implementation is original pure Redblue and uses no FFI
or native shim.

## License

MIT
