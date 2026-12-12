# web_html_escape

A pure Redblue HTML5 escaping toolkit. It escapes untrusted text for element
content and attributes, decodes the complete WHATWG named entity table plus
numeric character references, renders safe tags, and strips tags from HTML-like
text. There are no host-language calls, filesystem access, network access, or
capability requirements.

## Import

```redblue
import web_html_escape
```

The package ships `modules/web_html_escape.rb`, which resolves
`import web_html_escape` when tests or programs run from the package root.

## API

### `escape_html(value, options)`

Escapes `&`, `<`, `>`, `"`, and `'` so text can be placed in element content.
`&` becomes `&amp;`, `<` becomes `&lt;`, `>` becomes `&gt;`, `"` becomes
`&quot;`, and `'` becomes `&#x27;`. Text is escaped in one pass, so existing
entities are escaped again rather than decoded. Numbers and booleans are
converted with `to_text`; `nothing` becomes an empty string.

Pass `{quote: no}` to leave double and single quotes unchanged while still
escaping `&`, `<`, and `>`.

```redblue
web_html_escape.escape_html("<script>alert('x')</script>")
// "&lt;script&gt;alert(&#x27;x&#x27;)&lt;/script&gt;"
```

### `unescape_html(value, options)`

Decodes HTML5 character references in a single pass:

- All named references in the WHATWG HTML5 table, including legacy names that
  omit the semicolon (`&amp`, `&copy`, `&not`), are recognized.
- Decimal references (`&#65;`) and hexadecimal references (`&#x41;`,
  `&#X41;`) are recognized, with or without a trailing semicolon.
- Null, surrogate, and out-of-range code points become U+FFFD.
- Numeric references in the C1 range use the HTML5 Windows-1252 replacements.
- Invalid controls and noncharacters are dropped, matching Python
  `html.unescape` behavior. This is stricter than the HTML5 numeric-reference
  algorithm, which emits them after reporting a parse error.
- Unknown references are left unchanged.

Decoding is one pass only: `&amp;lt;` becomes `&lt;`, never `<`.

The `options` parameter is accepted for API symmetry but ignored.

```redblue
web_html_escape.unescape_html("&lt;p&gt;Hello &amp; welcome&lt;/p&gt;")
// "<p>Hello & welcome</p>"
web_html_escape.unescape_html("&#x1F600; &copy; &eacute;")
// "😀 © é"
```

### `escape_attr(value, options)`

Escapes a value for use inside a quoted attribute. It escapes `&`, `<`, `>`,
`"`, and `'`, and it encodes ASCII control bytes as numeric references so they
cannot break out of an attribute or be normalized away by a parser. NUL is
written as `&#xFFFD;`. The result does not include surrounding quotes. The
`options` parameter is accepted for API symmetry but ignored.

```redblue
web_html_escape.escape_attr("a\"b'c&<>")
// "a&quot;b&#x27;c&amp;&lt;&gt;"
```

### `render_tag(name, attrs, content, options)`

Builds a complete element. `attrs` may be a record, a list of `[name, value]`
pairs, a list of `{name: ..., value: ...}` or `{key: ..., value: ...}` records,
a single attribute name, or `nothing`. Attribute names accept underscores,
which are written as hyphens. A `yes` value emits a bare boolean attribute; a
`no` or `nothing` value omits the attribute. List values for attributes such as
`class` are joined with spaces. Attribute values are always passed through
`escape_attr`.

`content` is escaped by default. A void element ignores content and is written
without a closing tag. A non-void element with no content is written as an empty
pair of tags. Pass `{self_closing: yes}` to force `<name ... />`. The `options`
record also accepts `content`/`body`/`text`, `escape_content`/`escape`, `raw`,
and a third argument that is an options record when it contains one of those
keys.

Attribute names are trusted input: `render_tag` does not treat them as a
sanitizer and does not restrict event-handler names. Names that are not valid
attribute names, or that exceed 256 characters, are dropped. At most 1,024
attributes may be supplied; extra entries raise a catchable error. When
duplicate names appear in a list, the first one wins, matching browser parsing.

```redblue
web_html_escape.render_tag("a", {href: "/x?a=1&b=2", class: ["a", "b"]}, "1 < 2")
// "<a href=\"/x?a=1&amp;b=2\" class=\"a b\">1 &lt; 2</a>"
web_html_escape.render_tag("img", {src: "a\"b"})
// "<img src=\"a&quot;b\">"
web_html_escape.render_tag("div", {id: "x"}, {content: "<b>raw</b>", raw: yes})
// "<div id=\"x\"><b>raw</b></div>"
```

### `strip_tags(value, options)`

Removes tags, comments (`<!-- ... -->`), CDATA sections, declarations
(`<!DOCTYPE ...>`), and processing instructions (`<? ... ?>`). HTML5 abrupt
comment forms (`<!-->` and `<!--->`) and `--!>` comment closes are recognized,
and unclosed comments still run to the end of the input. Tags are tokenized with
HTML attribute rules: a quote starts an attribute value only after `=`
(optionally followed by whitespace), so quotes inside unquoted values do not
hide the rest of the document, while quoted `>` bytes in attribute values do
not end the tag. Raw text inside `script` and `style` elements is removed
together with the closing tag. The RCDATA elements `textarea` and `title` keep
their contents as literal text, so tags inside them are not stripped. A `<`
that does not begin a plausible tag is kept as literal text, so expressions
such as `a < b` survive. Character references are decoded within each remaining
text segment by default, so removing markup cannot join text into a reference
that never existed in the source; pass `{decode_entities: no}` to keep them
encoded.

`strip_tags` is a text-extraction helper, not an HTML sanitizer. Because it
decodes character references by default and does not validate or re-encode the
remaining text, its output is not safe for direct insertion into HTML.

```redblue
web_html_escape.strip_tags("<p>Hello <b>world</b></p><!-- note -->")
// "Hello world"
web_html_escape.strip_tags("<p title=\"1 > 0\">a &amp; b</p>")
// "a & b"
web_html_escape.strip_tags("<script>alert(1)</script>safe")
// "safe"
```

## Errors

Invalid tag names, invalid attribute containers, and unescapable values raise a
catchable Redblue runtime error. Untrusted attribute names that contain spaces,
quotes, or other unsafe punctuation are dropped rather than emitted.

Text inputs longer than 200,000 characters are rejected by `escape_html`,
`escape_attr`, `render_tag`, and `strip_tags` with a catchable error.
`unescape_html` accepts up to 1,600,000 characters so that the escaped output of
any accepted value can always be decoded; the worst-case escape expansion is
8×. Inputs beyond that limit are also rejected. These caps keep every scan
bounded and linear, including inputs made mostly of entity references,
comments, tags, or malformed markup.

## Attribution

The named character reference table and numeric reference rules follow the
WHATWG HTML Standard and the table shipped with Python `html.entities`
(PSF-2.0). Escaping semantics are modeled on Python `html.escape`/`html.unescape`
(PSF-2.0), Go `html` (BSD-3-Clause), and npm `escape-html` (MIT). The
implementation is original pure Redblue.

## Tests

Run from the package directory so the module search path finds
`modules/web_html_escape.rb`:

```sh
rb test tests/web_html_escape_test.rb
rb test tests/web_html_escape_hardening_test.rbl
```

The nominal suite and the canonical `.rbl` hardening suite both pass. The
hardening suite covers entity longest-match boundaries, malformed references,
code-point and control/noncharacter boundaries, attribute control encoding,
malformed tag and attribute containers, abrupt comments, raw-text closing
boundaries, input limits, and larger stress payloads.

## License

MIT
