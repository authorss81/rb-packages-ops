# web_user_agent_parse

A pure Redblue HTTP `User-Agent` parser. It identifies the browser, browser
version, rendering engine, operating system, device class, and common device
brand/model from a raw user-agent string.

No capabilities, filesystem access, network access, regular-expression engine,
or host-language calls are required. The canonical entry is
`src/web_user_agent_parse.rbl`, with a byte-for-byte `.rb` mirror for existing
callers. `modules/web_user_agent_parse.rbl` and the `.rb` module mirror let
`import web_user_agent_parse` resolve when tests or programs run from the
package root.

## Import

```redblue
import web_user_agent_parse
```

## API

### `parse_user_agent(ua)`

Parses a user-agent string into a record. The same function also accepts a
record previously returned by `parse_user_agent`, which makes it easy to pass
parsed results through application code.

Flat fields include:

| Field | Meaning |
| --- | --- |
| `user_agent`, `ua`, `raw`, `string` | Bounded markup/control-safe echo of input (see raw echo contract below) |
| `browser`, `browser_name`, `browser_family` | Browser or client name |
| `browser_version`, `browser_version_string` | Full version text |
| `browser_major`, `browser_minor`, `browser_patch` | Version components |
| `engine`, `engine_name`, `engine_version` | Rendering engine |
| `os`, `os_name`, `os_family` | Operating-system name |
| `os_version`, `os_version_string` | Full OS version text |
| `os_major`, `os_minor`, `os_patch` | OS version components |
| `device`, `device_type` | `desktop`, `mobile`, `tablet`, `tv`, `console`, `wearable`, `bot`, or `unknown` |
| `device_brand`, `device_vendor` | Device vendor when known |
| `device_model`, `device_family` | Device model when known |
| `cpu`, `cpu_architecture` | `amd64`, `arm64`, `arm`, `x86`, `ia64`, or `ppc` when known |
| `is_mobile`, `is_tablet`, `is_desktop`, `is_pc` | Device-class flags |
| `is_bot`, `is_tv`, `is_smarttv`, `is_console`, `is_wearable` | Client-class flags |
| `is_touch_capable`, `is_email_client` | Capability flags |
| `bot`, `mobile`, `tablet`, `desktop` | Short aliases for the common flags |

Nested `browser_info`, `os_info`, and `device_info` records mirror the flat
fields for callers that prefer grouped data. `browser_info` contains `name`,
`family`, `version`, `version_string`, `major`, `minor`, and `patch`;
`os_info` has the same shape; `device_info` contains `type`, `brand`, `vendor`,
`model`, and `family`.

Unknown browsers and operating systems are reported as `"Unknown"`. An empty,
missing, or non-text input produces a valid record with `"Unknown"` names and
`device_type` set to `"unknown"`; the parser does not raise for bad input.
Token matching treats horizontal tabs and line breaks as optional whitespace,
uses word boundaries so ordinary words such as `appcache`, `charm`, and
`microphone` are not mistaken for CPU or device tokens, and caps the scanned
header at 16 KiB and caps the text echoed in `user_agent`/`ua`/`raw`/`string`
at 16 KiB as well, so hostile oversized headers stay bounded for downstream
storage and logging. ASCII-only case folding prevents Unicode homoglyph and
case-expansion bypasses; CPU/OS tokens inside URL paths are ignored. Device
models are stripped of control/bidi/zero-width characters, Unicode space
separators are normalized, and models are bounded to 128 characters. Automated
bots outrank real browsers, which outrank standalone HTTP clients; browserless
Android UAs with tablet model tokens stay tablets, while explicit `Mobile`
tokens keep phones mobile.

### Raw echo contract and context-safe helpers

The echoed `user_agent`/`ua`/`raw`/`string` fields are bounded,
markup/control-safe display copies with quotes, angle brackets, ampersand,
dollar, pipe, braces, backtick, backslash, invisible Unicode, and all C0
controls (including HTAB, CR, and LF) neutralised. HTAB becomes a space rather
than surviving one-for-one, so raw fields cannot inject tab-delimited log
columns. Readable UA delimiters such as `;`, `(`, `)`, `/`, `.`, `:`, and `=`
are intentionally preserved. They are **not** shell-argument-safe,
path-segment-safe, safe inside an unescaped HTML attribute, or safe inside
an unquoted CSV/logfmt field. Use the strict helpers at those boundaries:

| Helper | Contract |
| --- | --- |
| `shell_quote(value)` | Returns one single-quoted shell argument with embedded single quotes escaped as `'\''` and unsafe controls replaced; `;id` and `$(id)` stay inert literal text inside the quote. |
| `safe_path_segment(value)` | Returns one path segment containing only ASCII letters, digits, `.`, `_`, and `-`; separators/other bytes become `_`, `..` runs collapse so `../../etc/passwd` cannot traverse, empty and non-text inputs map to `_`, trailing-dot aliases are replaced, and Windows reserved names such as `CON`, `NUL`, and `COM1.txt` are prefixed with `_`. |
| `html_attribute_escape(value)` | Escapes `&`, `<`, `>`, `"`, `'`, `=`, backtick, and ASCII whitespace as HTML entities after control sanitization, so the result is safe in both quoted and unquoted HTML attribute values. |
| `csv_quote(value)` | Sanitizes controls/invisible Unicode, neutralizes spreadsheet formula-leading cells (`=`, `+`, `-`, `@`, including after leading whitespace) with a leading apostrophe, doubles embedded double quotes, and wraps the value in double quotes so commas, semicolons, equals signs, colons, and whitespace stay inside one RFC 4180 CSV field. |
| `logfmt_quote(value)` | Sanitizes controls/invisible Unicode, escapes backslashes and double quotes, and wraps the value in double quotes so a UA cannot terminate the quoted logfmt value or inject another `key=value` pair. |

```redblue
set parsed to web_user_agent_parse.parse_user_agent(
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 " +
    "(KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
)
parsed.browser          // "Chrome"
parsed.browser_version  // "120.0.0.0"
parsed.os_name          // "Windows"
parsed.os_version       // "10.0"
parsed.device_type      // "desktop"
parsed.engine           // "Blink"
```

### `browser_name(ua)`

Returns just the browser or client name. The argument may be a raw string or a
record returned by `parse_user_agent`.

```redblue
web_user_agent_parse.browser_name("Mozilla/5.0 ... Chrome/120.0.0.0 ...")
// "Chrome"
```

### `os_name(ua)`

Returns just the operating-system name.

```redblue
web_user_agent_parse.os_name("Mozilla/5.0 (iPhone; CPU iPhone OS 17_1 ...)")
// "iOS"
```

### `device_type(ua)`

Returns the device class: `desktop`, `mobile`, `tablet`, `tv`, `console`,
`wearable`, `bot`, or `unknown`.

```redblue
web_user_agent_parse.device_type("Mozilla/5.0 (Linux; Android 13; Pixel 7) ...")
// "mobile"
```

### Additional helpers

`browser_version`, `os_version`, `engine_name`, `engine_version`,
`device_brand`, `device_model`, `is_mobile`, `is_tablet`, `is_desktop`,
`is_bot`, `is_tv`, `is_console`, and `is_wearable` expose the matching parsed
field directly. `parse` is an alias for `parse_user_agent`.

## Recognised clients

The browser table covers Chrome, Chromium, Firefox, Safari, Edge (Chromium,
EdgeHTML, Android, and iOS), Opera, Opera Mini, Opera Mobile, Samsung Internet,
UC Browser, Brave, Vivaldi, Yandex Browser, QQ Browser, Maxthon, Coc Coc,
Whale, Puffin, Baidu Browser, WeChat, Google Search App, Electron, PhantomJS,
Konqueror, Lynx, w3m, Links, BlackBerry Browser, and console browsers.
PlayStation, Xbox, and
Nintendo browser tokens are matched before the generic `Safari/` token, so a
real console header that also embeds Safari is still reported as a console
browser while named browsers such as Edge or Chrome keep precedence. Every
browser shipping through the iOS App Store reports the WebKit engine, so Brave,
Vivaldi, Yandex Browser, Samsung Internet, and UC Browser use WebKit on
iPhone/iPad/iPod even though the same product token selects Blink on desktop.
Android System WebView and Chromium-based in-app browsers advertise the
`AppleWebKit/537.36` compatibility token but run Blink, so social-app headers
such as Instagram, TikTok, Facebook, WeChat, and DuckDuckGo report Blink on
Android while their iOS builds stay WebKit. Older Android stock WebView and
Nokia WebKit builds (`AppleWebKit/533`-`/536`) remain WebKit. The table also
recognises common social and AI crawlers, including Googlebot, Bingbot,
YandexBot, DuckDuckBot, Applebot, AhrefsBot, SemrushBot, GPTBot, ClaudeBot,
CCBot, Bytespider, OAI-SearchBot, ChatGPT-User, PerplexityBot, Anthropic AI,
Claude-Web, Amazonbot, Google-Extended, Applebot-Extended, Meta External Agent,
YouBot, Facebook, Twitterbot, LinkedInBot, Slackbot, Discordbot, TelegramBot,
and WhatsApp, plus command-line clients such as curl, Wget, Python Requests,
aiohttp, HTTPX, Go HTTP Client, OkHttp, Postman Runtime, and Axios. Additional
crawler tokens cover Yahoo! Slurp, SeznamBot, Qwantify, Exabot, APIs-Google,
FeedFetcher-Google, GoogleOther, and FacebookBot.

Operating systems include Windows, Windows Phone, Windows Mobile, iOS, watchOS,
macOS, Android, Chrome OS, Ubuntu, Debian, Fedora, Linux, FreeBSD, OpenBSD,
NetBSD, DragonFly BSD, Solaris, AIX, HP-UX, KaiOS, Tizen, webOS (including the
LG television `Web0S` spelling), BlackBerry, and Symbian. iOS and watchOS are
checked before their embedded `Mac OS X` token, Android before Linux, and
Chrome OS before Linux. Platform tokens inside crawler URL paths (for example
`+https://example.com/android`) are not treated as the host operating system.

Device models are extracted for iPhone, iPad, iPod, Apple Watch, Mac,
PlayStation, Xbox, Nintendo (including Nintendo 3DS, New Nintendo 3DS, Wii U,
and Switch), Kindle, Chromebook, and common Android phones and tablets. Nested
parentheses in marketing names such as `moto g power (2021)` are preserved, and
a leading vendor word such as `SAMSUNG `, `HUAWEI `, `Google `, or `HTC ` is
removed from the reported model while brand detection still uses the full
field. Android brands include Google (including Nexus), Samsung (including
GT/SCH/SGH/SPH codes), Huawei, Honor, Xiaomi, OnePlus, OPPO, vivo, Motorola,
LG, Sony (including BRAVIA TVs), HTC, Nokia, Lenovo, Asus, Realme, Nothing,
Amazon (including KF/AFT media devices and the SD4930UR Fire Phone), and
NVIDIA. Android model slots that only contain a CPU ABI such as `arm64-v8a`,
`armeabi-v7a`, or `x86_64` are skipped instead of being reported as a model.
Platform labels such as `HarmonyOS`, `Wear OS`, and `HMSCore` are likewise
skipped so Huawei models (`VOG-L29`, `ELS-NX9`) and watch models (`Pixel Watch`,
`SM-R860`) are reported instead. Amazon Silk headers with an explicit `Mobile`
token are treated as phones rather than Fire tablets, and standalone Windows
Phone/Windows Mobile OS versions such as `8.1` are kept out of `device_model`.
Tizen, webOS, KaiOS, and Symbian devices are reported as mobile even when the
header omits a `Mobile` token, while LG Web0S and Tizen television headers
report their vendor and model (`LG TV`, `Samsung TV`). Nintendo handheld
headers that spoof `like iPhone` stay consoles instead of becoming iOS phones.
AFT Fire TV model codes report `Fire TV` even when the header omits the Silk
browser token, while Fire tablets (`KFT*`) remain tablets and Fire Phone codes
remain phones. Android locale fields are recognised across two-letter,
three-letter, script, legacy `rXX`, and numeric UN M.49 regions, so `en-001`,
`es-150`, `fil-PH`, `in-ID`, and `sr-Latn-RS` are not mistaken for models.

## Tests

Run from the package directory:

```sh
rb test tests/web_user_agent_parse_test.rbl
rb test tests/web_user_agent_parse_slice2_edge_cases_test.rbl
rb test tests/web_user_agent_parse_slice2_malformed_test.rbl
rb test tests/web_user_agent_parse_slice2_spec_compliance_test.rbl
rb test tests/web_user_agent_parse_slice2_stress_test.rbl
rb test tests/web_user_agent_parse_slice2_regression_test.rbl
rb test tests/web_user_agent_parse_slice2_residual_test.rbl
rb test tests/web_user_agent_parse_slice2_hardening_test.rbl
rb test tests/web_user_agent_parse_slice2_additional_edge_cases_test.rbl
rb test tests/web_user_agent_parse_slice2_final_hardening_test.rbl
rb test tests/web_user_agent_parse_slice3_edge_cases_test.rbl
rb test tests/web_user_agent_parse_slice3_malformed_test.rbl
rb test tests/web_user_agent_parse_slice3_spec_compliance_test.rbl
rb test tests/web_user_agent_parse_slice3_stress_test.rbl
rb test tests/web_user_agent_parse_slice3_regression_test.rbl
rb test tests/web_user_agent_parse_slice3_residual_test.rbl
rb test tests/web_user_agent_parse_slice3_extra_hardening_test.rbl
rb test tests/web_user_agent_parse_slice3_residual_hardening_test.rbl
rb test tests/web_user_agent_parse_slice3_webkit_ios_test.rbl
rb test tests/web_user_agent_parse_slice3_final_hardening_test.rbl
rb test tests/web_user_agent_parse_slice3_closure_test.rbl
rb test tests/web_user_agent_parse_slice3_adversarial_hardening_test.rbl
```

The original 47-test `.rb` suite remains unchanged and is mirrored to
`tests/web_user_agent_parse_test.rbl`. The Slice 2 suites add nominal desktop,
mobile, tablet, TV, console, wearable, bot, and command-line coverage plus
empty, non-text, whitespace-only, malformed, control-byte, and unusual version
inputs; token-boundary false positives; modern Android model codes; record
aliases; engine and OS precedence; nested-record mirroring; bounded long-input
behaviour; repeated-token floods; locale-heavy comments; and a deterministic
fuzz sweep. Every exported helper is exercised directly. The Slice 2 regression
suite then pins the Windows Phone OS-version filtering, Amazon Fire Phone versus
Fire tablet classification, desktop-mode iPadOS, Android tablets without a
browser token, client versions, and email-client flags. The Slice 2 residual
suite adds nested-parenthesis Android models, leading vendor-word stripping
across sixteen device families, Windows Phone nested-parenthesis models,
reduced Android UAs, iOS Chrome/Firefox/Edge WebKit classification, malformed
vendor-only and unbalanced-column inputs, and helper/parse agreement across
hardened models. The final hardening suite pins Windows Phone `OS <version>`
semicolon fields staying out of `device_model`, leading version separators such
as `+`/`=`/`:`/`_`, and distinct Roku, Chromecast, Apple TV, Fire TV, Fire
tablet, and Fire Phone brands/models. The Slice 3 suite adds console-browser
precedence over embedded Safari tokens, Nintendo browser versions and models
(including the New Nintendo 3DS `like iPhone` spoof), LG Web0S and Tizen/BRAVIA
television brands, Android ABI fields that must not become device models, the
modern AI crawler vocabulary, malformed and unbalanced console comments,
case-insensitive spec assertions, nested-record and flag agreement, a 500-step
deterministic ASCII fuzz, repeated new-token floods, long-input caps, and a
regression pass over the original desktop, mobile, tablet, media-device,
false-positive, client, and email contracts. The Slice 3 residual suite adds
platform-token isolation from crawler URL paths, HarmonyOS/Wear OS/HMSCore
model-noise filtering, `watchOS` versus `macOS` precedence for Apple Watch
headers, AFT Fire TV classification without a Silk token, case-insensitive
assertions for the new families, and a 40-round URL-heavy fail-soft corpus. The
additional Slice 2 suite covers BCP-47 Android locale fields such as `es-419`,
`en-rUS`, and `zh-Hans`, placeholder model labels, quoted header values,
`Android/<version>` product tokens, modern Android vendor brands, and a
120-round malformed locale corpus. Locale-like model codes such as Nokia
`TA-1053` are still preserved. The final Slice 2 hardening suite rejects
scheme-less URL hosts such as `example.com/chrome/120` as browsers, platforms,
crawlers, and model fields while keeping slash-separated product tokens such as
`XiaoMi/MiuiBrowser/` and real tokens after a URL comment parseable. The iOS
WebKit suite pins third-party App Store browsers (Brave, Vivaldi, Yandex,
Samsung Internet, UC Browser) to WebKit on iPhone/iPad while their desktop
builds stay Blink, including desktop-mode iPadOS. The final Slice 3 hardening
suite adds BlackBerry native-browser detection, Android in-app/WebView Blink
correction with iOS counterparts still WebKit, older Android/Nokia WebKit
preservation, Android host spoof resistance, and quoted/control-byte variants.
Review-round security hardening covers HTAB log framing, unquoted HTML attribute escaping, Windows reserved/trailing-dot/empty path segments, Android slash-path model rejection, and slash-version leading separator runs. The Slice 3 closure suite adds BCP-47 numeric and three-letter Android locales
(`en-001`, `fil-PH`, `in-ID`) that must not become device models, tab/CRLF and
control-byte header framing, URL-path product versions and platforms,
desktop/mobile/iOS browser matrices, OS/media/wearable/console matrices, exact
16 KiB scan-cap boundaries, a 20-round malformed corpus with full helper
parity, non-text/partial-record fail-soft coverage, and an adversarial suite
for Unicode homoglyphs, control/bidi payloads, URL-spoofed CPU/OS tokens, mixed
bot/browser/client precedence, browserless Android tablets, device-model
sanitization/length caps, bounded raw fields, Unicode space-separator
normalization in device models, relative-path/punctuation product-prefix
resistance, and strict shell/path/HTML-attribute helper contracts.

## Attribution

The token vocabulary and matching order are informed by
[ua-parser/uap-core](https://github.com/ua-parser/uap-core) (Apache-2.0),
[ua-parser-js](https://github.com/faisalman/ua-parser-js) (MIT), and Python
[user-agents](https://github.com/selwin/python-user-agents) (MIT). This package
is an original pure Redblue implementation using ordered substring matching
instead of regular expressions.

## License

MIT
