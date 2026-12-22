# data_slug

A pure Redblue slug and text normalizer. It converts arbitrary text into a
lowercase ASCII slug, collapses Unicode whitespace, and removes diacritical
marks from Latin letters. No capabilities, filesystem access, network access, or
host-language calls are required.

Concept id: `data_data_slug`

## Import

```redblue
import data_slug as D
```

The package ships `modules/data_slug.rb`, which resolves `import data_slug` when
tests or programs run from the package root.

## API

### `slugify_text(value)`

Returns a lowercase slug made of ASCII letters, digits, and single hyphens.
Accented Latin letters are reduced to their base letters, runs of other
characters become one hyphen, and leading or trailing hyphens are removed.

```redblue
D.slugify_text("  Hello, World!  ")     // "hello-world"
D.slugify_text("Café déjà vu")           // "cafe-deja-vu"
D.slugify_text("Straße & Æther")         // "strasse-aether"
D.slugify_text("Łódź -- 2026")           // "lodz-2026"
D.slugify_text("!!!")                    // ""
```

### `normalize_whitespace(value)`

Collapses every run of whitespace to a single space and trims the ends. Spaces,
tabs, line breaks, form feeds, and common Unicode spaces such as no-break and
ideographic spaces are all treated as whitespace.

```redblue
D.normalize_whitespace("  alpha \t\n beta  ")  // "alpha beta"
D.normalize_whitespace("\u00a0a\u2003b\u3000") // "a b"
D.normalize_whitespace("   ")                  // ""
```

### `strip_diacritics(value)`

Returns text with precomposed accented Latin letters replaced by their base
ASCII letters. Case is preserved. Ligatures and stroked letters are expanded
where needed (`ß` to `ss`, `Æ` to `AE`, `Ø` to `O`, `Ł` to `L`). Combining
diacritical marks are removed, so both composed and decomposed input normalize
to the same base text. Non-Latin characters pass through unchanged.

```redblue
D.strip_diacritics("Café naïve résumé")  // "Cafe naive resume"
D.strip_diacritics("ÄÖÜ ß ÆØÅ")           // "AOU ss AEOA"
D.strip_diacritics("e\u0301")             // "e"
D.strip_diacritics("日本語")               // "日本語"
```

## Error behavior

Passing a non-text value to any function raises a catchable Redblue runtime
error. Use `try`/`catch` when the input is untrusted.

```redblue
set caught to no
try
    D.slugify_text(42)
catch error
    set caught to yes
end
```

## Tests

Run the package tests from this directory:

```sh
rb test tests/data_slug_test.rb
```
