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

## Status

- No `[BLOCKED_BY_CORE]` items.
