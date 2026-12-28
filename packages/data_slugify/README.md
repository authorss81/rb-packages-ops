# data_slugify

A pure Redblue Unicode-aware slug generator. It transliterates accented Latin,
Greek, and Cyrillic letters to ASCII, lowercases text, collapses every run of
non-alphanumeric characters to a single hyphen, trims leading and trailing
hyphens, and can cap a slug by character count. No capabilities, filesystem
access, network access, FFI, or host-language calls are required.

Concept id: `data_data_slugify`

## Import

```redblue
import data_slugify as S
```

## API

### `slugify(value)`

Returns a lowercase ASCII slug made of letters, digits, and single hyphens.
Precomposed accents, ligatures, combining marks, fullwidth compatibility forms,
and common Greek and Cyrillic letters are transliterated. Characters with no
ASCII mapping act as separators. Leading and trailing hyphens are removed.

```redblue
S.slugify("Héllo, Wörld!")        // "hello-world"
S.slugify("  --A  B--  ")         // "a-b"
S.slugify("Crème brûlée")         // "creme-brulee"
S.slugify("Straße & Æther")       // "strasse-aether"
S.slugify("Москва")               // "moskva"
S.slugify("中文")                 // ""
```

### `slugify_with_fallback(value, fallback)`

Calls `slugify` and returns `fallback` exactly as supplied when the result is
empty. `fallback` must be text.

```redblue
S.slugify_with_fallback("中文", "item") // "item"
S.slugify_with_fallback("Hello", "item") // "hello"
```

### `transliterate(value)`

Maps Latin, Greek, and Cyrillic letters to ASCII while preserving case and all
other characters. Fullwidth compatibility letters and digits become their
ASCII equivalents, and ideographic spaces become ordinary spaces. Combining
diacritics and invisible format characters are removed. Ligatures expand to
their letter sequences.

```redblue
S.transliterate("Café naïve")  // "Cafe naive"
S.transliterate("e\u0301")     // "e"
S.transliterate("Æther")       // "AEther"
S.transliterate("ＡＢＣ１２３") // "ABC123"
S.transliterate("日本語")       // "日本語"
```

### `collapse_separators(value)`

Keeps ASCII letters and digits, replaces each run of other characters with one
hyphen, and removes leading and trailing hyphens. Case is preserved.

```redblue
S.collapse_separators("Hello___World --- again") // "Hello-World-again"
S.collapse_separators("  --A  B--  ")            // "A-B"
```

### `truncate_slug(value, max_length)`

Caps a slug at `max_length` characters. The slice is character-based, so a
multi-byte codepoint is never split. Any hyphen exposed at either end by the cut
is removed. `max_length` must be a non-negative whole number; zero returns an
empty string.

```redblue
S.truncate_slug("abcdefghijklmnopqrstuvwxyz", 10) // "abcdefghij"
S.truncate_slug("abc-def-ghi", 4)                 // "abc"
S.truncate_slug("中文字符", 2)                     // "中文"
```

## Error behavior

Passing a non-text value to a text argument, passing a non-text fallback, or
using a negative, fractional, or non-finite `max_length` raises a catchable
Redblue runtime error.

```redblue
set caught to no
try
    S.slugify(42)
catch error
    set caught to yes
end
```

## Tests

Run the package tests from this directory:

```sh
rb test tests/data_slugify_test.rbl
```
