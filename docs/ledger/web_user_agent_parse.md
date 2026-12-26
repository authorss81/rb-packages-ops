# web_user_agent_parse — Slice 2 Hardening Ledger

Package: `packages/web_user_agent_parse` (pkg-web-184)
Concept: `web_web_user_agent_parse`

Scope: Slice 2 hardening for edge cases, malformed inputs, RFC 9110-style
product-token compliance, and deterministic bounded stress. All existing public
APIs and all 47 original test assertions are preserved. The package remains
pure Redblue with no FFI, native shims, external processes, placeholders, or
TODOs.

## Canonical `.rbl` entry

- `src/web_user_agent_parse.rbl` is now the canonical package entry;
  `package.json` `main` and `rb.toml` `entry`/`main` point at it.
- `src/web_user_agent_parse.rb` remains as a byte-for-byte mirror so existing
  `.rb` callers keep working.
- `modules/web_user_agent_parse.rbl` resolves to the canonical source, and
  `modules/web_user_agent_parse.rb` is refreshed from the same source.
- The original `tests/web_user_agent_parse_test.rb` is untouched and mirrored
  byte-for-byte to `tests/web_user_agent_parse_test.rbl`.

## Source changes

`src/web_user_agent_parse.rb` (mirrored to `.rbl` and the modules copies):

- Added `WUA_MAX_SCAN` (16,384 characters) and `_wua_scan_raw`. Token matching,
  helper functions, and device-model extraction all use the bounded view, so a
  corrupted or maliciously oversized header cannot force an unbounded scan.
  The original text is still returned unchanged in `user_agent`, `ua`, `raw`,
  and `string`.
- `_wua_scan_raw` normalises HTAB, CR, LF, FF, and VT to a single space before
  capping. RFC 9110 optional whitespace includes HTAB, and normalising line
  breaks prevents a header value from being split across apparent lines while
  keeping the scan length aligned with the raw text.
- `_wua_version_after` now trims trailing `-` and `+` as well as `.` and `_`,
  so malformed versions such as `Chrome/120.0.0.0-` or `Firefox/121.0+` return
  the clean numeric prefix instead of a trailing separator.
- Added `_wua_cpu_arch`, which uses token boundaries instead of raw substring
  checks. Ordinary words such as `appcache`, `charm`, `alarm`, and `warm` no
  longer produce false `ppc`/`arm` results, while `armv7`, `aarch32`,
  `aarch64`, `arm64-v8a`, `x86_64`, `x86-64`, `i686`, `ia64`, `ppc64le`, and
  `PowerPC` still map to their documented architecture. The 32-bit `armv8l`
  ABI maps to `arm` instead of `arm64`, and `aarch64` variants such as
  `aarch64_be` map to `arm64`.
- Device-class classification now applies boundaries to `roku`, `switch`,
  `tab2`/`tab3`/`tab4`, `phone`, `mobi`, and `mobile`. False positives such as
  `karokuk` (TV), `switchboard` (console), `notab2` (tablet), and `microphone`
  (mobile) are gone, while real Roku prefixes, Nintendo Switch, and mobile
  tokens remain classified. `smartwatch`/`smart watch` were added to wearable
  detection.
- Android brand mapping was extended for modern model codes: Realme `RMX`,
  Xiaomi `M`/`20`/`21`/`22`/`23` numeric codes, Sony `XQ-`, Nokia `TA-`, LG
  `LM-`, Honor prefixes such as `DUK-`/`BVL-`/`ANY-`/`TNA-`/`BMH-`, Nothing
  `A063`, Samsung `GT-`/`SCH-`/`SGH-`/`SPH-`, Google Nexus, Amazon `KF`/`AFT`
  media devices, and common Huawei prefixes such as `ELS-`, `LYA-`, `VOG-`,
  `ANE-`, `MAR-`, `HMA-`, `CLT-`, `BLA-`, `EML-`, `LON-`, `MHA-`, `VTR-`,
  `FIG-`, `LLD-`, `STK-`, `JAT-`, `ELE-`, `POT-`, `PRA-`, `TEL-`, `JNY-`,
  `WAS-`, and `SNE-`.
- Tizen, webOS, KaiOS, Symbian, Windows Phone, and Windows Mobile user agents
  are classified as `mobile` even when they omit an explicit `Mobile` token,
  so phone traffic is not left as `unknown` or `desktop`.
- Added `_wua_is_version_like`, which rejects standalone dotted OS versions
  such as `8.1` or `10.0` when Windows Phone/Windows Mobile model extraction
  walks the semicolon fields. Numeric model names such as `1020` and marketing
  names such as `Lumia 950 XL Dual SIM` are still returned.
- Amazon Silk is no longer unconditionally treated as a tablet. When a Silk
  header also contains an explicit `Mobile`/`Phone` token it is classified as
  a phone, while Silk tablets without those tokens remain `tablet`. Fire Phone
  codes (`SD4930UR`/`fire phone`) map to brand Amazon and model `Fire Phone`,
  and the KF/AFT Kindle/Fire family continues to map to Amazon.
- Additional well-known crawlers are recognised: Yahoo! Slurp, SeznamBot,
  Qwantify, Exabot, APIs-Google, FeedFetcher-Google, GoogleOther, and
  FacebookBot, while the existing crawler-before-browser precedence is kept.
- No public function names, signatures, return shapes, documented valid-input
  results, or fail-soft Unknown contract were removed or changed.

## Tests

Existing suite (preserved unchanged):

- `tests/web_user_agent_parse_test.rb` — 47 tests.
- `tests/web_user_agent_parse_test.rbl` — byte-for-byte mirror, 47 tests.

New canonical `.rbl` suites:

- `tests/web_user_agent_parse_slice2_edge_cases_test.rbl` — 15 tests:
  mixed-case and HTAB/whitespace normalisation, ordinary-word false positives,
  token-bounded CPU architectures, trailing-version separators, modern Android
  model/brand matrix including Samsung/Huawei/Honor/Xiaomi/Amazon/Google
  codes, mobile Tizen/webOS/KaiOS/Symbian classification, additional crawler
  recognition, wearable/TV/console distinctions, every record alias,
  helper/parse agreement across 12 samples, Unicode and emoji, crawler/client
  precedence, engine inference with an unknown browser, and OS precedence.
- `tests/web_user_agent_parse_slice2_malformed_test.rbl` — 8 tests:
  junk values across every exported helper, empty/whitespace/control-only
  inputs, broken version and delimiter shapes, truncated comments, near-miss
  tokens, embedded NUL and CRLF bytes, record alias precedence and wrong nested
  shapes, and a control-byte helper-safety sweep.
- `tests/web_user_agent_parse_slice2_spec_compliance_test.rbl` — 8 tests:
  case-insensitive product tokens, version component splitting (including
  `16.0.18-g`), OS precedence (iOS/Android/Chrome OS/Windows Phone/BlackBerry/
  KaiOS/Tizen/webOS/Linux/macOS), engine families, device flags and aliases,
  crawler-over-browser precedence, nested record mirroring, and the complete
  Unknown contract.
- `tests/web_user_agent_parse_slice2_stress_test.rbl` — 6 tests:
  a 20-round mixed corpus sweep, long-input cap and raw preservation, repeated
  bot/Chrome/Gecko token floods, a 400-iteration deterministic LCG ASCII fuzz,
  500 repeated record-alias parses, and a locale-heavy Android comment plus a
  4,000-character version value.
- `tests/web_user_agent_parse_slice2_regression_test.rbl` — 6 tests:
  Windows Phone/Windows Mobile OS-version filtering (including the standalone
  `Windows Phone; 8.1` shape and numeric model preservation), Amazon Fire Phone
  versus Fire tablet versus Fire TV classification, desktop-mode iPadOS,
  Android tablets without a browser token, and client/email version flags.

Total: 137 tests across 7 files.

## Verification

Run from the operations root:

```sh
bash ops-core/verify.sh web_user_agent_parse target-repo
```

Result: exit 0, `[PASS] Package 'web_user_agent_parse' passed delta verification
(7 test file(s))`. `rb lint` passes for the canonical source, the `.rb` mirror,
the module copies, and every new test file. No `[BLOCKED_BY_CORE]` items were
encountered.

## Residual run (2026-12-10)

The gate already passed before this run, so every public API, source path, and
existing test was preserved. This pass adds two model-extraction fixes and one
new test suite.

`src/web_user_agent_parse.rbl` (mirrored byte-for-byte into
`src/web_user_agent_parse.rb` and `modules/web_user_agent_parse.rb`):

- Added `_wua_matching_paren`, a depth-counting scan that finds the `)` which
  closes the comment containing the `Android` token. Android and Windows Phone
  model extraction now use it instead of `text.index_of(..., ")")`, so nested
  parentheses in marketing names such as `moto g power (2021)` or
  `Lumia 950 (XL)` are no longer truncated at the inner `)`. Headers without
  nested parentheses and truncated comments without a closing `)` behave as
  before.
- Added `_wua_strip_vendor_prefix`, which removes a leading vendor word
  (`SAMSUNG `, `HUAWEI `, `Google `, `HTC `, and other common brands) from an
  Android model before it is reported. Brand detection still runs on the
  unmodified field, so `HTC One M8` still reports brand `HTC` while the model
  becomes `One M8`, and `SAMSUNG SM-A525F` reports `SM-A525F`. Vendor-only or
  prefix-less fields are unchanged.

`tests/web_user_agent_parse_slice2_residual_test.rbl` (7 tests) adds:

- Nested single and double parenthesised Android models with family/brand
  mirroring and helper agreement.
- Leading vendor-word stripping across sixteen families (Samsung, Google, HTC,
  Nokia, Huawei, Honor, Xiaomi, OPPO, vivo, Sony, LG, OnePlus, Realme, Lenovo,
  Amazon, Nexus) with brand/vendor preservation and nested-record agreement.
- Windows Phone nested-parenthesis model extraction.
- A reduced Android UA (`Android 10; K`) that must not invent a model or brand.
- iOS Chrome, Firefox, and Edge families retaining WebKit, iOS version, and
  device classification.
- Vendor-only and unbalanced-parenthesis inputs failing soft, including
  `nothing` and an empty model field.
- Helper/parse agreement across the hardened model corpus.

## Residual verification (2026-12-10)

- `bash ops-core/verify.sh web_user_agent_parse target-repo`: exit 0,
  `[PASS] Package 'web_user_agent_parse' passed delta verification (8 test
  file(s))`.
- `rb test` per file: 47 original `.rb`, 47 `.rbl` mirror, 15 edge cases,
  8 malformed, 8 spec compliance, 6 stress, 6 regression, and 7 residual tests
  all pass (144 total).
- `rb lint` on the canonical source and the residual test file: exit 0.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Additional hardening run (2026-12-10)

The gate already passed before this run; every existing API, source path, and
test was preserved. This pass adds three focused fixes and one new suite.

`src/web_user_agent_parse.rbl` (mirrored byte-for-byte into
`src/web_user_agent_parse.rb` and `modules/web_user_agent_parse.rb`):

- Windows Phone/Windows Mobile model extraction now filters semicolon fields
  that are an OS label (`OS`, `OS 7.5`, `OS/...`). A header such as
  `Windows Phone; OS 7.5; ARM; Touch; IEMobile/9.0` no longer reports
  `OS 7.5` as the device model; real models such as `Lumia 640 XL LTE` and
  numeric `1020` are unchanged.
- `_wua_version_after` now also skips a leading `+` separator, matching the
  existing `/`, `:`, `=`, `-`, and `_` handling. `Chrome/+120.0.1`,
  `Chrome/++120.0`, and the other leading separators return the clean numeric
  version, while a separator-only version still fails soft to `""`.
- Streaming/media devices now report their own brand/model instead of
  inheriting a nearby tablet family: Roku -> brand `Roku`, model `Roku`;
  CrKey/Chromecast -> brand `Google`, model `Chromecast`; AppleTV -> brand
  `Apple`, model `Apple TV`; Silk-based AFT Fire TV codes -> brand `Amazon`,
  model `Fire TV`. The Fire TV model branch requires Silk (or an explicit
  Fire TV token) so the existing bare Android `AFTMM` model result and the
  Fire tablet (`Kindle`), Fire Phone, and Android AFT model contract remain
  unchanged. `AFTK`/`AFTN`/`AFTR` were also added to TV classification.

`tests/web_user_agent_parse_slice2_hardening_test.rbl` (4 tests) adds:

- Windows Phone `OS <version>` field filtering with IE/OS-version preservation
  and Lumia/numeric model regression checks.
- Leading `+`, `++`, `=`, `:`, `_`, and `-` version separators plus
  separator-only failure cases.
- Distinct Roku, Chromecast, Apple TV, Fire TV, Fire tablet, and Fire Phone
  brand/model/type assertions.
- Helper/parse agreement for the media-device corpus, including the boolean
  TV/tablet/mobile flags.

Additional verification:

- `bash ops-core/verify.sh web_user_agent_parse target-repo`: exit 0,
  `[PASS] Package 'web_user_agent_parse' passed delta verification (9 test
  file(s))`.
- 148 total tests pass across the preserved 47 `.rb` + 47 `.rbl` originals, 15
  edge cases, 8 malformed, 8 spec compliance, 6 stress, 6 regression, 7
  residual, and 4 additional hardening tests.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Attribution

Token vocabulary and matching order remain informed by
ua-parser/uap-core (Apache-2.0), ua-parser-js (MIT), and Python user-agents
(MIT). This package is an original pure Redblue implementation using ordered
token matching, with no copied upstream source, regex engine, C/Rust shim, or
FFI.

## Slice 3 hardening run (2026-12-10)

Package: `packages/web_user_agent_parse` (pkg-web-194)
Concept: `web_web_user_agent_parse`

Scope: Slice 3 hardening for edge cases, malformed inputs, RFC 9110-style spec
compliance, and deterministic bounded stress. Every existing public API, source
path, and test was preserved; the pass adds source fixes and five new `.rbl`
suites. The package remains pure Redblue with no FFI, native shims, external
processes, placeholders, or TODOs.

### Source changes

`src/web_user_agent_parse.rbl` (mirrored byte-for-byte into
`src/web_user_agent_parse.rb` and `modules/web_user_agent_parse.rb`):

- PlayStation, Xbox, and Nintendo browser tokens were moved ahead of the generic
  `Safari/` token. Real console headers such as
  `Mozilla/5.0 (PlayStation; PlayStation 5/2.26) ... Version/13.0 Safari/605.1.15`
  now report `PlayStation Browser` instead of `Safari`, while named browsers
  such as Edge/Chrome/IE still win because their rows stay earlier.
- Nintendo version extraction now uses `nintendobrowser/` with a `version/`
  fallback instead of `nintendo `. This stops the model text (`3ds`) being
  reported as the version and yields real values such as `1.7412.eu`,
  `4.3.1.11264.us`, and `5.1.0.20393`. Nintendo device models now distinguish
  Nintendo 3DS, New Nintendo 3DS, Wii, Wii U, and Switch.
- `_wua_os_info` ignores the spoofed `like iPhone` token in Nintendo 3DS/Wii
  product comments, so a New Nintendo 3DS stays a console with `Unknown` OS
  instead of becoming an iOS phone.
- Added the LG television `Web0S` spelling (zero) to the OS table and TV
  classification. `Web0S` headers now report `os_name` `webOS`, `device_type`
  `tv`, brand `LG`, and model `LG TV`; the letter-`o` `webOS` phone path is
  unchanged.
- Television brand/model handling now reports `LG TV` for Web0S/netcast and
  `Samsung TV` for Tizen TVs, and BRAVIA Android models map to brand `Sony`
  while keeping their full model text.
- `_wua_android_model_noise` now rejects CPU ABI-only fields such as `arm`,
  `arm64`, `arm64-v8a`, `armeabi-v7a`, `aarch64`, `x86`, `x86_64`, `amd64`,
  `i686`, `ia64`, `mips*`, `ppc*`, and `riscv64`. A comment like
  `Android 13; arm64-v8a; Pixel 7` now reports `Pixel 7` as the model while
  `cpu_architecture` still derives `arm64`.
- Added modern AI crawler tokens: OAI-SearchBot, ChatGPT-User, PerplexityBot,
  Anthropic AI, Claude-Web, Amazonbot, Google-Extended, Applebot-Extended, Meta
  External Agent, and YouBot. Crawler precedence over embedded browser tokens
  is preserved.
- No public function names, signatures, return shapes, documented valid-input
  results, or fail-soft Unknown contract were removed or changed.

### Tests

Preserved suites (unchanged): the original 47-test `.rb` suite, its 47-test
`.rbl` mirror, and all seven Slice 2 `.rbl` suites (54 tests).

New canonical `.rbl` suites (30 tests):

- `tests/web_user_agent_parse_slice3_edge_cases_test.rbl` (8 tests): console
  browsers versus embedded Safari, Xbox/PlayStation/Nintendo models, Nintendo
  browser versions, the New Nintendo 3DS iPhone spoof, LG Web0S, Tizen and
  BRAVIA television brands, Android ABI noise, modern AI crawlers, and
  helper/parse agreement.
- `tests/web_user_agent_parse_slice3_malformed_test.rbl` (6 tests): console
  tokens without versions, unbalanced Nintendo comments, ABI-only and
  punctuation-only Android slots, control bytes around new tokens, record
  aliases for console/TV features, and near-miss crawler tokens.
- `tests/web_user_agent_parse_slice3_spec_compliance_test.rbl` (6 tests):
  case-insensitive new families, console-versus-Safari precedence, Web0S and
  console OS precedence, ABI-versus-CPU separation, nested-record and flag
  agreement, and the Unknown contract for crawler-like near-misses.
- `tests/web_user_agent_parse_slice3_stress_test.rbl` (6 tests): a 25-round
  mixed corpus sweep, long-input scanning caps, repeated new-token floods, a
  500-step deterministic ASCII fuzz, 200 rounds of record/helper agreement, and
  locale/ABI-heavy Android comments plus a 4,000-character version value.
- `tests/web_user_agent_parse_slice3_regression_test.rbl` (4 tests): desktop,
  mobile, tablet, bot, and client contracts; plain Safari and WebView paths;
  Roku/Chromecast/Apple TV/Fire TV/Fire Phone media devices; and existing
  false-positive/client/email guards.

Total: 178 tests across 14 test files.

### Verification

Run from the operations root:

```sh
bash ops-core/verify.sh web_user_agent_parse target-repo
```

Result: exit 0, `[PASS] Package 'web_user_agent_parse' passed delta verification
(14 test file(s))`. `rb lint` passes for the canonical source, the `.rb` mirror,
the module mirror, and every new Slice 3 test file. No `[BLOCKED_BY_CORE]`
condition was encountered.

## Slice 3 residual hardening run (2026-12-10)

Package: `packages/web_user_agent_parse` (pkg-web-194)
Concept: `web_web_user_agent_parse`

Scope: a focused follow-up to the Slice 3 pass for real-world headers that
were still misclassified. Every existing public API, source path, and test was
preserved; the package remains pure Redblue with no FFI, native shims, external
processes, placeholders, or TODOs.

### Source changes

`src/web_user_agent_parse.rbl` (mirrored byte-for-byte into
`src/web_user_agent_parse.rb` and `modules/web_user_agent_parse.rb`):

- Added `_wua_find_platform_token` / `_wua_has_platform_token`. OS names and the
  Android host token must not be inferred from a URL path, so tokens preceded
  by `/`, `:` or `.` are ignored. A crawler header such as
  `+https://example.com/android` now reports `os_name` `Unknown` and
  `device_type` `unknown` instead of Android/mobile, while real product
  comments and browser tokens after `/` (for example
  `XiaoMi/MiuiBrowser/`) keep working through the normal token search.
- Android model extraction now uses the platform-aware token index instead of a
  raw substring, so a URL path cannot donate a device model. Silk and macOS
  iPad detection use the same platform-aware match.
- The OS table now recognises `watchOS` (`Watch OS <version>` and
  `watchOS <version>`) before `macOS`. Apple Watch headers that also embed
  `like Mac OS X` report `os_name` `watchOS`, the correct version, and remain
  wearables instead of becoming desktops.
- `_wua_android_model_noise` now skips platform labels `HarmonyOS`,
  `Harmony OS`, `OpenHarmony`, `Wear OS`, `WearOS`, `Watch OS`, `watchOS`,
  `HMSCore`, and `HMS Core`. Huawei HarmonyOS headers now report their model
  (`VOG-L29`, `ELS-NX9`) with brand `Huawei`, and Wear OS headers report
  `Pixel Watch` or `SM-R860` instead of the platform label.
- Fire TV model detection accepts AFT media-device codes without requiring the
  Silk token, so Chrome-based `AFTKA`/`AFTMM` television headers report model
  `Fire TV`. Phone-style AFT headers that explicitly carry `Mobile` keep their
  model code, and `KFT*` Fire tablets still report `Kindle`.
- No public function names, signatures, return shapes, documented valid-input
  results, or fail-soft Unknown contract were removed or changed.

### Tests

New canonical `.rbl` suite:

- `tests/web_user_agent_parse_slice3_residual_test.rbl` (6 tests):
  crawler URL paths that must not impersonate Android/Linux/Windows,
  HarmonyOS/Wear OS/HMSCore model noise across Huawei, Pixel Watch, and Galaxy
  Watch devices, Apple Watch `watchOS` versus `macOS`, AFT Fire TV codes with
  and without Silk, case-insensitive matching for the new families, and a
  40-round URL-heavy fail-soft/helper-agreement corpus.

Preserved suites (unchanged): the original 47-test `.rb` suite, its 47-test
`.rbl` mirror, all seven Slice 2 `.rbl` suites (54 tests), and the five Slice 3
`.rbl` suites (30 tests).

Total: 184 tests across 15 test files.

### Verification

Run from the operations root:

```sh
bash ops-core/verify.sh web_user_agent_parse target-repo
```

Result: exit 0, `[PASS] Package 'web_user_agent_parse' passed delta verification
(15 test file(s))`. `rb lint` passes for the canonical source, the `.rb` mirror,
the module mirror, and the new residual test file. No `[BLOCKED_BY_CORE]`
condition was encountered.

## Slice 3 residual hardening follow-up (2026-12-11)

Package: `packages/web_user_agent_parse` (pkg-web-194)
Concept: `web_web_user_agent_parse`

Scope: a focused follow-up for URL-path false positives, dual-SIM Android
models, console spoofing, truncated Windows Phone headers, and control-byte
handling found while probing real-world headers. Every existing public API,
source path, and test was preserved; the package remains pure Redblue with no
FFI, native shims, external processes, placeholders, or TODOs.

### Source changes

`src/web_user_agent_parse.rbl` (mirrored byte-for-byte into
`src/web_user_agent_parse.rb` and `modules/web_user_agent_parse.rb`):

- Browser product matching now uses `_wua_find_browser_token` /
  `_wua_has_browser_token` plus `_wua_in_url_context`, so a token in an
  `http(s)` path such as `https://example.com/chrome/120` no longer reports a
  browser. Real product tokens after the URL still match.
- Version extraction skips matching tokens inside a URL path, so a crawler URL
  cannot supply the version for a real browser token later in the header.
- Added `_wua_find_model_prefix` / `_wua_has_model_prefix` /
  `_wua_has_any_model_prefix` for concatenated model codes such as `AFTMM`,
  `SM-T870`, `SM-R860`, `SM-X*`, and `GT-P*`. The helpers reject URL-path
  matches, and device classification uses them for TV, wearable, tablet, and
  Fire TV detection.
- KaiOS now matches before Android in the OS table, so a KaiOS header that also
  carries an Android token reports KaiOS and remains mobile.
- Added `_wua_android_slash_model`. Android fields such as `SM-S918B/DS`,
  `Xiaomi/Mi 11`, `Redmi/Note 8 Pro`, and `Samsung/SM-A525F` keep the
  model-bearing side; URL-like fields, browser product tokens, and malformed
  parenthesised fields still fail soft to an empty model.
- Android model noise now also rejects OEM/browser product fields such as
  `MiuiBrowser`, `HuaweiBrowser`, `HeyTapBrowser`, `VivoBrowser`,
  `OppoBrowser`, `SamsungBrowser`, `UCBrowser`, `Quark`, and related tokens.
- PlayStation Vita is matched before the generic Silk/Safari browser tokens, so
  a Vita header reports `PlayStation Browser` rather than Amazon Silk.
- Nintendo console detection covers spaced and concatenated forms
  (`Nintendo DSi`, `NintendoWii`, `NintendoWiiU`, `NintendoSwitch`) and applies
  the `like iPhone` spoof guard before OS inference. The device type and model
  paths keep Nintendo handhelds/consoles out of iOS/mobile classification.
- Windows Phone model extraction drops truncated `like iPhone` and
  `Mac OS X` trailers, so a header without a closing parenthesis reports the
  real model (`Lumia 930`) instead of trailer text.
- `_wua_scan_raw` normalises C0 control bytes and DEL to separators before
  token matching, so malformed headers cannot hide or merge product tokens and
  all helpers stay fail-soft. The original text is still returned unchanged in
  `user_agent`/`ua`/`raw`/`string`.

### Tests

New canonical `.rbl` suite:

- `tests/web_user_agent_parse_slice3_residual_hardening_test.rbl` (6 tests):
  URL-path browser tokens and versions, URL-path device/platform/model tokens,
  Android dual-SIM and vendor-prefixed slash models plus URL-like rejection,
  KaiOS precedence, PlayStation Vita/Nintendo console spoofing, truncated
  Windows Phone models, tablet/wearable/Fire TV concatenated codes, and a
  control-byte separator/fail-soft sweep.

Preserved suites (unchanged): the original 47-test `.rb` suite, its 47-test
`.rbl` mirror, all seven Slice 2 `.rbl` suites (54 tests), and the six Slice 3
`.rbl` suites (36 tests).

Total: 190 tests across 16 test files.

### Verification

Run from the operations root:

```sh
bash ops-core/verify.sh web_user_agent_parse target-repo
```

Result: exit 0, `[PASS] Package 'web_user_agent_parse' passed delta verification
(16 test file(s))`. `rb lint` passes for the canonical source and the new
hardening test file. The `.rb` and module mirrors are byte-for-byte copies of
the canonical source. No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 2 additional edge-case hardening (2026-12-11)

Package: `packages/web_user_agent_parse` (pkg-web-184)
Concept: `web_web_user_agent_parse`

Scope: the delta gate already passed before this run, so every existing public
API, source path, and test was preserved. This pass fixes the remaining locale,
quoted-header, placeholder-model, product-token version, and vendor-brand edge
cases found while probing real-world and malformed headers. The package remains
pure Redblue with no FFI, native shims, external processes, placeholders, or
TODOs.

### Source changes

`src/web_user_agent_parse.rbl` (mirrored byte-for-byte into
`src/web_user_agent_parse.rb` and `modules/web_user_agent_parse.rb`; the
`modules/web_user_agent_parse.rbl` symlink resolves to the canonical source):

- `_wua_is_locale_token` now recognises BCP-47 language-script/region fields
  such as `zh-Hans`, `zh-Hant`, `sr-Latn`, `es-419`, and Android legacy
  `en-rUS`, as well as the existing two-letter regions and underscore forms.
  These locale fields no longer leak into `device_model`. The language subtag
  must be a real known language and the region/script is validated explicitly,
  so Nokia model codes such as `TA-1053` are still reported as models.
- `_wua_scan_raw` replaces double-quote characters with spaces while keeping
  the scan length aligned with the original text. A proxy may pass a field
  value still wrapped in quotes, so `"Chrome/120.0.0.0"` and an Android model
  nested in quotes now parse, while `user_agent`/`ua`/`raw`/`string` still
  return the original quoted text unchanged.
- `_wua_android_model_noise` now rejects placeholder model labels such as
  `Unknown`, `Generic`, `null`, `none`, `n/a`, `default`, `Device`, `Phone`,
  and `Smartphone`, so a placeholder slot falls through to a later real model
  instead of being reported as the device.
- The Android OS row now has an `android/` fallback version token, so the RFC
  product-token form `Android/13` reports OS version `13` as well as the usual
  `Android 13` form.
- `_wua_brand_for_model` and `_wua_strip_vendor_prefix` recognise additional
  real Android vendors (Tecno, Infinix, itel, ZTE, Meizu, TCL, Alcatel, Sharp,
  HMD, Micromax, Lava, Coolpad, Gionee, Nubia, Black Shark, RedMagic, Ulefone,
  Doogee, UMIDIGI, Cubot, and Oukitel) using leading vendor words. Vendor
  detection still runs before the leading vendor word is stripped from the
  reported model.
- No public function names, signatures, return shapes, documented valid-input
  results, or fail-soft Unknown contract were removed or changed.

### Tests

New canonical `.rbl` suite:

- `tests/web_user_agent_parse_slice2_additional_edge_cases_test.rbl` (6 tests):
  BCP-47/Android locale fields not becoming models plus Nokia `TA-1053`
  preservation, placeholder labels failing soft, quoted values with raw-text
  preservation, `Android/<version>` product tokens, modern vendor brand/model
  mapping, and a 120-round malformed locale/quote helper-agreement corpus.

Preserved suites (unchanged): the original 47-test `.rb` suite, its 47-test
`.rbl` mirror, all seven earlier Slice 2 `.rbl` suites, and all eight Slice 3
`.rbl` suites.

Total: 203 tests across 18 test files.

### Verification

Run from the operations root:

```sh
bash ops-core/verify.sh web_user_agent_parse target-repo
```

Result: exit 0, `[PASS] Package 'web_user_agent_parse' passed delta verification
(18 test file(s))`. `rb lint` passes for the canonical source and the new test
file. The `.rb` and module mirrors are byte-for-byte copies of the canonical
source. No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 2 final hardening run (2026-12-11)

Package: `packages/web_user_agent_parse` (pkg-web-184)
Concept: `web_web_user_agent_parse`

Scope: the delta gate already passed before this run, so every existing public
API, source path, and test was preserved. This pass closes the remaining
scheme-less URL false positives found while probing malformed headers. The
package remains pure Redblue with no FFI, native shims, external processes,
placeholders, or TODOs.

### Source changes

`src/web_user_agent_parse.rbl` (mirrored byte-for-byte into
`src/web_user_agent_parse.rb` and `modules/web_user_agent_parse.rb`):

- `_wua_in_url_context` now also rejects a dotted host followed by a slash.
  A scheme-less URL such as `example.com/chrome/120` or
  `cdn.example.co.uk/safari/605.1.15` no longer supplies a browser, platform,
  crawler, or model token. Slash-separated product segments such as
  `XiaoMi/MiuiBrowser/` and `HUAWEI/Brave/` have no dotted host and keep
  parsing. The existing `://`, `www.`, and `http.` rejection is unchanged.
- `_wua_android_slash_model` treats a host-like left side containing a dot as
  a URL field and returns the original slash-bearing value so the model-noise
  filter drops it. A scheme-less model slot such as
  `example.com/SM-S918B` no longer reports `example.com` as the model, while
  real dual-SIM models (`SM-S918B/DS`) and vendor slashes (`Xiaomi/Mi 11`)
  still parse.
- `_wua_find_platform_token` and `_wua_find_agent_token` now guard against an
  empty token, matching the other finders so a future empty table entry fails
  soft instead of matching at index zero.
- No public function names, signatures, return shapes, documented valid-input
  results, or fail-soft Unknown contract were removed or changed.

### Tests

New canonical `.rbl` suite:

- `tests/web_user_agent_parse_slice2_final_hardening_test.rbl` (4 tests):
  scheme-less URL hosts do not supply browsers/platforms/crawlers, real tokens
  after a URL comment still win, slash-separated product and model tokens keep
  parsing, and scheme-less URL model slots fail soft while a later real model is
  recovered.

Preserved suites (unchanged): the original 47-test `.rb` suite, its 47-test
`.rbl` mirror, all eight earlier Slice 2 `.rbl` suites, and all eight Slice 3
`.rbl` suites.

Total: 207 tests across 19 test files.

### Verification

Run from the operations root:

```sh
bash ops-core/verify.sh web_user_agent_parse target-repo
```

Result: exit 0, `[PASS] Package 'web_user_agent_parse' passed delta verification
(19 test file(s))`. The `.rb` and module mirrors are byte-for-byte copies of the
canonical source. No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 iOS WebKit engine hardening (2026-12-11)

Package: `packages/web_user_agent_parse` (pkg-web-194)
Concept: `web_web_user_agent_parse`

Scope: the delta gate already passed before this run, so every existing public
API and test was preserved. This pass fixes the remaining iOS engine edge case
found while probing real third-party browser headers and reconciles the `.rb`
mirrors with the canonical source. The package remains pure Redblue with no
FFI, native shims, external processes, placeholders, or TODOs.

### Source changes

`src/web_user_agent_parse.rbl` (mirrored byte-for-byte into
`src/web_user_agent_parse.rb` and `modules/web_user_agent_parse.rb`; the
`modules/web_user_agent_parse.rbl` symlink resolves to the canonical source):

- `_wua_browser_info` now reports the WebKit engine whenever a Blink product
  row is matched on an iPhone, iPad, iPod, or desktop-mode iPadOS
  (`Macintosh` plus `Mobile`) header. Every browser distributed through the
  iOS App Store runs WebKit, so Brave, Vivaldi, Yandex Browser, Samsung
  Internet, and UC Browser no longer report Blink on iOS while their desktop
  builds keep Blink. Native iOS tokens (`CriOS`, `FxiOS`, `EdgiOS`, `OPiOS`)
  are unaffected.
- The previously stale `src/web_user_agent_parse.rb` and
  `modules/web_user_agent_parse.rb` mirrors were refreshed to the canonical
  `.rbl` source so `.rb` callers receive the same console, media-device,
  crawler, URL-context, locale, and iOS-engine behaviour as `.rbl` callers.
  No public API, signature, return shape, or documented result changed.

### Tests

New canonical `.rbl` suite:

- `tests/web_user_agent_parse_slice3_webkit_ios_test.rbl` (4 tests): Brave,
  Vivaldi, Yandex Browser, Samsung Internet, and UC Browser on iOS report
  WebKit, while the same desktop tokens stay Blink; desktop-mode iPadOS
  third-party browsers stay tablets on WebKit; and CriOS/FxiOS/EdgiOS keep
  their native WebKit contract. Helper/parse engine agreement is asserted.

Preserved suites (unchanged): the original 47-test `.rb` suite, its 47-test
`.rbl` mirror, all eight Slice 2 `.rbl` suites, and all eight earlier Slice 3
`.rbl` suites.

Total: 211 tests across 20 test files.

### Verification

Run from the operations root:

```sh
bash ops-core/verify.sh web_user_agent_parse target-repo
```

Result: exit 0, `[PASS] Package 'web_user_agent_parse' passed delta verification
(20 test file(s))`. `rb lint` passes for the canonical source, both `.rb`
mirrors, and the new test file. No `[BLOCKED_BY_CORE]` condition was
encountered.

## Slice 3 final engine/browser-family hardening (2026-12-11)

Package: `packages/web_user_agent_parse` (pkg-web-194)
Concept: `web_web_user_agent_parse`

Scope: additive hardening only. Every earlier public API, helper, source line,
and test remains intact; the canonical `.rbl` source was extended and the `.rb`
mirrors were resynchronised byte-for-byte. The package stays pure Redblue with
no FFI, native shims, external processes, placeholders, or TODOs.

### Source changes

`src/web_user_agent_parse.rbl` (mirrored byte-for-byte into
`src/web_user_agent_parse.rb` and `modules/web_user_agent_parse.rb`; the
`modules/web_user_agent_parse.rbl` symlink resolves to the canonical source):

- Added `bb10` and `blackberry` browser rows before the generic `Safari/`
  fallback, so BlackBerry 10 and legacy BlackBerry headers report the native
  `BlackBerry Browser` instead of `Safari`, while their WebKit engine, browser
  version, BlackBerry OS, version, and mobile device class stay unchanged.
- Added an Android Chromium correction: an explicitly WebKit product row on an
  Android host with `AppleWebKit/537.36` now reports `Blink` with the same
  engine version. This fixes Android Instagram, TikTok, Facebook, WeChat,
  DuckDuckGo, and similar in-app/WebView headers whose iOS builds correctly
  remain WebKit.
- Older Android stock WebView and Nokia WebKit headers using
  `AppleWebKit/533`-`/536` are deliberately left on WebKit, and the iOS WebKit
  correction now ignores Android hosts so an Android header that spoofs an
  iPhone/iPad token cannot inherit WebKit.

### Tests

New canonical `.rbl` suite:

- `tests/web_user_agent_parse_slice3_final_hardening_test.rbl` (5 tests):
  BlackBerry BB10/legacy/bare token parsing and helper agreement; Android
  in-app browsers reporting Blink with iOS counterparts on WebKit; older
  Android/Nokia/Symbian WebKit preservation; Android host iPhone/iPad spoof
  resistance; and quoted/control-byte BlackBerry/social headers that stay
  fail-soft.

Preserved suites (unchanged): the original 47-test `.rb` suite, its 47-test
`.rbl` mirror, all eight Slice 2 `.rbl` suites, and all nine earlier Slice 3
`.rbl` suites.

Total: 216 tests across 21 test files.

### Verification

Run from the operations root:

```sh
bash ops-core/verify.sh web_user_agent_parse target-repo
```

Result: exit 0, `[PASS] Package 'web_user_agent_parse' passed delta verification
(21 test file(s))`. `rb lint` passes for the canonical source, both `.rb`
mirrors, and the new test file. No `[BLOCKED_BY_CORE]` condition was
encountered.

## Slice 3 closure and BCP-47 locale hardening (2026-12-11)

Package: `packages/web_user_agent_parse` (pkg-web-194)
Concept: `web_web_user_agent_parse`

Scope: additive closure pass for real-world locale, framing, URL-path, matrix,
and bounded-input edge cases. All existing public APIs, helpers, source lines,
and tests are preserved. The canonical `.rbl` source remains the entry point
and both `.rb` mirrors were resynchronised byte-for-byte. The package stays
pure Redblue with no FFI, native shims, external processes, placeholders, or
TODOs.

### Source changes

`src/web_user_agent_parse.rbl` (mirrored to `src/web_user_agent_parse.rb` and
`modules/web_user_agent_parse.rb`):

- Extended `WUA_LANGUAGES` with BCP-47 three-letter language subtags used by
  Android locale fields: `fil`, `ceb`, `haw`, `jv`, `su`, `yue`, `gsw`,
  legacy `in`, `iw`, `ji`, and `und`/`mul`. Headers such as `fil-PH` or
  `in-ID` no longer report the locale as the device model.
- Generalized the UN M.49 region check from the single `419` case to every
  three-digit numeric region, so `en-001`, `es-150`, `zh-001`, and underscore
  spellings such as `en_001` are skipped as locale fields while genuine model
  codes such as `M2007J3SY` and `TA-1053` remain intact.

### Tests

New canonical `.rbl` suite:

- `tests/web_user_agent_parse_slice3_closure_test.rbl` (8 tests): BCP-47
  numeric/three-letter Android locales and locale-only slots; quoted, tab,
  CRLF, and control-byte header framing; URL-path browser versions, platforms,
  crawlers, and Roku tokens; desktop/mobile/iOS browser matrices; OS, media,
  wearable, and console matrices; exact 16 KiB scan-cap boundaries and raw
  preservation; a 20-round malformed corpus with full helper parity; and
  non-text/partial-record fail-soft behaviour.

Preserved suites (unchanged): the original 47-test `.rb` suite, its 47-test
`.rbl` mirror, all eight Slice 2 `.rbl` suites, and all ten earlier Slice 3
`.rbl` suites.

Total: 224 tests across 22 test files.

### Verification

Run from the operations root:

```sh
bash ops-core/verify.sh web_user_agent_parse target-repo
```

Result: exit 0, `[PASS] Package 'web_user_agent_parse' passed delta verification
(22 test file(s))`. `rb lint` passes for the canonical source, both `.rb`
mirrors, and the new test file. No `[BLOCKED_BY_CORE]` condition was
encountered.

## Slice 2 resumed hardening (public surface parity)

The requeued sweep failures ("Cannot find module 'web_user_agent_parse'") were
module-resolution artefacts, not parser defects: the sweep executes each test
file with the file's own directory as the module root, so a `modules/` copy is
required next to the tests. `tests/modules/web_user_agent_parse.rbl` is a
byte-for-byte copy of `src/web_user_agent_parse.rbl`, which makes every suite
resolve the module from the package root, the `tests/` directory, and the
repository root.
No source behaviour changed for the six originally reported assertions; all
six now pass unchanged.

Additional coverage added in
`tests/web_user_agent_parse_slice2_public_surface_edge_test.rbl` (7 tests):

- `parse` / `parse_user_agent` idempotence across a parse -> parse round trip
  for Android, iOS, Windows/Edge, console, and bot headers.
- Every exported helper (`browser_name`, `browser_version`, `os_name`,
  `os_version`, `device_type`, `device_brand`, `device_model`, `engine_name`,
  `engine_version`, `is_mobile`, `is_tablet`, `is_desktop`, `is_bot`, `is_tv`,
  `is_console`, `is_wearable`) accepts a parsed record and returns the same
  values as the raw header.
- Forged convenience fields (`browser_name`, `device_model`, `is_mobile`, ...)
  on a record are ignored; helpers always re-derive from the raw header.
- Record fallback precedence (`user_agent` -> `ua` -> `raw` -> `string`) and
  all-empty records fail soft.
- Nested records and collection inputs fail soft instead of raising.
- Punctuation-only Android model slots produce empty brand/model/family.
- Oversized headers stay inside the 16 KiB raw, 4096-char version, and 128-byte
  model bounds while still parsing the head of the header.

Total: 231 tests across 33 test files (including the `.rb` suite).

Verification: `bash ops-core/verify.sh web_user_agent_parse target-repo`
exits 0. No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 2/3 resumed hardening and review fixes (2026-12-25)

Package: `packages/web_user_agent_parse` (pkg-web-184)
Concept: `web_web_user_agent_parse`

Finished the interrupted hardening pass. Existing public APIs, source, and
tests are preserved; the canonical `.rbl` source remains byte-for-byte mirrored
to `src/web_user_agent_parse.rb`, `modules/web_user_agent_parse.{rbl,rb}`, and
`tests/modules/web_user_agent_parse.rbl` so imports resolve from every working
directory used by the sweep and verifier.

### Source hardening preserved from the interrupted pass

- Raw header echo fields (`user_agent`, `ua`, `raw`, `string`) are bounded to
  16 KiB on a UTF-8 codepoint boundary and neutralise quotes, angle brackets,
  markup/control characters, HTAB, CR/LF, DEL, C1 controls, bidi/zero-width
  marks, variation selectors, BOM, and Unicode tag characters.
- Device models are sanitised to a 128-byte codepoint-aligned bound with
  control/space normalisation, vendor-prefix stripping, URL-path/relative-path
  model rejection, ABI and placeholder filtering, and BCP-47 locale filtering
  (two-letter, three-letter, script, legacy `rXX`, and numeric UN M.49).
- Product-token and vendor-slash parsing keeps Android `Android/<version>`
  versions and modern vendor brands while rejecting scheme-less hostnames,
  userinfo/email authority tails, and URL-path platforms/crawlers.
- Exported strict boundary helpers `shell_quote`, `safe_path_segment`, and
  `html_attribute_escape` enforce their documented shell/path/HTML contracts.

### Test suites added or strengthened

Fourteen additional review/hardening suites cover placeholder model labels,
quoted header framing, BCP-47 Android locales, modern Android vendor prefixes,
malformed locale/quote corpora, public-helper parity for every exported
function, forged convenience fields on records, record fallback precedence,
non-text/nested/collection fail-soft inputs, Unicode homoglyph/control/bidi
payloads, Unicode space-separator model normalisation, exact 16 KiB scan/raw
cap boundaries, URL-host/path spoof resistance, Android WebView/in-app Blink
corrections with iOS WebKit counterparts, and adversarial plus deterministic
fuzz/stress corpora.

### Verification

Run from the operations root:

```sh
bash ops-core/verify.sh web_user_agent_parse target-repo
```

Result: exit 0, `[PASS] Package 'web_user_agent_parse' passed delta verification
(40 test file(s))`. All 332 executed test cases across the 40 `.rbl`/`.rb` test
files pass (the original `.rb` suite mirrors its `.rbl` twin). `rb lint` passes
for the canonical source and mirrors. No `[BLOCKED_BY_CORE]` condition was
encountered.
