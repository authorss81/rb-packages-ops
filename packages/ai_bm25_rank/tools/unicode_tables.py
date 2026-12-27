#!/usr/bin/env python3
"""Regenerate ai_bm25_rank Unicode canonical tables from unicodedata.

Usage: python3 tools/unicode_tables.py [src/ai_bm25_rank.rbl]

The package declares BM25_UNICODE_VERSION in src/ai_bm25_rank.rbl. Run this
script with a Python whose unicodedata matches that version to refresh the
canonical combining-class table, full NFD decomposition table, canonical
composition pair table, and the single-probe canonical fast-path pattern.
"""

import collections
import sys
import unicodedata
from pathlib import Path

HANGUL_BASE = 0xAC00
HANGUL_END = 0xD7A3
INDIC_VOWELS = [
    0x09C7, 0x09BE, 0x0B47, 0x0BC6, 0x0BC7, 0x0C46,
    0x0CBF, 0x0CC6, 0x0D46, 0x0D47, 0x0DD9,
]


def literal_char(ch):
    cp = ord(ch)
    if ch == "\\":
        return "\\\\"
    if ch == '"':
        return '\\"'
    if cp < 32 or cp == 127:
        return "\\u%04X" % cp
    return ch


def ranges_of(codepoints):
    ranges = []
    start = previous = None
    for cp in codepoints:
        if start is None:
            start = previous = cp
        elif cp == previous + 1:
            previous = cp
        else:
            ranges.append((start, previous))
            start = previous = cp
    if start is not None:
        ranges.append((start, previous))
    return ranges


def decomposable_codepoints():
    return [
        cp for cp in range(0x110000)
        if not HANGUL_BASE <= cp <= HANGUL_END
        and unicodedata.normalize("NFD", chr(cp)) != chr(cp)
    ]


def ccc_block(version):
    groups = collections.defaultdict(list)
    for cp in range(0x110000):
        ch = chr(cp)
        if unicodedata.category(ch).startswith("M"):
            groups[unicodedata.combining(ch)].append(ch)
    pairs = []
    for cls in sorted(groups):
        for ch in groups[cls]:
            pairs.append((ord(ch), ch, cls))
    pairs.sort(key=lambda item: item[0])
    keys = "".join(literal_char(ch) for _, ch, _ in pairs)
    classes = "".join("\\u%04X" % cls for _, _, cls in pairs)
    return "\n".join([
        "    // Canonical combining class (ccc) flat table generated from the Unicode",
        "    // %s Character Database. _bm25_ccc_keys is sorted by codepoint and" % version,
        "    // _bm25_ccc_classes stores one class codepoint per key at the same index.",
        "    // Regenerate with tools/unicode_tables.py when the declared Unicode",
        "    // version changes. Unknown future marks fall back to class 230.",
        '    set _bm25_ccc_keys to "%s"' % keys,
        '    set _bm25_ccc_classes to "%s"' % classes,
        "",
    ])


def decomp_block(version):
    entries = []
    for cp in range(0x110000):
        if HANGUL_BASE <= cp <= HANGUL_END:
            continue
        ch = chr(cp)
        nfd = unicodedata.normalize("NFD", ch)
        if nfd != ch:
            entries.append((cp, ch, nfd))
    entries.sort(key=lambda item: item[0])
    width = max(len(nfd) for _, _, nfd in entries)
    keys = "".join(literal_char(ch) for _, ch, _ in entries)
    values = "".join(
        "".join(literal_char(c) for c in (nfd + "\x00" * (width - len(nfd))))
        for _, _, nfd in entries
    )
    return "\n".join([
        "    // Full canonical decomposition table (NFD) generated from Unicode",
        "    // %s Character Database. Keys are sorted by codepoint and values are" % version,
        "    // fixed-width slots (width %d) padded with U+0000. Hangul syllables are" % width,
        "    // excluded because decomposition/composition is algorithmic. Decomposing before",
        "    // reordering makes canonically equivalent tokens (for example precomposed",
        "    // e-acute plus dot-below and e-dot-below plus acute) converge to one",
        "    // normalized form.",
        "    constant BM25_DECOMP_SLOT_WIDTH to %d" % width,
        '    set _bm25_decomp_keys to "%s"' % keys,
        '    set _bm25_decomp_values to "%s"' % values,
        "",
    ])


def composition_block(version):
    pairs = []
    for cp in range(0x110000):
        if HANGUL_BASE <= cp <= HANGUL_END:
            continue
        ch = chr(cp)
        mapping = unicodedata.decomposition(ch)
        if not mapping or mapping.startswith("<"):
            continue
        parts = mapping.split()
        if len(parts) != 2:
            continue
        base = chr(int(parts[0], 16))
        mark = chr(int(parts[1], 16))
        if unicodedata.normalize("NFC", base + mark) == ch:
            pairs.append((base, mark, ch))
    pairs.sort(key=lambda item: (ord(item[0]), ord(item[1])))
    keys = "".join(literal_char(base) + literal_char(mark) for base, mark, _ in pairs)
    values = "".join(literal_char(ch) for _, _, ch in pairs)
    return "\n".join([
        "    // Canonical composition pair table generated from Unicode %s." % version,
        "    // Keys are sorted fixed-width (base, mark) pairs; values are the single",
        "    // precomposed code point for each pair. Hangul is composed algorithmically.",
        "    constant BM25_COMPOSE_PAIR_WIDTH to 2",
        '    set _bm25_comp_keys to "%s"' % keys,
        '    set _bm25_comp_values to "%s"' % values,
        "",
    ])


def compat_block(version):
    entries = []
    for cp in range(0x110000):
        if HANGUL_BASE <= cp <= HANGUL_END:
            continue
        ch = chr(cp)
        nfkd = unicodedata.normalize("NFKD", ch)
        nfd = unicodedata.normalize("NFD", ch)
        if nfkd != nfd:
            entries.append((cp, ch, nfkd))
    entries.sort(key=lambda item: item[0])
    width = max(len(nfkd) for _, _, nfkd in entries) if entries else 1
    keys = "".join(literal_char(ch) for _, ch, _ in entries)
    values = "".join(
        "".join(literal_char(c) for c in (nfkd + "\x00" * (width - len(nfkd))))
        for _, _, nfkd in entries
    )
    return "\n".join([
        "    // Full compatibility decomposition table (NFKD compatibility forms)",
        "    // generated from Unicode",
        "    // %s Character Database. Keys are sorted by codepoint and values are" % version,
        "    // fixed-width slots (width %d) padded with U+0000. Entries are only" % width,
        "    // codepoints whose NFKD differs from their canonical NFD form; canonical",
        "    // decomposition/composition is handled by the NFD tables below. Combining",
        "    // this fold with canonical compose yields full NFKC equivalence,",
        "    // including mathematical alphanumerics, circled/superscript digits,",
        "    // halfwidth Katakana, Arabic presentation forms, Roman numerals, NBSP,",
        "    // and all compatibility ligatures.",
        "    // Codepoints whose compatibility expansion yields more than one code",
        "    // point. Normalization budgeting checks this bounded class once per raw",
        "    // token to charge the true 18-codepoint NFKD expansion ceiling only when",
        "    // a compatibility expansion can actually occur.",
        '    constant BM25_COMPAT_EXPANSION_PATTERN to "%s"' % compat_expansion_pattern(),
        "    // Codepoints whose compatibility expansion can introduce canonical",
        "    // decomposition, mark sorting, Hangul jamo, or Indic composition work.",
        "    // Mixed tokens containing these codepoints charge canonical work against",
        "    // the expanded length rather than the raw code point count.",
        '    constant BM25_COMPAT_CANONICAL_PATTERN to "%s"' % compat_canonical_pattern(),
        "",
        "    constant BM25_COMPAT_SLOT_WIDTH to %d" % width,
        '    set _bm25_compat_keys to "%s"' % keys,
        '    set _bm25_compat_values to "%s"' % values,
        "",
    ])


def special_pattern():
    parts = []
    for start, end in ranges_of(decomposable_codepoints()):
        if start == end:
            parts.append(chr(start))
        elif end == start + 1:
            parts.append(chr(start) + chr(end))
        else:
            parts.append(chr(start) + "-" + chr(end))
    indic = "".join(chr(cp) for cp in INDIC_VOWELS)
    pattern = "[" + "".join(parts) + "\\pM\u1100-\u11FF" + indic + "]"
    return pattern.replace("\\", "\\\\").replace('"', '\\"')


def compat_expansion_pattern():
    # Codepoints whose NFKD compatibility expansion is longer than one code
    # point, emitted as a compact regex character-class range pattern.
    codepoints = []
    for cp in range(0x110000):
        if HANGUL_BASE <= cp <= HANGUL_END:
            continue
        ch = chr(cp)
        nfkd = unicodedata.normalize("NFKD", ch)
        nfd = unicodedata.normalize("NFD", ch)
        if nfkd != nfd and len(nfkd) > 1:
            codepoints.append(cp)

    def enc_cp(cp):
        ch = chr(cp)
        if ch == "\\":
            return "\\\\\\\\"
        if ch == '"':
            return '\\"'
        if ch in "]^[-":
            return "\\\\" + ch
        if cp < 0x20 or cp == 0x7F:
            return "\\u%04X" % cp
        return ch

    parts = []
    for start, end in ranges_of(codepoints):
        if start == end:
            parts.append(enc_cp(start))
        else:
            parts.append(enc_cp(start) + "-" + enc_cp(end))
    return "[" + "".join(parts) + "]"


def compat_canonical_pattern():
    # Compatibility-expandable codepoints whose NFKD output itself triggers
    # canonical decomposition/mark/Hangul/Indic handling in _bm25_canonical_compose.
    def is_special(ch):
        cp = ord(ch)
        return (
            unicodedata.normalize("NFD", ch) != ch
            or unicodedata.category(ch).startswith("M")
            or 0x1100 <= cp <= 0x11FF
            or cp in INDIC_VOWELS
        )

    codepoints = []
    for cp in range(0x110000):
        if HANGUL_BASE <= cp <= HANGUL_END:
            continue
        ch = chr(cp)
        nfkd = unicodedata.normalize("NFKD", ch)
        nfd = unicodedata.normalize("NFD", ch)
        if nfkd != nfd and len(nfkd) > 1 and any(is_special(c) for c in nfkd):
            codepoints.append(cp)

    def enc_cp(cp):
        ch = chr(cp)
        if ch == "\\":
            return "\\\\\\\\"
        if ch == '"':
            return '\\"'
        if ch in "]^[-":
            return "\\\\" + ch
        if cp < 0x20 or cp == 0x7F:
            return "\\u%04X" % cp
        return ch

    parts = []
    for start, end in ranges_of(codepoints):
        if start == end:
            parts.append(enc_cp(start))
        else:
            parts.append(enc_cp(start) + "-" + enc_cp(end))
    return "[" + "".join(parts) + "]"


def main():
    path = Path(sys.argv[1] if len(sys.argv) > 1 else "src/ai_bm25_rank.rb")
    source = path.read_text()
    version = unicodedata.unidata_version

    start = source.index("    // Canonical combining class (ccc) flat table generated")
    end = source.index("    // Full canonical decomposition table (NFD) generated", start)
    source = source[:start] + ccc_block(version) + "\n" + source[end:]

    start = source.index("    // Full canonical decomposition table (NFD) generated")
    end = source.index("    // Canonical composition pair table generated", start)
    source = source[:start] + decomp_block(version) + "\n" + source[end:]

    start = source.index("    // Canonical composition pair table generated")
    end = source.index("    // Full compatibility decomposition table (NFKD compatibility forms)", start)
    source = source[:start] + composition_block(version) + "\n" + source[end:]

    start = source.index("    // Full compatibility decomposition table (NFKD compatibility forms)")
    end = source.index("    set _bm25_char_codepoint to to(ch)", start)
    source = source[:start] + compat_block(version) + "\n" + source[end:]

    pattern_marker = '    constant BM25_CANONICAL_SPECIAL_PATTERN to "'
    start = source.index(pattern_marker)
    end = source.index('"\n', start + len(pattern_marker))
    source = source[:start] + pattern_marker + special_pattern() + source[end:]

    source = source.replace(
        'constant BM25_UNICODE_VERSION to "16.0.0"',
        'constant BM25_UNICODE_VERSION to "%s"' % version,
        1,
    )
    path.write_text(source)


if __name__ == "__main__":
    main()
