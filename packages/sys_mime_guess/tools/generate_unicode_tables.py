#!/usr/bin/env python3
"""Regenerate the Unicode 16.0.0 policy tables in src/sys_mime_guess.rbl.

Single source of truth: Python's unicodedata database (Unicode 16.0.0).
The output tables are SMG_UNSAFE_RANGES (unsafe filename code points plus
delimiter/format confusables) and SMG_ASCII_FOLD_RANGES (any non-ASCII code
point whose NFKC normalization changes it or whose full casefold emits ASCII,
plus the U+A7F2-U+A7FA Latin modifier-letter block). Run with Python whose
unicodedata.unidata_version is 16.0.0; the script refuses other versions.
"""
import sys
import unicodedata

EXPECTED = "16.0.0"
if unicodedata.unidata_version != EXPECTED:
    sys.exit(f"need Unicode {EXPECTED} unicodedata, got {unicodedata.unidata_version}")

# Explicit policy ranges for delimiter/format confusables and default-ignorable
# fillers that are not in Unicode categories Cc/Cf/Co/Z*/noncharacter.
POLICY_CONFUSABLES = [
    (847, 847),          # U+034F CGJ (Mn)
    (894, 894),          # U+037E GREEK QUESTION MARK
    (4447, 4448),        # U+115F/U+1160 HANGUL FILLERS (Lo)
    (6068, 6069),        # U+17B4/U+17B5 KHMER INHERENT VOWELS (Mn)
    (6155, 6159),        # U+180B-U+180F Mongolian variation selectors/MVS
    (8228, 8230),        # U+2024-U+2026 dot leaders / ellipsis
    (8252, 8252),        # U+203C double exclamation mark
    (8260, 8260),        # U+2044 fraction slash
    (8263, 8265),        # U+2047-U+2049 question/exclamation confusables
    (8293, 8293),        # U+2065 unassigned default ignorable
    (8725, 8726),        # U+2215 division slash, U+2216 set minus
    (8758, 8758),        # U+2236 ratio (colon lookalike)
    (8943, 8943),        # U+22EF midline horizontal ellipsis
    (10741, 10741),      # U+29F5 reverse solidus operator
    (10744, 10745),      # U+29F8/U+29F9 big solidus / big reverse solidus
    (10868, 10868),      # U+2A74 double colon equal
    (12644, 12644),      # U+3164 HANGUL FILLER (Lo)
    (42889, 42889),      # U+A789 modifier letter colon
    (65024, 65039),      # U+FE00-U+FE0F variation selectors (Mn)
    (65040, 65067),      # U+FE50-U+FE6B small form variants
    (65072, 65072),      # U+FE30 vertical two dot leader
    (65105, 65106),      # U+FE51/U+FE52 small ideographic comma / full stop
    (65108, 65111),      # U+FE54-U+FE57 small punctuation confusables
    (65119, 65119),      # U+FE5F small number sign (NFKC -> #)
    (65128, 65128),      # U+FE68 small reverse solidus
    (65130, 65130),      # U+FE6A small percent sign
    (65281, 65281),      # U+FF01 fullwidth exclamation mark
    (65283, 65283),      # U+FF03 fullwidth number sign
    (65285, 65285),      # U+FF05 fullwidth percent sign
    (65294, 65295),      # U+FF0E fullwidth full stop, U+FF0F fullwidth solidus
    (65306, 65307),      # U+FF1A fullwidth colon, U+FF1B fullwidth semicolon
    (65311, 65311),      # U+FF1F fullwidth question mark
    (65323, 65323),      # U+FF2B fullwidth plus (not unsafe?) retained policy range
    (65340, 65340),      # U+FF3C fullwidth reverse solidus
    (65440, 65440),      # U+FFA0 halfwidth hangul filler
    (65520, 65535),      # U+FFF0-U+FFFF specials/noncharacters
    (917504, 917999),    # U+E0000-U+E01EF tags and variation selectors
]
# Remove U+FF2B from the policy set if it was only a mistaken carry-over; the
# historic policy table did not reject it. Keep explicit list aligned with the
# documented delimiter confusables.
POLICY_CONFUSABLES = [r for r in POLICY_CONFUSABLES if r != (65323, 65323)]


def compress(codepoints):
    out = []
    for cp in sorted(codepoints):
        if out and cp == out[-1][1] + 1:
            out[-1][1] = cp
        else:
            out.append([cp, cp])
    return out


def build_unsafe():
    unsafe = set()
    for cp in range(0x110000):
        cat = unicodedata.category(chr(cp))
        if cat in {"Cc", "Cf", "Cs", "Co", "Zl", "Zp"}:
            unsafe.add(cp)
        elif cat == "Zs" and cp != 0x20:
            unsafe.add(cp)
        if cp % 65536 >= 65534 or 0xFDD0 <= cp <= 0xFDEF:
            unsafe.add(cp)
    for lo, hi in POLICY_CONFUSABLES:
        unsafe.update(range(lo, hi + 1))
    return compress(unsafe)


def build_ascii_fold():
    fold = set()
    for cp in range(0x80, 0x110000):
        ch = chr(cp)
        if unicodedata.normalize("NFKC", ch) != ch:
            fold.add(cp)
            continue
        folded = ch.casefold()
        if folded != ch and any(ord(c) < 128 for c in folded):
            fold.add(cp)
    fold.update(range(0xA7F2, 0xA7FB))
    return compress(fold)


def emit(name, ranges):
    lines = [f"    constant {name} to ["]
    for i, (lo, hi) in enumerate(ranges):
        comma = "," if i + 1 < len(ranges) else ""
        lines.append(f"        [{lo}, {hi}]{comma}")
    lines.append("    ]")
    return "\n".join(lines)



def build_nfkc_ascii():
    """Complete NFKC-to-ASCII map: sequential single-char runs plus singles."""
    maps = {}
    for cp in range(0x80, 0x110000):
        ch = chr(cp)
        out = unicodedata.normalize("NFKC", ch)
        if out != ch and all(ord(c) < 128 for c in out):
            maps[cp] = out
    cps = sorted(maps)
    runs = []
    singles = []
    i = 0
    while i < len(cps):
        cp = cps[i]
        out = maps[cp]
        if len(out) == 1:
            delta = ord(out) - cp
            j = i + 1
            while (j < len(cps) and cps[j] == cps[j - 1] + 1
                   and len(maps[cps[j]]) == 1
                   and ord(maps[cps[j]]) - cps[j] == delta):
                j += 1
            if j - i >= 2:
                runs.append({"first": cp, "last": cps[j - 1], "delta": delta})
                i = j
                continue
        singles.append({"cp": cp, "out": out})
        i += 1
    return runs, singles

unsafe_ranges = build_unsafe()
fold_ranges = build_ascii_fold()
nfkc_runs, nfkc_maps = build_nfkc_ascii()

if "--json" in sys.argv:
    import json
    print(json.dumps({
        "unicode_version": EXPECTED,
        "unsafe_ranges": unsafe_ranges,
        "ascii_fold_ranges": fold_ranges,
        "nfkc_ascii_runs": nfkc_runs,
        "nfkc_ascii_maps": nfkc_maps,
    }))
else:
    print(f"// Unicode {EXPECTED} generated tables")
    print(emit("SMG_UNSAFE_RANGES", unsafe_ranges))
    print()
    print(emit("SMG_ASCII_FOLD_RANGES", fold_ranges))
    print()
    print("    constant SMG_NFKC_ASCII_RUNS to [")
    for i, r in enumerate(nfkc_runs):
        comma = "," if i + 1 < len(nfkc_runs) else ""
        print(f'        {{first: {r["first"]}, last: {r["last"]}, delta: {r["delta"]}}}{comma}')
    print("    ]")
    print()
    print("    constant SMG_NFKC_ASCII_MAPS to [")
    for i, m in enumerate(nfkc_maps):
        comma = "," if i + 1 < len(nfkc_maps) else ""
        out = m["out"].replace("\\", "\\\\").replace('"', '\\"')
        print(f'        {{cp: {m["cp"]}, out: "{out}"}}{comma}')
    print("    ]")
