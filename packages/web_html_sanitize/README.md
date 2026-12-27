# web_html_sanitize

A pure Redblue allowlist HTML sanitizer. It parses HTML-like input, keeps a
conservative set of safe elements and attributes, removes dangerous elements
together with their raw contents, filters URL schemes, and escapes all remaining
text and attribute values. No host-language calls, filesystem access, network
access, or capability requirements are used.

Concept id: `web_web_html_sanitize`

## Import

```redblue
import web_html_sanitize as S
```

The package ships canonical `src/web_html_sanitize.rbl` (and a byte-identical
`.rb` compatibility copy). `modules/web_html_sanitize.rbl` and
`modules/web_html_sanitize.rb` resolve `import web_html_sanitize` when tests or
programs run from the package root.

## API

### `sanitize_html(value, options)`

Returns a sanitized HTML string. Safe tags are kept, unsafe tags are removed,
and text is escaped in one pass after HTML character references are decoded.

The default allowlist contains ordinary document and inline markup such as
`a`, `abbr`, `b`, `blockquote`, `br`, `code`, `div`, `em`, `h1`-`h6`, `hr`,
`i`, `img`, `li`, `ol`, `p`, `pre`, `span`, `strong`, `table`, `tbody`, `td`,
`th`, `thead`, `tr`, and `ul`. Unknown tags are dropped but their text content
is kept.

The following containers are dropped together with their contents:
`script`, `style`, `iframe`, `object`, `embed`, `applet`, `frame`, `frameset`,
`fencedframe`, `portal`, `noembed`, `noframes`, `noscript`, `template`, `xmp`,
`plaintext`, `listing`, `svg`, `math`, `title`, and `textarea`. Void elements
such as `base`, `link`,
`meta`, and `embed` never consume the following content. A drop-content tag that
is explicitly self-closed, such as `<iframe/>`, is removed without swallowing
the text or markup that follows it. Raw-text containers (`script`, `style`,
`textarea`, `title`, `listing`, `xmp`, `plaintext`) can never be re-enabled by a
custom tag allowlist.

Only allowlisted attributes survive. Global attributes include `id`, `class`,
`title`, `lang`, `dir`, `role`, `tabindex`, `hidden`, and `translate`; any
`data-*` or `aria-*` attribute is accepted. Tag-specific attributes cover links,
images, tables, lists, and time values. Event handlers (`on*`), `style`, and
`srcdoc` are always removed.

URL attributes (`href`, `src`, `cite`, `action`, `poster`, and similar) are
checked after entity decoding and control-character removal. Relative URLs,
fragments, and `http`, `https`, `mailto`, `tel`, `ftp`, and a small set of other
safe schemes are allowed. `javascript:`, `vbscript:`, `file:`, and unknown
schemes are rejected. `data:` URLs are accepted only for `img src` when the
media type is an allowlisted raster image such as `data:image/png`; empty
subtypes, SVG, XML, HTML, and unknown media types are rejected. `srcset` values
are split with the HTML living-standard candidate rules, so data URLs may
contain commas while every candidate URL is still scheme-checked. Whitespace
separated URL lists such as `ping` are split into tokens and every token is
scheme-checked, so a safe first URL cannot hide a dangerous later one.
Namespaced URI attributes (`xlink:href`, `xlink:src`, `xml:base`, and any other
`xlink:*` name) are treated as URLs too, so a custom attribute allowlist cannot
smuggle an unchecked `javascript:` target through a prefixed name.
`srcset` and `imagesrcset` share the same candidate parser.

```redblue
S.sanitize_html("<p>Hello <b>world</b></p>")
// "<p>Hello <b>world</b></p>"
S.sanitize_html("<script>alert(1)</script>safe")
// "safe"
S.sanitize_html("<p onclick=\"bad()\">hi</p>")
// "<p>hi</p>"
S.sanitize_html("<a href=\"javascript:alert(1)\">x</a>")
// "<a>x</a>"
S.sanitize_html("Tom & Jerry")
// "Tom &amp; Jerry"
```

`value` may be text, a number, a boolean, or `nothing` (which becomes an empty
string). Other containers raise a catchable Redblue runtime error.

#### Options

`allow_tags` (also `allowed_tags`, `allowedTags`, `tags`, or `allow`) replaces
the default tag allowlist with the supplied list. Dangerous tags such as
`script` and `iframe` are never allowed, even if listed.

`allow_attributes` (also `allowed_attributes`, `allowedAttributes`,
`allow_attrs`, `allowed_attrs`, `attrs`, or `attributes`) adds allowed
attributes. Pass a single name for one global attribute, a list for global
attributes, a record mapping tag names to attribute lists, or a list of
`[tag, attributes]` pairs. Malformed option containers are ignored rather than
raising, and existing safe defaults remain in force.

```redblue
S.sanitize_html("<p>x</p><b>y</b>", {allow_tags: ["b"]})
// "x<b>y</b>"
S.sanitize_html("<p custom=\"1\">x</p>", {allow_attributes: ["custom"]})
// "<p custom=\"1\">x</p>"
```

### `allow_tag(name, options)`

Reports `yes` when a tag is allowed by the active allowlist and `no` otherwise.
It accepts the same tag options as `sanitize_html` and never allows dangerous
tags.

```redblue
S.allow_tag("p")                                  // yes
S.allow_tag("script")                             // no
S.allow_tag("custom", {allow_tags: ["custom"]})   // yes
```

### `strip_tags(value, options)`

Removes tags, comments, CDATA sections, declarations, and processing
instructions, returning the remaining visible text. Quoted `>` bytes inside a
tag do not end the tag. Raw contents of `script` and `style` are removed, while
`textarea` and `title` keep their contents as literal text. A `<` that does not
begin a plausible tag is kept as text. Character references are decoded by
default; pass `{decode_entities: no}` to keep them encoded.

`strip_tags` is a text-extraction helper, not a sanitizer. Its output is not
safe to insert directly into HTML.

```redblue
S.strip_tags("<p>Hello <b>world</b></p>")
// "Hello world"
S.strip_tags("<script>alert(1)</script>safe")
// "safe"
S.strip_tags("<p>a &amp; b</p>")
// "a & b"
```

### `escape_attr(value, options)`

Escapes a value for use inside a quoted attribute. It encodes `&`, `<`, `>`,
`"`, and `'`, writes NUL and a literal U+FFFD as `&#xFFFD;`, and encodes ASCII
control bytes as numeric references. Encoding the replacement character keeps
attribute output idempotent after entity decode and escape. The result does not
include surrounding quotes. The `options` parameter is accepted for API
symmetry but ignored.

```redblue
S.escape_attr("a\"b'c&<>")
// "a&quot;b&#x27;c&amp;&lt;&gt;"
```

## Errors

Unsupported input containers raise a catchable Redblue runtime error. Malformed
markup is handled conservatively: an unparseable `<` is escaped as `&lt;`, and
an unclosed dangerous container is dropped through the end of the input.

## Attribution

The allowlist and URL-scheme model follows OWASP Java HTML Sanitizer
(Apache-2.0), Go bluemonday (BSD-3-Clause), Python bleach (Apache-2.0), and npm
sanitize-html (MIT). Entity and parsing behavior follows the WHATWG HTML
Standard and is consistent with Python `html.unescape` (PSF-2.0) and Go `html`
(BSD-3-Clause). Named references cover the ISO-8859-1 legacy set, the complete
HTML 4 Greek, punctuation, spacing, arrow, mathematical, set, and geometric
constants, and the HTML 4 format controls (`zwnj`, `zwj`, `lrm`, `rlm`).
Names are decoded with the tokenizer's longest-match rule and attribute-context
behavior: a semicolon-less reference is only recognized for the legacy set (and
the documented `apos`/`colon` compatibility aliases), and a legacy reference is
kept literal when the next attribute character is alphanumeric or `=`, so
values such as `?a=1&copy=2` are not silently rewritten. Unknown terminated
names are not rewritten through a shorter non-legacy prefix, so inputs such as
`&sup9;` stay literal while `&sup1;` correctly decodes to `¹`. ASCII control
bytes keep their numeric-reference spelling in attributes, making escaped
attribute output stable across repeated sanitize passes. The implementation is
original pure Redblue.

## Tests

Run from the package directory so the module search path finds
`modules/web_html_sanitize.rbl` or `modules/web_html_sanitize.rb`:

```sh
for test_file in tests/*.rbl tests/*.rb; do
    rb test "$test_file"
done
```

The hardening suites cover data URL media types, comma-aware `srcset` and
`imagesrcset` candidates, whitespace-separated `ping` URL lists, namespaced
`xlink:*` and `xml:base` URL attributes, self-closed drop containers, raw-text
tags that cannot be re-enabled, malformed comments and declarations, closing
tags with stray quotes, DOCTYPE internal subsets with nested conditional
sections and subset comments, quoting forms, malformed attribute syntax,
numeric and named entity boundaries, the expanded legacy/Greek/symbol reference
table including the remaining HTML 4 punctuation, spacing, and format-control
references (`OElig`, `oelig`, `Scaron`, `scaron`, `Yuml`, `fnof`, `circ`,
`tilde`, `lowast`, `sbquo`, `bdquo`, `lsaquo`, `rsaquo`, `ensp`, `emsp`,
`thinsp`, `zwnj`, `zwj`, `lrm`, `rlm`), longest-match decoding for names
that share a legacy prefix, literal bare non-legacy names, attribute-context
legacy named references,
numeric-reference control-byte round trips, NUL handling, option
and attribute error paths, quoted raw-text terminators, data candidates with
embedded commas, duplicate attributes, nested drop containers, `strip_tags`
raw-text edges, an XSS regression battery, idempotence, bounded stress inputs,
and linear handling of long unterminated open and closing tag runs. An extended
malformed-input suite additionally exercises bogus and unterminated markup
openers, malformed closing tags, declaration/comment/CDATA boundaries, control
and supplementary-plane numeric references, named-reference contexts, the full
safe/unsafe URL-scheme matrix, data-URL media policy, `srcset`/`imagesrcset`/
`ping` candidate lists, attribute grammar, malformed option containers,
catchable error paths, and repeated-sanitize idempotence over adversarial
corpora. An adversarial suite also covers attribute-state boundaries, Unicode
and delimiter URL-scheme obfuscation, encoded `data:`/`srcset`/`ping`
candidates, abrupt comments and nested declarations, raw-text close
separators, entity contexts, option/predicate coercions, and bounded stress
with idempotence and active-markup assertions. A compliance matrix enumerates
every HTML 4 named reference, every semicolon-less legacy reference, and the
legacy attribute-context guard. A deep-edge suite additionally covers entity
terminators at EOF and in attributes, Unicode and control-separated URL
schemes, data-image parameter/media boundaries, `srcset` empty-candidate and
comma separators, `ping` whitespace/comma boundaries, quoted DOCTYPE internal
subsets, tokenizer-level attribute grammar, scalar and option coercion error
paths, `strip_tags` decode boundaries, idempotence, and bounded stress across
the entity, `srcset`, `ping`, and attribute paths.

## License

MIT
