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
converted with `to_text`, but numbers must be finite (explicit NaN self-identity
and `value - value is 0` checks reject non-finite values with a catchable
error); `nothing` becomes an empty string.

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
- Control characters and noncharacters are preserved as-is per WHATWG HTML5
  (parse errors are not character deletion).
- Unknown references are left unchanged.

Decoding is one pass only: `&amp;lt;` becomes `&lt;`, never `<`.
By default named references are decoded in text context, where legacy
semicolon-less names match even when followed by letters or `=`. For attribute
values, pass `{context: "attribute"}` or call `unescape_attr(value, options)`.
Attribute context enforces the WHATWG rule that a legacy name without `;`
followed by an ASCII alphanumeric or `=` is not decoded (`&notit;` stays
`&notit;`), matching browser parsing and avoiding attribute/text mutation
differentials. Numeric references decode identically in both contexts.

The `options` parameter must be `nothing` or a record whose only allowed key is
`context` with value `"text"` or `"attribute"`; any other key, value, or
non-record shape raises a catchable error.

```redblue
web_html_escape.unescape_html("&lt;p&gt;Hello &amp; welcome&lt;/p&gt;")
// "<p>Hello & welcome</p>"
web_html_escape.unescape_html("&#x1F600; &copy; &eacute;", {context: "text"})
// "😀 © é"
web_html_escape.unescape_html("&notit;", {context: "attribute"})
// "&notit;"
web_html_escape.unescape_attr("&copy 2020 &notit;")
// "© 2020 &notit;"
```

### `unescape_attr(value, options)`

Convenience wrapper for `unescape_html(value, {context: "attribute"})`.
`options` must be `nothing` or an empty record; attribute context is mandatory
and cannot be overridden.

### `escape_attr(value, options)`

Escapes a value for use inside a quoted attribute. It escapes `&`, `<`, `>`,
`"`, and `'`, and it encodes ASCII control bytes as numeric references so they
cannot break out of an attribute or be normalized away by a parser. NUL is
written as `&#xFFFD;`. The result does not include surrounding quotes.
`options` must be `nothing` or a record containing at most `{quote: yes}`
(escaping quotes is mandatory for attribute safety).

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

`content` is escaped by default and must be scalar text, a number, a boolean, or
`nothing`; content records are rejected so they cannot be mistaken for options.
A void element ignores content and is written without a closing tag. A
non-void element with no content is written as an empty pair of tags. Pass
`{self_closing: yes}` only for void elements; requesting it for a non-void
element raises a catchable error rather than emitting invalid HTML. The
explicit fourth-argument `options` record accepts `content`/`body`/`text`,
`escape_content`/`escape`/`escaped`, and `raw`. Raw content is opt-in only
through that explicit options argument, never through the third argument.
Raw output (from `{raw: yes}` or `{escape_content: no}`) is constrained to
inert, attribute-free markup: only simple formatting tags (`b`, `i`, `em`,
`strong`, `span`, paragraphs/lists, headings, `br`/`hr`/`wbr`, and similar
safe elements) are permitted inside normal in-body container parents, every
closing tag must match a tag opened in the raw content, and attributes,
active/raw-text/forbidden/unknown tags, declarations, processing instructions,
comments, NUL bytes, and C0 controls (other than tab/LF/FF/CR) raise a
catchable error. Parent containers with table/select/foreign/RCDATA/head
insertion modes, and child tags that would implicitly close or restructure the
parent (for example a block inside `p` or an anchor inside `a`), are rejected
fail-closed. This keeps the safe builder from being used as an unvalidated
markup pass-through; use the default escaped content mode for arbitrary text.

Option values are validated strictly: only literal `yes`/`no` booleans are
accepted (`nothing` keeps the safe default), and malformed values (including
text such as `"yes"`/`"no"`) or unknown option keys raise a catchable error.
Conflicting or duplicate aliases with non-`nothing` values (such as both
`escape_content` and `escape`, both `content` and `body`, positional content
plus an option content alias, or `raw` combined with any `escape*` alias)
raise a catchable error instead of resolving by order; `nothing` aliases are
ignored. The same fail-closed alias rule applies
to `strip_tags` flags. All supplied option values are validated up front,
including for void tags and when explicit content is supplied. Option records are capped at 64 keys and key
names at 256 characters. `escape_html` accepts the same strict `{quote: ...}`
values. `escape_attr` requires `nothing` or `{quote: yes}`, `unescape_html`
accepts only `{context: "text" | "attribute"}`, and `unescape_attr` accepts
only `nothing` or an empty record; any other option shape or key raises a
catchable error.

Attribute names that match event handlers (`on*`), `srcdoc`, `style`, any
colon-containing or framework-directive name (`x-on:*`, `v-on:*`, `ng-*`,
`hx-*`, `x-*`, `v-*`, `svelte-*`, `wire:*`, `data-hx-*`, `data-action`,
`data-controller`, and similar), or invalid attribute syntax are dropped, as
are URL attributes (`href`, `src`, `action`,
`formaction`, `poster`, `cite`, `data`, `background`, `xlink:href`,
`xlink:actuate`, `xml:base`, `usemap`, `longdesc`, `profile`, `manifest`,
`codebase`, `classid`, `dynsrc`, `lowsrc`)
and URL-list attributes (`srcset`, `imagesrcset`, `ping`, `archive`) whose value
uses any scheme outside the safe allowlist (`http`, `https`, `mailto`, `tel`,
`ftp`, `ftps`), has an ambiguous/missing scheme, is a protocol-relative
network-path reference (`//host`), uses backslash/backslash-normalized network
paths (`\\host`, `/\host`, `\/host`), or keeps changing under entity decoding
past the bounded decode depth. Controls, whitespace, entity encoding, and
percent-encoding are normalized in a bounded loop before the URL-shape check,
validating decoded percent chains as UTF-8 and failing closed on truncated,
malformed, or non-canonical UTF-8 escapes, so encoded protocol-relative and
backslash forms fail closed too. Active and
raw-text elements (`script`,
`style`, `iframe`, `object`, `embed`, `applet`, `frame`, `frameset`, `xmp`,
`noembed`, `noframes`, `plaintext`, `template`, `portal`, `link`,
`noscript`, and `foreignObject`) are rejected with a catchable error.
DOM-clobbering named-property attributes (`id`, `name`) and the customized
built-in selector `is` are always dropped, as are SVG/MathML namespace
attributes (`xmlns`, `xmlns:xlink`, `xlink:href`, `xlink:actuate`,
`xml:base`, and their underscore-normalized spellings); no caller-supplied
attribute can shadow `document`/window properties or instantiate an
attacker-selected custom element. Standard
HTML, SVG and MathML elements are explicitly allowlisted; unknown hyphenated
HTML custom elements (`my-widget`, `x-card`) and colon-namespaced component
tags are rejected rather than emitting active custom-element code. Plain
legacy names without `-` or `:` cannot register a custom-element constructor
and remain accepted within the tag-name syntax bounds. Tag-sensitive attributes are also dropped:
`http-equiv` on `meta` (blocking refresh), `href`/`target` on `base`,
`target`/`formtarget` everywhere (reverse tabnabbing), and SMIL
animation-driving attributes (`attributeName`, `to`, `from`, `values`, `by`) on
animation elements. This screening applies equally to SVG/MathML
foreign-content tags.

Tag names must be 1-128 bytes of ASCII letters, digits, `:`, `_`, or `-`
starting with a letter; unrecognized names containing `-` or `:` are rejected
as custom/namespaced elements. Names that exceed 256 characters are dropped. At most
1,024 attributes may be supplied (checked before enumerating record keys) and
attribute-value lists are capped at 1,024 items and 200,000 joined characters
during iteration; overflow raises a catchable error. The total rendered
attribute bytes are capped at 200,000 and the complete rendered tag at 400,000
bytes; both budgets measure UTF-8 bytes, not characters. When duplicate names appear in a list, the first one wins, matching
browser parsing. Malformed attribute containers (records without `key`/`name`,
lists other than `[name, value]`, scalar entries) raise a catchable error;
non-text attribute names are explicitly dropped.

```redblue
web_html_escape.render_tag("a", {href: "/x?a=1&b=2", class: ["a", "b"]}, "1 < 2")
// "<a href=\"/x?a=1&amp;b=2\" class=\"a b\">1 &lt; 2</a>"
web_html_escape.render_tag("img", {src: "a\"b"})
// "<img src=\"a&quot;b\">"
web_html_escape.render_tag("div", {title: "x"}, "<b>raw</b>", {raw: yes})
// "<div title=\"x\"><b>raw</b></div>"
```

### `strip_tags(value, options)`

Removes tags, comments (`<!-- ... -->`), declarations (`<!DOCTYPE ...>`), and
processing instructions (`<? ... ?>`). In HTML content `<![CDATA[...]]>` is a
bogus declaration rather than an XML CDATA section, and bogus declarations and
processing instructions terminate at the first `>` regardless of quotes;
DOCTYPE public/system quoted identifiers are scanned with their HTML tokenizer
quote-aware states. HTML5 abrupt
comment forms (`<!-->` and `<!--->`) and `--!>` comment closes are recognized,
and unclosed comments still run to the end of the input. Tags are tokenized with
HTML attribute rules: a quote starts an attribute value only after `=`
(optionally followed by whitespace), so quotes inside unquoted values do not
hide the rest of the document, while quoted `>` bytes in attribute values do
not end the tag. Script contents are removed using the WHATWG script-data
escaped and double-escaped tokenizer states, so nested `<!--<script>` comment
sequences cannot leak script text. Raw text inside `style` and HTML
scripting-enabled `noscript` elements is removed together with the closing tag;
in foreign content (`<svg>`/`<math>`) `script`, `style`, and `noscript` are
ordinary foreign elements, so their tags are stripped and their children are
parsed normally instead of entering HTML script-data/RAWTEXT/noscript discard
states. HTML integration points (`foreignObject`, `desc`, SVG `title`,
MathML text elements, and HTML-encoded `annotation-xml`) return children to HTML
mode, where `noscript` raw-text discarding applies again. The RCDATA
elements `textarea` and `title` keep their contents as literal text with
character references decoded, while the RAWTEXT elements `xmp`, `iframe`,
`noembed`, and `noframes` keep their contents as literal text without entity
decoding; `plaintext` consumes the rest of the input literally. Namespace tracking keeps
`textarea`/`title` RCDATA semantics in HTML only: inside `<svg>`/`<math>`
foreign content they are ordinary elements, so nested `<script>` bodies are
discarded instead of being emitted as escaped text, while foreign integration
points (`foreignObject`, `desc`, SVG `title`, MathML text elements) return to
HTML parsing for their children. Markup bytes in every output text segment, including raw-text/RCDATA content and
literal `<`/`>` in ordinary text, are output as escaped text (`<` becomes `&lt;`
and `>` becomes `&gt;`), so tag stripping cannot re-emit nested or resurrected
markup. Expressions such as `a < b` therefore become `a &lt; b`. Character
references are decoded within each remaining normal text segment by default, so
removing markup cannot join text into a reference that never existed in the
source; pass `{decode_entities: no}` to keep them encoded.

`strip_tags` output is HTML-safe by default: it always escapes `<`, `>`, `"`,
`'`, and `&`, so removed comments and tags cannot combine with adjacent text
or decoded character references to recreate active tags on a re-parse, and the
result can be embedded directly as element text or inside a quoted attribute
value (`a & b` becomes `a &amp; b`, `<p>a &amp; b</p>` becomes `a &amp; b`,
and `<p>&amp;lt;script&amp;gt;</p>` stays `&amp;lt;script&amp;gt;`). Pass
`{html_safe: no}` (alias `{escape_ampersands: no}`) for legacy plain extracted
text that preserves `&` unescaped (`a &amp; b` becomes `a & b`); that opt-out
is not safe for direct re-embedding. Strict `yes`/`no` validation applies to
the flag just like `decode_entities`; `nothing` keeps the safe default.

```redblue
web_html_escape.strip_tags("<p>Hello <b>world</b></p><!-- note -->")
// "Hello world"
web_html_escape.strip_tags("<p title=\"1 > 0\">a &amp; b</p>")
// "a &amp; b"
web_html_escape.strip_tags("<p title=\"1 > 0\">a &amp; b</p>", {html_safe: no})
// "a & b"
web_html_escape.strip_tags("<script>alert(1)</script>safe")
// "safe"
```

## Errors

Invalid or oversized tag names, invalid attribute containers, malformed option
values or non-record options, oversized attribute-value lists or aggregate
render budgets, non-finite numbers, unsafe raw content, and unescapable values
raise a catchable Redblue runtime error. Validation failures include an
unconditional host guard so they still abort if assertions are disabled.

Attribute drop-versus-raise contract: structural/container problems (malformed
attribute containers, unknown option keys, oversized aggregate budgets, unsafe
tag names or raw content) raise a catchable error. Per-attribute policy
violations (invalid attribute syntax, event handlers, `srcdoc`, `style`,
DOM-clobbering/customized-built-in and namespace attributes,
framework/namespaced names, tag-sensitive forbidden names, and URL attributes
with dangerous schemes or ambiguous protocol-relative/backslash shapes) are
silently dropped, with duplicate list entries keeping the first value; callers
that need to detect dropped attributes should validate their own configuration
or rely on the pinned tests in this package.

NUL policy: `escape_attr` writes NUL as `&#xFFFD;` because attribute values must
not carry raw control bytes. Element-text and parsing APIs (`escape_html`,
`unescape_html`, and `strip_tags`) preserve literal input bytes including NUL
and other controls for byte-exact WHATWG-parser parity and because escaping
still encodes markup delimiters; numeric `&#0;` references decode to U+FFFD per
the HTML5 replacement rule. `render_tag` raw mode is stricter and rejects NUL
and disallowed C0 controls entirely.

Text inputs longer than 200,000 UTF-8 bytes are rejected by `escape_html`,
`escape_attr`, `unescape_html`, `render_tag`, and `strip_tags` with a catchable
error. Named-entity decoding is also bounded by an aggregate depth-weighted trie
work ceiling (2,000,000 units per call) that fails closed with a catchable error
on adversarial near-maximum-depth entity runs. Repeated complete references
use a bounded per-token memo charge, so a maximum-size 200,000-byte input made
of valid long named references (including alternating distinct references that
defeat the memo) decodes within budget while malformed deep prefixes still fail
closed. Multibyte text is measured by encoded bytes, not code points, so both
public inputs and attribute-value list totals cannot bypass the byte-oriented
scanner budgets. Inputs beyond the byte limit are rejected. The entity table is
compiled into static immutable flat trie constants, and every decode returns
fresh text without exposing a mutable module cache or shared table reference,
so callers cannot poison decoding or stripping for later calls. These caps keep
every scan bounded and linear, including inputs made mostly of entity
references, comments, tags, or malformed markup.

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
hardening suites cover entity longest-match boundaries, malformed references,
maximum-size valid long-entity runs, DOM-clobbering and namespace attribute
blocking, default HTML-safe strip_tags re-parse mXSS, code-point and
control/noncharacter boundaries, attribute control encoding,
malformed tag and attribute containers, abrupt comments, CDATA/declaration
parser parity, raw-text closing boundaries, input and byte-budget limits,
option boundaries, SMIL/foreign-content filtering, non-finite guards, and
larger stress payloads.

## License

MIT
