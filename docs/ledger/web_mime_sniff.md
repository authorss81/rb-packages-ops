# web_mime_sniff

## Slice 3 hardening (pkg-web-177)

- Inspected existing `src/web_mime_sniff.rbl` + mirrored `src/web_mime_sniff.rb` and all existing tests.
- Preserved all existing working code and tests (no deletions).
- Existing edge-case/error handling retained: NUL/C0/DEL/C1/Unicode line-separator rejection, URL authority/path-parameter stripping, quoted-parameter semicolon handling, structured suffix fallback (+json/+xml/+yaml/+toml/+zip), wildcard/malformed media-type rejection, deterministic bounded stress/fuzz coverage.
- Hardened two remaining ambiguity classes:
  - Opaque/non-hierarchical URI schemes (`data:`, `javascript:`, `vbscript:`, `mailto:`, `tel:`, `urn:`, `news:`, `sms:`, `cid:`, `mid:`, `blob:`, `about:`, `chrome:`, `magnet:`, `kerberos:`, plus authority schemes missing `//` such as `http:`, `https:`, `ftp:`, `ws:`, `wss:`, `file:`, `git:`, `ssh:`, `sftp:`) now fail closed in both extension and path helpers even when the opaque payload ends in a registered extension. Single-letter Windows drives, hierarchical URLs, protocol-relative URLs, and ordinary colon-bearing filenames are unaffected.
  - Matrix parameters attached to an extensionless name are no longer promoted to an extension (`html;v=1`, `json;v=1.txt` return `nothing`), while parameters after a real filename extension remain transparent (`report.pdf;v=1`, `file.txt;a.b=1`).
- Added `tests/web_mime_sniff_slice3_schemes_params_test.rbl` covering opaque schemes, smuggling attempts through whitespace/query/fragment, Windows/hierarchical regressions, and extensionless matrix-parameter boundaries.
- Added edge-control hardening: C0 controls are checked before whitespace trimming, so CR, LF, CRLF, vertical tab, form feed, NUL, and DEL can no longer hide at the leading or trailing edge of an extension, path, or media type. Ordinary surrounding space, non-breaking space, and horizontal tab still trim; interior horizontal tab remains valid only as RFC 9110 optional whitespace in media types.
- Added `tests/web_mime_sniff_slice3_trim_injection_test.rbl` covering edge line-break/header-injection shapes, CRLF smuggling, preserved whitespace trimming, and interior-control regressions.
- Updated the two legacy edge expectations that previously accepted a trailing LF in extension/media lookups so they now fail closed with the rest of the C0 edge rules.
- Added final edge hardening for malformed authority markers: values whose `://` prefix is empty or not an RFC 3986 scheme token (for example `://host/file.txt`, `1http://host/file.txt`, `a_b://host/file.txt`) now fail closed in both extension and path helpers. Valid hierarchical schemes (`http://`, `git+ssh://`, `file:///`) and Windows drive paths are unchanged.
- Matrix/path parameters may now carry ordinary whitespace before the semicolon (`file.txt ;v=1`), which is trimmed after parameter stripping. Interior tabs and other controls still fail closed.
- Added `tests/web_mime_sniff_slice3_final_hardening_test.rbl` covering malformed authority markers, spaced matrix parameters, vendor media subtype tokens, and structured suffix casing across all four public helpers.
- Verified: `rb test` on all package test files via `ops-core/verify.sh web_mime_sniff .` → PASS (13 test files, 111 tests, 0 failed).

## Slice 4 review hardening (pkg-web-177)

- Replaced the ambiguous first-semicolon path-parameter heuristic with right-to-left trailing suffix stripping. POSIX filenames containing semicolons (`report;final.pdf`, `a;b;c.html`, `;.html`) are preserved; trailing `;param=value` and established-extension suffixes still strip, and extensionless names are not promoted.
- Added a hard 4 KiB (4096-byte UTF-8) fail-closed input cap to extension, path, and media-type normalization, with exact-boundary tests.
- Hoisted control characters and allowlists into prefixed module constants; expanded rejected controls to bidi and invisible format characters.
- Introduced `is_registered_mime` (registry-validated) and `is_safe_to_inline` (allowlisted inert inline media types), keeping `is_text_mime` as the textual classifier for existing callers.
- Converted hierarchical scheme handling to an allowlist and added rejection of percent-encoded schemes/delimiters.
- Replaced quadratic char-array header splitting with an O(n) slice scan.
- Deleted the stale `.rb` source and test mirrors; replaced no-oracle fuzz and oversized-success tests with canonical round-trip and cap assertions.
- Documented ambiguous extensions (`ts`, `r`, `map`, `db`, `sig`), ASCII-only case folding/fullwidth behavior, and canonical duplicate-row ordering in README.
- Added `tests/web_mime_sniff_slice4_review_hardening_test.rbl`.

## Slice 3 resumed authority and media hardening (pkg-web-177)

- Ports are now bounded to 0-65535 (`65536`, `99999`, and six-digit ports fail closed) and IPv6 literals require valid hex groups, correct compression counts, a valid optional embedded IPv4 tail, and optional `%25` zone identifiers (`[zzzz]`, `[:::]`, `[1::2::3]`, five-digit groups, `999` octets, and empty zones are rejected).
- Authority validation rejects duplicate raw `@` credentials, raw brackets in userinfo, and the RFC 3986 forbidden characters `" < > { } | ^` and backtick.
- Fixed the Windows `\\?\` prefix slice off-by-one in query/fragment stripping so the device prefix is preserved exactly.
- Added `tests/web_mime_sniff_slice3_resume_hardening_test.rbl` with new edge/failure tests for all six public helpers: port bounds, IPv6 syntax, credential/authority characters, unterminated later media parameters, exact structured-suffix endings, quoted parameter registration, and codec-parameter inline safety.
- Verified: `ops-core/verify.sh web_mime_sniff target-repo` → PASS (18 test files).

## Slice 8 review fixes (pkg-web-177)

- Replaced quadratic one-character string rebuilding in `percent_decode_once`, `payload_has_encoded_path_delimiter`, and `strip_path_parameters` with bounded list/join and linear right-to-left parameter stripping.
- Fixed authority UTF-8 validation to combine literal and percent-decoded bytes in order, rejecting interleaved split sequences such as `https://host%C3a%A4/a/file.txt`.
- Extended nested percent-control rejection to query and fragment inputs (`%2500`, `%252500`, `%257f`) while keeping non-control nested escapes such as `%252f` inert.
- Unified leading-dot dotfile semantics between raw and percent-decoded extension paths, preserving hidden-file rejection in path helpers and percent-encoded separator rejection.
- Made unregistered `text/*+zip` classify as non-textual consistently with its `zip` extension fallback; added registered textual coverage for `application/x-hjson`, `application/x-plist`, `application/x-desktop`, `application/x-registry`, `application/x-pem-file`, and `application/pgp-signature`; removed the dead `percent_pair_is_forbidden` helper.
- Added `tests/web_mime_sniff_slice8_review_fixes_test.rbl` covering all fixes and near-cap adversarial inputs.
- Verified: `ops-core/verify.sh web_mime_sniff target-repo` → PASS (21 test files).

## Slice 10 review fixes and hardening (pkg-web-177 requeued)

- Restored the final reviewed source state after the interrupted attempt left a
  stale older copy in the working tree; all previously passing tests were
  preserved except pins explicitly updated for the hardening changes below.
- Implemented the exported `registered_media_types()` helper (previously
  exported but missing at runtime), returning the unique canonical-first
  registry media types.
- Connected `is_text_mime` to `WMS_TEXTUAL_MEDIA_TYPES` so registered textual
  formats such as `application/postscript`, `application/pgp-keys`,
  `application/x-abiword`, `application/vnd.apple.mpegurl`,
  `application/x-mpegurl`, `audio/x-mpegurl`, `image/x-xbitmap`, and
  `image/x-xpixmap` classify as text while remaining unsafe to inline.
- Separated URL delimiter semantics from local-filesystem semantics. Only URLs
  with an allowed authority scheme or `//` authority strip query/fragment and
  matrix parameters. Local names reject `?`/`#` (including Windows device UNC
  paths after the `\\?\` prefix) and ambiguous semicolon tails
  (`payload.txt;v=1`, `payload.txt#x=.php`, `payload.txt?x=.php`); safe local
  stem semicolons such as `report;final.pdf` remain valid.
- Tightened reg-name host grammar to reject parser-differential `;`, `=`, and
  `,` sub-delimiters while preserving documented valid hosts such as
  `(sub).example.com`; added vectors to
  `tests/web_mime_sniff_slice3_authority_hardening_test.rbl` and
  `tests/web_mime_sniff_slice6_authority_percent_test.rbl`.
- Removed synthetic structured-suffix fallback for unregistered media types.
  `extension_from_mime("application/evil+json")` and unregistered `+zip`/`+xml`/
  `+yaml`/`+toml` forms now return `nothing`, closing the
  `mime_from_extension(extension_from_mime(..))` laundering path into
  `application/json` and other allowlisted types. Registered structured rows
  keep their canonical round trips.
- Generated the Unicode control/format range table from Unicode 18.0.0 UCD
  sources, documented provenance in source, exported
  `unicode_control_table_version()`, deduplicated the media/extension control
  helpers behind shared `has_non_tab_control_character`, and added boundary
  provenance tests.
- Extended `tests/web_mime_sniff_slice10_review_fixes_test.rbl` with local/URL
  parser-differential vectors, authority sub-delimiter vectors, suffix
  laundering composition checks, and Unicode version/boundary checks. Updated
  existing pinned tests that expected local delimiter stripping or unregistered
  synthetic suffix extensions to the fail-closed behavior.
- Verified: `ops-core/verify.sh web_mime_sniff target-repo` → PASS (23 test
  files, exit 0).

## Status

- No `[BLOCKED_BY_CORE]` items.

## Slice 19 review fixes (pkg-web-177)

- Applied the NFKC/UTS46 compatibility-delimiter rejection table to raw and
  percent-decoded local and URL paths (excluding legal ASCII SP), so
  fullwidth/division-dot/slash/semicolon/equals punctuation cannot smuggle a
  different extension past a normalizing downstream parser.
- Centralized layered percent decoding through
  `percent_decode_valid_triplets`: nested control detection and opaque-URI
  payload delimiter detection now decode every valid `%HH` triplet per layer,
  catching split-triplet forms such as `%25%30%41` -> `%0A` and
  `%25%32%66` -> `%2f`.
- Fixed protocol-relative URL handling in `strip_url_authority` and
  `has_malformed_authority_marker` so a later `://` inside the URL path is
  treated as path text, while malformed scheme markers still fail closed.
- Centralized leading-`//` precedence in `is_protocol_relative_url` so all
  authority scanners agree that a later `://` inside the path is path text.
- Added `tests/web_mime_sniff_slice19_review_nfkc_split_protorel_test.rbl` and
  `tests/web_mime_sniff_slice20_layered_delimiter_hardening_test.rbl`.
- Verified: `ops-core/verify.sh web_mime_sniff .` -> PASS (33 test files, exit 0).
