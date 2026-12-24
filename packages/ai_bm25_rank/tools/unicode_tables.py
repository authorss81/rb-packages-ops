#!/usr/bin/env python3
"""Regenerate ai_bm25_rank Unicode canonical tables from unicodedata.

Usage: python3 tools/unicode_tables.py [src/ai_bm25_rank.rb]

The package declares BM25_UNICODE_VERSION in src/ai_bm25_rank.rb. Run this
script with a Python whose unicodedata matches that version to refresh the
canonical combining-class table, full NFD decomposition table, and the
single-probe canonical fast-path pattern.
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


def main():
    path = Path(sys.argv[1] if len(sys.argv) > 1 else "src/ai_bm25_rank.rb")
    source = path.read_text()
    version = unicodedata.unidata_version

    start = source.index("    // Canonical combining class (ccc) flat table generated")
    end = source.index("    // Full canonical decomposition table (NFD) generated", start)
    source = source[:start] + ccc_block(version) + "\n" + source[end:]

    start = source.index("    // Full canonical decomposition table (NFD) generated")
    end = source.index("    set _bm25_mark_class to to(ch)", start)
    source = source[:start] + decomp_block(version) + "\n" + source[end:]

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
