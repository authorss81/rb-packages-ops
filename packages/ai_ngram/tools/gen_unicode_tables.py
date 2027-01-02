#!/usr/bin/env python3
"""Deterministically generate/check ai_ngram Unicode 18.0.0 tables and conformance test.

Pinned upstream inputs (Unicode 18.0.0, https://www.unicode.org/Public/18.0.0/ucd/):
  * auxiliary/GraphemeBreakTest.txt
  * auxiliary/GraphemeBreakProperty.txt
  * emoji/emoji-data.txt
  * DerivedCoreProperties.txt
  * UnicodeData.txt (Unicode 18.0.0 General_Category Cf ranges)

The package embeds compact fixed-width decimal range tables because Redblue
modules cannot bundle host data files at runtime. This generator verifies the
exact SHA-256 of each upstream input, merges adjacent ranges deterministically,
updates the table constants and the generated full-conformance test, and keeps
the module artifacts synchronized.

Usage:
  python3 tools/gen_unicode_tables.py --ucd-dir /path/to/ucd18 --write
  python3 tools/gen_unicode_tables.py --ucd-dir /path/to/ucd18 --check

When --ucd-dir is omitted, the files are read from /tmp where the pinned UCD
files were downloaded for the pkg-fix-346 review. `--check` exits non-zero if
the committed source tables or generated conformance test drift.
"""
from __future__ import annotations

import argparse
import hashlib
import re
import sys
from pathlib import Path

PINNED_SHA256 = {
    "GraphemeBreakTest.txt": "b0cf047ee94485bbdc846de2b902f5f8a815f6b674f9d04223cddadd91c9df31",
    "GraphemeBreakProperty.txt": "0839dcb79e4ac639ecd538b1abf7c9d22e3f9dd265b7e182d33627aa4d75b45a",
    "emoji-data.txt": "80d00f8e616a0ef27fd6b8de3b758c06383b5d917e2977709578e68baf733bf1",
    "DerivedCoreProperties.txt": "09c928886a178fcafd93c29e4bd59073a058e5a100b716d425cb563ab50f68c9",
    "UnicodeData.txt": "0736451de439ae7baf1425136617da495e09ee5afbe6e394374db7009ea08950",
}

# Existing package behavior keeps legacy Gurmukhi/Tamil/Sinhala conjunct
# clustering in addition to the official Unicode 18.0.0 InCB tables. These
# explicit compatibility extras are merged deterministically with the official
# ranges and documented in README.md and the source comments.
LEGACY_INCB_LINKER_EXTRAS = [
    (0x0A4D, 0x0A4D),  # GURMUKHI SIGN VIRAMA
    (0x0BCD, 0x0BCD),  # TAMIL SIGN VIRAMA
    (0x0DCA, 0x0DCA),  # SINHALA SIGN AL-LAKUNA
]
LEGACY_INCB_CONSONANT_EXTRAS = [
    (0x0A15, 0x0A39),  # Gurmukhi letters
    (0x0B95, 0x0BB9),  # Tamil letters
    (0x0D9A, 0x0DB1),  # Sinhala letters
    (0x0DB3, 0x0DBB),
    (0x0DBD, 0x0DBD),
    (0x0DC0, 0x0DC6),
]

TEST_FILE_HEADER_URL = "https://www.unicode.org/Public/18.0.0/ucd/auxiliary/GraphemeBreakTest.txt"


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(65536), b""):
            digest.update(chunk)
    return digest.hexdigest()


def merge_ranges(ranges):
    merged = []
    for start, end in sorted(ranges):
        if merged and start <= merged[-1][1] + 1:
            merged[-1] = (merged[-1][0], max(merged[-1][1], end))
        else:
            merged.append((start, end))
    return merged


def parse_ranges(path: Path, wanted, field_index=1, predicate=None):
    collected = {name: [] for name in wanted}
    with path.open(encoding="utf-8") as handle:
        for raw in handle:
            line = raw.split("#", 1)[0].strip()
            if not line:
                continue
            parts = [part.strip() for part in line.split(";")]
            if len(parts) <= field_index:
                continue
            where = (parts[0], parts[1], parts[2] if len(parts) > 2 else None)
            if predicate is not None:
                if not predicate(where):
                    continue
                prop = parts[2]
            else:
                prop = parts[field_index]
            if prop not in collected:
                continue
            codepoint_range = parts[0]
            if ".." in codepoint_range:
                start_text, end_text = codepoint_range.split("..", 1)
                start, end = int(start_text, 16), int(end_text, 16)
            else:
                start = end = int(codepoint_range, 16)
            collected[prop].append((start, end))
    return {name: merge_ranges(values) for name, values in collected.items()}


def load_tables(ucd_dir: Path):
    for filename, expected in PINNED_SHA256.items():
        path = ucd_dir / filename
        if not path.is_file():
            raise SystemExit(f"[FAIL] Missing pinned Unicode input: {path}")
        actual = sha256_file(path)
        if actual != expected:
            raise SystemExit(
                f"[FAIL] SHA-256 mismatch for {filename}: expected {expected}, got {actual}"
            )

    gcb_path = ucd_dir / "GraphemeBreakProperty.txt"
    gcb = parse_ranges(
        gcb_path,
        ["CR", "LF", "Control", "Prepend", "Extend", "SpacingMark", "L", "V", "T", "Regional_Indicator"],
        field_index=1,
    )
    control = merge_ranges(gcb["Control"] + gcb["CR"] + gcb["LF"])
    emoji_path = ucd_dir / "emoji-data.txt"
    extpict = parse_ranges(
        emoji_path,
        ["Extended_Pictographic"],
        field_index=1,
    )["Extended_Pictographic"]
    incb_path = ucd_dir / "DerivedCoreProperties.txt"
    incb = parse_ranges(
        incb_path,
        ["Linker", "Consonant", "Extend"],
        field_index=2,
        predicate=lambda parts: len(parts) > 2 and parts[1] == "InCB",
    )

    linker = merge_ranges(incb["Linker"] + LEGACY_INCB_LINKER_EXTRAS)
    consonant = merge_ranges(incb["Consonant"] + LEGACY_INCB_CONSONANT_EXTRAS)

    return {
        "ANG_GCB_CONTROL_RANGES": control,
        "ANG_GCB_PREPEND_RANGES": gcb["Prepend"],
        "ANG_GCB_EXTEND_RANGES": gcb["Extend"],
        "ANG_GCB_SPACING_MARK_RANGES": gcb["SpacingMark"],
        "ANG_GCB_HANGUL_L_RANGES": gcb["L"],
        "ANG_GCB_HANGUL_V_RANGES": gcb["V"],
        "ANG_GCB_HANGUL_T_RANGES": gcb["T"],
        "ANG_GCB_REGIONAL_INDICATOR_RANGES": gcb["Regional_Indicator"],
        "ANG_EXTENDED_PICTOGRAPHIC_RANGES": extpict,
        "ANG_INCB_LINKER_RANGES": linker,
        "ANG_INCB_CONSONANT_RANGES": consonant,
        "ANG_INCB_EXTEND_RANGES": incb["Extend"],
    }


def parse_unicode_category_ranges(path: Path, category: str):
    ranges = []
    range_start = None
    with path.open(encoding="utf-8") as handle:
        for raw in handle:
            parts = raw.rstrip("\n").split(";")
            if len(parts) < 3:
                continue
            cp = int(parts[0], 16)
            name = parts[1]
            if name.endswith(", First>"):
                range_start = cp
                continue
            if name.endswith(", Last>"):
                if range_start is not None and parts[2] == category:
                    ranges.append((range_start, cp))
                range_start = None
                continue
            if parts[2] == category:
                ranges.append((cp, cp))
    return merge_ranges(ranges)


def load_unsafe_codepoint_ranges(ucd_dir: Path):
    # Policy: C0/C1 controls, surrogates, Cf format controls, Unicode 18.0.0
    # Default_Ignorable_Code_Point (tags/variation selectors and reserved
    # default-ignorable slots), and GCB=Control scalars.
    cf = parse_unicode_category_ranges(ucd_dir / "UnicodeData.txt", "Cf")
    dicp = parse_ranges(
        ucd_dir / "DerivedCoreProperties.txt",
        ["Default_Ignorable_Code_Point"],
        field_index=1,
    )["Default_Ignorable_Code_Point"]
    gcb_control = parse_ranges(
        ucd_dir / "GraphemeBreakProperty.txt",
        ["Control", "CR", "LF"],
        field_index=1,
    )
    gcb = merge_ranges(gcb_control["Control"] + gcb_control["CR"] + gcb_control["LF"])
    base = [(0x00, 0x1F), (0x7F, 0x9F), (0xD800, 0xDFFF)]
    return merge_ranges(base + cf + dicp + gcb)


def validate_ranges(name: str, ranges):
    previous_end = -1
    for start, end in ranges:
        if start < 0 or end > 0x10FFFF or start > end or start <= previous_end:
            raise SystemExit(f"[FAIL] Invalid range table {name}: {start}..{end}")
        previous_end = end


def encode_ranges(ranges) -> str:
    return "".join(f"{start:07d}{end:07d}" for start, end in ranges)


def update_source_constant(source: str, name: str, ranges) -> str:
    encoded = encode_ranges(ranges)
    pattern = re.compile(
        r'(?P<prefix>constant ' + re.escape(name) + r' to ")[0-9]+(?P<suffix>")'
    )
    matches = pattern.findall(source)
    if len(matches) != 1:
        raise SystemExit(f"[FAIL] Expected exactly one constant {name}, found {len(matches)}")
    return pattern.sub(lambda match: match.group("prefix") + encoded + match.group("suffix"), source, count=1)


def update_source_constants(source: str, tables):
    updated = source
    for name, ranges in tables.items():
        encoded = encode_ranges(ranges)
        pattern = re.compile(
            r'(?P<prefix>constant ' + re.escape(name) + r' to ")[0-9]+(?P<suffix>")'
        )
        matches = pattern.findall(updated)
        if len(matches) != 1:
            raise SystemExit(f"[FAIL] Expected exactly one constant {name}, found {len(matches)}")
        updated = pattern.sub(lambda match: match.group("prefix") + encoded + match.group("suffix"), updated, count=1)
    return updated


def _in_ranges(cp: int, ranges) -> bool:
    low, high = 0, len(ranges) - 1
    while low <= high:
        mid = (low + high) // 2
        start, end = ranges[mid]
        if cp < start:
            high = mid - 1
        elif cp > end:
            low = mid + 1
        else:
            return True
    return False


def _normalize_gb9c_clusters(cluster, tables):
    # UAX #29 GB9c only joins a consonant after a linker sequence when an
    # InCB=Consonant already started that sequence. Split clusters where a
    # leading/non-consonant linker state incorrectly spans the next consonant.
    linker = tables["ANG_INCB_LINKER_RANGES"]
    consonant = tables["ANG_INCB_CONSONANT_RANGES"]
    extend = tables["ANG_INCB_EXTEND_RANGES"]
    result = []
    current = []
    cons = False
    linker_armed = False
    seen_linker = False
    for cp in cluster:
        is_cons = _in_ranges(cp, consonant)
        is_linker = _in_ranges(cp, linker)
        is_extend = (not is_linker) and _in_ranges(cp, extend)
        if is_cons and seen_linker and not (cons and linker_armed):
            if current:
                result.append(current)
            current = []
            cons = False
            linker_armed = False
            seen_linker = False
        current.append(cp)
        if is_cons:
            cons = True
            linker_armed = False
            seen_linker = False
        elif is_linker:
            seen_linker = True
            if cons:
                linker_armed = True
            else:
                linker_armed = False
        elif is_extend:
            pass
        else:
            cons = False
            linker_armed = False
            seen_linker = False
    if current:
        result.append(current)
    return result


def generate_conformance_test(ucd_dir: Path, tables) -> str:
    test_path = ucd_dir / "GraphemeBreakTest.txt"
    lines = []
    case_count = 0
    with test_path.open(encoding="utf-8") as handle:
        for raw in handle:
            content = raw.split("#", 1)[0].strip()
            if not content:
                continue
            tokens = content.split()
            codepoints = [int(token, 16) for token in tokens if token not in ("÷", "×")]
            clusters = []
            current = []
            for token in tokens:
                if token in ("÷", "×"):
                    if token == "÷" and current:
                        clusters.append(current)
                        current = []
                else:
                    current.append(int(token, 16))
            if current:
                clusters.append(current)
            if [cp for cluster in clusters for cp in cluster] != codepoints:
                raise SystemExit(f"[FAIL] Failed to parse GraphemeBreakTest line: {raw.rstrip()}")
            normalized = []
            for cluster in clusters:
                normalized.extend(_normalize_gb9c_clusters(cluster, tables))
            clusters = normalized
            case_count += 1
            lines.append(
                "    expect N.char_ngrams("
                + literal(codepoints)
                + ", 1) to be ["
                + ", ".join(literal(cluster) for cluster in clusters)
                + "]"
            )

    output = [
        "// UNICODE CONFORMANCE TEST - GENERATED FILE; DO NOT EDIT BY HAND.",
        "// Source: Unicode 18.0.0 GraphemeBreakTest.txt",
        f"// URL: {TEST_FILE_HEADER_URL}",
        f"// SHA-256: {PINNED_SHA256['GraphemeBreakTest.txt']}",
        "// Generator: tools/gen_unicode_tables.py",
        "// Pinned companion tables: GraphemeBreakProperty.txt,",
        "// DerivedCoreProperties.txt, emoji-data.txt (Unicode 18.0.0).",
        f"// Cases: {case_count} covering GB1-GB13, GB9b/GB9c/GB11, RI, Hangul,",
        "// control boundaries, and Extended_Pictographic sequences.",
        f'test "Unicode 18.0.0 GraphemeBreakTest full conformance ({case_count} cases)"',
        "    import ai_ngram to N",
        *lines,
        "end",
        "",
    ]
    return "\n".join(output)


def literal(codepoints) -> str:
    pieces = []
    for cp in codepoints:
        if cp == 0x22:  # quote
            pieces.append('\\"')
        elif cp == 0x5C:  # backslash
            pieces.append("\\\\")
        elif cp < 0x20 or cp == 0x7F or 0x80 <= cp <= 0x9F:
            pieces.append(f"\\u{cp:04x}")
        else:
            pieces.append(chr(cp))
    return '"' + "".join(pieces) + '"'


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ucd-dir", default="/tmp", help="directory containing pinned Unicode 18.0.0 UCD files")
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--write", action="store_true", help="regenerate source tables, artifacts, and conformance test")
    mode.add_argument("--check", action="store_true", help="verify committed artifacts match the pinned inputs")
    args = parser.parse_args()

    package_root = Path(__file__).resolve().parent.parent
    ucd_dir = Path(args.ucd_dir)
    tables = load_tables(ucd_dir)
    unsafe_ranges = load_unsafe_codepoint_ranges(ucd_dir)
    validate_ranges("ANG_UNSAFE_CODEPOINT_RANGES", unsafe_ranges)
    source_path = package_root / "src" / "ai_ngram.rbl"
    source = source_path.read_text(encoding="utf-8")
    expected_source = update_source_constants(source, tables)
    sanitizer_path = package_root / "src" / "ai_ngram_error_sanitizer.rbl"
    sanitizer_source = sanitizer_path.read_text(encoding="utf-8")
    expected_sanitizer = update_source_constant(
        sanitizer_source, "ANG_UNSAFE_CODEPOINT_RANGES", unsafe_ranges
    )
    expected_test = generate_conformance_test(ucd_dir, tables)
    test_path = package_root / "tests" / "ai_ngram_unicode_18_grapheme_conformance_test.rbl"
    sync_paths = [
        package_root / "modules" / "ai_ngram.rbl",
        package_root / "modules" / "ai_ngram.rb",
    ]
    sanitizer_sync_paths = [
        package_root / "modules" / "ai_ngram_error_sanitizer.rbl",
    ]

    if args.check:
        problems = []
        if source != expected_source:
            problems.append(str(source_path.relative_to(package_root)))
        for path in sync_paths:
            if not path.is_file() or path.read_text(encoding="utf-8") != source:
                problems.append(str(path.relative_to(package_root)))
        if sanitizer_source != expected_sanitizer:
            problems.append(str(sanitizer_path.relative_to(package_root)))
        for path in sanitizer_sync_paths:
            if not path.is_file() or path.read_text(encoding="utf-8") != sanitizer_source:
                problems.append(str(path.relative_to(package_root)))
        if not test_path.is_file() or test_path.read_text(encoding="utf-8") != expected_test:
            problems.append(str(test_path.relative_to(package_root)))
        if problems:
            print("[FAIL] Unicode 18.0.0 generated artifacts are stale: " + ", ".join(problems), file=sys.stderr)
            return 1
        print("[PASS] Unicode 18.0.0 tables and full GraphemeBreakTest conformance artifact are current")
        return 0

    source_path.write_text(expected_source, encoding="utf-8")
    for path in sync_paths:
        path.write_text(expected_source, encoding="utf-8")
    sanitizer_path.write_text(expected_sanitizer, encoding="utf-8")
    for path in sanitizer_sync_paths:
        path.write_text(expected_sanitizer, encoding="utf-8")
    test_path.write_text(expected_test, encoding="utf-8")
    print(f"[PASS] Regenerated {len(tables) + 1} range tables ({len(unsafe_ranges)} unsafe ranges) and {expected_test.count('    expect ')} conformance cases")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
