// web_user_agent_parse - pure Redblue user-agent parsing.
//
// The parser is deliberately dependency free. It recognises the browser,
// rendering engine, operating system, device class, and common device models
// from the tokens that real clients put in the User-Agent header. The design
// follows the token-matching approach used by ua-parser/uap-core
// (Apache-2.0), ua-parser-js (MIT), and Python user-agents (MIT), but the
// implementation is original pure Redblue and uses ordered substring matches
// instead of regular expressions.
//
// Redblue assignment searches the live scopes for an existing binding before
// it writes one, so every non-parameter local carries the `wua_` prefix.

module web_user_agent_parse
    constant WUA_UNKNOWN to "Unknown"
    constant WUA_DIGITS to "0123456789"

    // Real User-Agent values are a few hundred bytes. Cap both the portion
    // used for token matching and the raw text echoed back in
    // user_agent/ua/raw/string at 16384 UTF-8 bytes so a hostile multibyte
    // header cannot exceed the storage/logging bound. Truncation always stops
    // on a codepoint boundary.
    constant WUA_MAX_SCAN to 16384
    constant WUA_MAX_RAW to 16384

    // Device models are short marketing or model codes. Bound and sanitize
    // them so a hostile comment field cannot become an unbounded or
    // control-bearing payload.
    constant WUA_MAX_MODEL to 128
    // POSIX NAME_MAX is 255 bytes (and Windows component limits stay under
    // that for UTF-8 input). The sanitized path segment is always ASCII, so
    // cap the raw input and final output at the same strict byte bound.
    constant WUA_MAX_SEGMENT to 255
    // Pre-cap raw model text before Unicode sanitation. Any useful model is
    // far below this even when multibyte; this bounds work before the final
    // byte-exact 128-byte cap.
    constant WUA_MAX_MODEL_PRECAP to 256

    // Characters that must not survive in a device model. Models are labels,
    // never paths or markup, so separators, quotes, angle brackets, equals
    // signs, and shell/markup punctuation are neutralised.
    constant WUA_MODEL_BLOCKED to "/" + bytes.text([92]) + "<>=." + bytes.text([34]) + bytes.text([39]) + bytes.text([96]) + "{}[]|;:,?&@#$%*^~!"

    // Markup/control-safe raw echo policy. Normal UA delimiters (parentheses,
    // semicolons, slashes, dots, commas, equals and colons) stay intact so
    // canonical headers remain readable; characters that can break out of
    // HTML tags/text or log framing, including every C0 control and HTAB,
    // become spaces while preserving the one-for-one character alignment of
    // the echo. The set is applied in _wua_sanitize_raw: double/single quote,
    // angle brackets, ampersand, dollar, pipe, braces, backtick, backslash,
    // and controls. Log-line framing is protected (no CR/LF/HTAB/control
    // bytes), but the echo is still not a quoted log-delimiter encoding.
    //
    // The raw fields are deliberately NOT shell-argument-safe, path-segment-
    // safe, CSV/logfmt-safe, or safe inside an unescaped HTML attribute:
    // semicolons, parentheses, slashes, dots, equals, commas, colons and
    // spaces remain by design. Use shell_quote(), safe_path_segment(),
    // csv_quote(), logfmt_quote(), or html_attribute_escape() at those
    // boundaries instead of passing raw/user_agent directly.

    // Invisible / spoofing Unicode (C0/C1/DEL, soft hyphen, Arabic letter
    // mark, bidi controls, zero-width and invisible-math operators, Mongolian
    // vowel separator, variation selectors, BOM, and Unicode tag characters)
    // is detected by UTF-8 byte range in _wua_is_unsafe_char.

    // Unicode line/paragraph separators behave like line breaks in a device
    // model and become spaces; bidi and zero-width marks are dropped instead.
    constant WUA_MODEL_SPACE_UNICODE to bytes.text([226, 128, 168]) + bytes.text([226, 128, 169])

    // Version tokens are short in real headers. Bound the extracted version so
    // a hostile alphanumeric/dot run cannot grow the returned string or split
    // work without limit. Kept above the 4000-character legacy stress fixtures.
    constant WUA_MAX_VERSION to 4096

    // Two-letter language codes used to recognise locale fields such as
    // "en-US" that appear inside Android user agents but are never models.
    constant WUA_LANGUAGES to [
        "af", "am", "ar", "az", "be", "bg", "bn", "bs", "ca", "cs", "cy",
        "da", "de", "el", "en", "eo", "es", "et", "eu", "fa", "fi", "fr",
        "ga", "gl", "gu", "he", "hi", "hr", "hu", "hy", "id", "is", "it",
        "ja", "ka", "kk", "km", "kn", "ko", "lo", "lt", "lv", "mk", "ml",
        "mn", "mr", "ms", "nb", "ne", "nl", "no", "pa", "pl", "pt", "ro",
        "ru", "si", "sk", "sl", "sq", "sr", "sv", "sw", "ta", "te", "th",
        "tl", "tr", "uk", "ur", "uz", "vi", "zh",
        // BCP-47 also permits three-letter language subtags. Android emits
        // these for Filipino, legacy Indonesian/Hebrew/Yiddish, and several
        // regional languages, so they must not become device models.
        "fil", "ceb", "haw", "jv", "su", "yue", "gsw", "in", "iw", "ji",
        "und", "mul"
    ]

    // Automated agents are matched before browsers because bot UAs often embed
    // a normal Chrome or Safari token later in the string.
    constant WUA_BOTS to [
        {token: "oai-searchbot", name: "OAI-SearchBot"},
        {token: "chatgpt-user", name: "ChatGPT-User"},
        {token: "perplexitybot", name: "PerplexityBot"},
        {token: "anthropic-ai", name: "Anthropic AI"},
        {token: "claude-web", name: "Claude-Web"},
        {token: "amazonbot", name: "Amazonbot"},
        {token: "google-extended", name: "Google-Extended"},
        {token: "applebot-extended", name: "Applebot-Extended"},
        {token: "meta-externalagent", name: "Meta External Agent"},
        {token: "youbot", name: "YouBot"},
        {token: "google-inspectiontool", name: "Google Inspection Tool"},
        {token: "adsbot-google", name: "Google AdsBot"},
        {token: "mediapartners-google", name: "Google AdSense"},
        {token: "googlebot", name: "Googlebot"},
        {token: "bingpreview", name: "BingPreview"},
        {token: "bingbot", name: "Bingbot"},
        {token: "yandexbot", name: "YandexBot"},
        {token: "yandex.com/bots", name: "YandexBot"},
        {token: "baiduspider", name: "Baiduspider"},
        {token: "duckduckbot", name: "DuckDuckBot"},
        {token: "applebot", name: "Applebot"},
        {token: "ahrefsbot", name: "AhrefsBot"},
        {token: "semrushbot", name: "SemrushBot"},
        {token: "mj12bot", name: "MJ12bot"},
        {token: "dotbot", name: "DotBot"},
        {token: "petalbot", name: "PetalBot"},
        {token: "bytespider", name: "Bytespider"},
        {token: "gptbot", name: "GPTBot"},
        {token: "claudebot", name: "ClaudeBot"},
        {token: "ccbot", name: "CCBot"},
        {token: "facebookexternalhit", name: "Facebook"},
        {token: "facebookcatalog", name: "Facebook"},
        {token: "twitterbot", name: "Twitterbot"},
        {token: "linkedinbot", name: "LinkedInBot"},
        {token: "slackbot", name: "Slackbot"},
        {token: "discordbot", name: "Discordbot"},
        {token: "telegrambot", name: "TelegramBot"},
        {token: "whatsapp/", name: "WhatsApp"},
        {token: "pinterestbot", name: "Pinterestbot"},
        {token: "redditbot", name: "RedditBot"},
        {token: "embedly", name: "Embedly"},
        {token: "quora link preview", name: "Quora Link Preview"},
        {token: "outbrain", name: "Outbrain"},
        {token: "w3c_validator", name: "W3C Validator"},
        {token: "phpcrawl", name: "PHPcrawl"},
        {token: "screaming frog", name: "Screaming Frog"},
        {token: "sitebulb", name: "Sitebulb"},
        {token: "seokicks", name: "SEOkicks"},
        {token: "ia_archiver", name: "Alexa"},
        {token: "archive.org_bot", name: "Archive.org"},
        {token: "nutch", name: "Nutch"},
        {token: "yahoo! slurp", name: "Yahoo! Slurp"},
        {token: "seznambot", name: "SeznamBot"},
        {token: "qwantify", name: "Qwantify"},
        {token: "exabot", name: "Exabot"},
        {token: "apis-google", name: "APIs-Google"},
        {token: "feedfetcher-google", name: "FeedFetcher-Google"},
        {token: "googleother", name: "GoogleOther"},
        {token: "facebookbot", name: "Facebook"},
        {token: "facebot", name: "Facebook"}
    ]

    // Command-line and library HTTP clients are not browsers. They are still
    // reported by name so callers can tell curl from Wget from an SDK.
    constant WUA_CLIENTS to [
        {token: "python-requests/", name: "Python Requests"},
        {token: "python-urllib/", name: "Python urllib"},
        {token: "aiohttp/", name: "aiohttp"},
        {token: "httpx/", name: "HTTPX"},
        {token: "urllib3/", name: "urllib3"},
        {token: "go-http-client/", name: "Go HTTP Client"},
        {token: "okhttp/", name: "OkHttp"},
        {token: "postmanruntime/", name: "Postman Runtime"},
        {token: "insomnia/", name: "Insomnia"},
        {token: "apache-httpclient/", name: "Apache HttpClient"},
        {token: "libwww-perl/", name: "libwww-perl"},
        {token: "node-fetch/", name: "node-fetch"},
        {token: "axios/", name: "Axios"},
        {token: "got/", name: "Got"},
        {token: "dart/", name: "Dart"},
        {token: "http.rb/", name: "http.rb"},
        {token: "guzzlehttp/", name: "GuzzleHttp"},
        {token: "restsharp/", name: "RestSharp"},
        {token: "powershell/", name: "PowerShell"},
        {token: "httpie/", name: "HTTPie"},
        {token: "reqwest/", name: "reqwest"},
        {token: "undici/", name: "undici"},
        {token: "curl/", name: "curl"},
        {token: "wget/", name: "Wget"}
    ]

    // Ordered most-specific first. A browser row is only used when no earlier
    // row has already named the client, so Chrome-derived browsers must come
    // before Chrome and Safari must come after every WebKit-based browser.
    constant WUA_BROWSERS to [
        {token: "edgios/", name: "Edge", version_token: "edgios/", engine: "WebKit", engine_token: "applewebkit/", fallback: ""},
        {token: "edga/", name: "Edge", version_token: "edga/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "edg/", name: "Edge", version_token: "edg/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "edge/", name: "Edge", version_token: "edge/", engine: "EdgeHTML", engine_token: "edge/", fallback: ""},
        {token: "opr/", name: "Opera", version_token: "opr/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "opera mini", name: "Opera Mini", version_token: "opera mini/", engine: "Presto", engine_token: "presto/", fallback: "version/"},
        {token: "opera mobi", name: "Opera Mobile", version_token: "opera mobi/", engine: "Presto", engine_token: "presto/", fallback: "version/"},
        {token: "opera/", name: "Opera", version_token: "opera/", engine: "Presto", engine_token: "presto/", fallback: "version/"},
        {token: "opera ", name: "Opera", version_token: "opera ", engine: "Presto", engine_token: "presto/", fallback: "version/"},
        {token: "opios/", name: "Opera", version_token: "opios/", engine: "WebKit", engine_token: "applewebkit/", fallback: ""},
        {token: "samsungbrowser/", name: "Samsung Internet", version_token: "samsungbrowser/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "ucbrowser/", name: "UC Browser", version_token: "ucbrowser/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "uc browser", name: "UC Browser", version_token: "uc browser/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "vivaldi/", name: "Vivaldi", version_token: "vivaldi/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "brave/", name: "Brave", version_token: "brave/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "yabrowser/", name: "Yandex Browser", version_token: "yabrowser/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "qqbrowser/", name: "QQ Browser", version_token: "qqbrowser/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "maxthon/", name: "Maxthon", version_token: "maxthon/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "coc_coc_browser/", name: "Coc Coc", version_token: "coc_coc_browser/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "whale/", name: "Whale", version_token: "whale/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "puffin/", name: "Puffin", version_token: "puffin/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "baidubrowser/", name: "Baidu Browser", version_token: "baidubrowser/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "micromessenger/", name: "WeChat", version_token: "micromessenger/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "gsa/", name: "Google Search App", version_token: "gsa/", engine: "WebKit", engine_token: "applewebkit/", fallback: ""},
        {token: "instagram", name: "Instagram", version_token: "instagram/", engine: "WebKit", engine_token: "applewebkit/", fallback: "instagram "},
        {token: "fban/", name: "Facebook", version_token: "fbav/", engine: "WebKit", engine_token: "applewebkit/", fallback: "fban/"},
        {token: "fbav/", name: "Facebook", version_token: "fbav/", engine: "WebKit", engine_token: "applewebkit/", fallback: "fban/"},
        {token: "musical_ly", name: "TikTok", version_token: "musical_ly/", engine: "WebKit", engine_token: "applewebkit/", fallback: "musical_ly "},
        {token: "tiktok", name: "TikTok", version_token: "tiktok/", engine: "WebKit", engine_token: "applewebkit/", fallback: "tiktok "},
        {token: "line/", name: "LINE", version_token: "line/", engine: "WebKit", engine_token: "applewebkit/", fallback: ""},
        {token: "snapchat", name: "Snapchat", version_token: "snapchat/", engine: "WebKit", engine_token: "applewebkit/", fallback: "snapchat "},
        {token: "duckduckgo/", name: "DuckDuckGo", version_token: "duckduckgo/", engine: "WebKit", engine_token: "applewebkit/", fallback: ""},
        {token: "firefox focus", name: "Firefox Focus", version_token: "focus/", engine: "WebKit", engine_token: "applewebkit/", fallback: ""},
        {token: "focus/", name: "Firefox Focus", version_token: "focus/", engine: "WebKit", engine_token: "applewebkit/", fallback: ""},
        {token: "headlesschrome/", name: "Chrome", version_token: "headlesschrome/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "electron/", name: "Electron", version_token: "electron/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "cefsharp/", name: "CefSharp", version_token: "cefsharp/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "phantomjs/", name: "PhantomJS", version_token: "phantomjs/", engine: "WebKit", engine_token: "applewebkit/", fallback: ""},
        {token: "huaweibrowser/", name: "Huawei Browser", version_token: "huaweibrowser/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "hbpc/", name: "Huawei Browser", version_token: "hbpc/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "miuibrowser/", name: "MIUI Browser", version_token: "miuibrowser/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "heytapbrowser/", name: "HeyTap Browser", version_token: "heytapbrowser/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "vivobrowser/", name: "vivo Browser", version_token: "vivobrowser/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "oppobrowser/", name: "OPPO Browser", version_token: "oppobrowser/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "quark/", name: "Quark", version_token: "quark/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "sogoumobilebrowser/", name: "Sogou Mobile Browser", version_token: "sogoumobilebrowser/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "mqqbrowser/", name: "QQ Browser", version_token: "mqqbrowser/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "alohabrowser/", name: "Aloha Browser", version_token: "alohabrowser/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "dolphin/", name: "Dolphin", version_token: "dolphin/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "mercury/", name: "Mercury", version_token: "mercury/", engine: "WebKit", engine_token: "applewebkit/", fallback: ""},
        {token: "sleipnir/", name: "Sleipnir", version_token: "sleipnir/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "epiphany/", name: "Epiphany", version_token: "epiphany/", engine: "WebKit", engine_token: "applewebkit/", fallback: ""},
        {token: "falkon/", name: "Falkon", version_token: "falkon/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "qutebrowser/", name: "qutebrowser", version_token: "qutebrowser/", engine: "WebKit", engine_token: "applewebkit/", fallback: ""},
        {token: "oculusbrowser/", name: "Oculus Browser", version_token: "oculusbrowser/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "vewd/", name: "Vewd Browser", version_token: "vewd/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "espial/", name: "Espial TV Browser", version_token: "espial/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "kylo/", name: "Kylo", version_token: "kylo/", engine: "WebKit", engine_token: "applewebkit/", fallback: ""},
        {token: "pinterest/", name: "Pinterest", version_token: "pinterest/", engine: "WebKit", engine_token: "applewebkit/", fallback: ""},
        // The Vita browser includes a Silk token, so match the console product
        // before the Amazon Silk row below.
        {token: "playstation vita", name: "PlayStation Browser", version_token: "playstation vita ", engine: "WebKit", engine_token: "applewebkit/", fallback: ""},
        {token: "crios/", name: "Chrome", version_token: "crios/", engine: "WebKit", engine_token: "applewebkit/", fallback: ""},
        {token: "chromium/", name: "Chromium", version_token: "chromium/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "silk/", name: "Amazon Silk", version_token: "silk/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "chrome/", name: "Chrome", version_token: "chrome/", engine: "Blink", engine_token: "applewebkit/", fallback: ""},
        {token: "fxios/", name: "Firefox", version_token: "fxios/", engine: "WebKit", engine_token: "applewebkit/", fallback: ""},
        {token: "firefox/", name: "Firefox", version_token: "firefox/", engine: "Gecko", engine_token: "gecko/", fallback: ""},
        {token: "seamonkey/", name: "SeaMonkey", version_token: "seamonkey/", engine: "Gecko", engine_token: "gecko/", fallback: ""},
        {token: "palemoon/", name: "Pale Moon", version_token: "palemoon/", engine: "Gecko", engine_token: "gecko/", fallback: ""},
        {token: "pale moon/", name: "Pale Moon", version_token: "pale moon/", engine: "Gecko", engine_token: "gecko/", fallback: ""},
        {token: "waterfox/", name: "Waterfox", version_token: "waterfox/", engine: "Gecko", engine_token: "gecko/", fallback: ""},
        {token: "iceweasel/", name: "Iceweasel", version_token: "iceweasel/", engine: "Gecko", engine_token: "gecko/", fallback: ""},
        {token: "icecat/", name: "IceCat", version_token: "icecat/", engine: "Gecko", engine_token: "gecko/", fallback: ""},
        {token: "thunderbird/", name: "Thunderbird", version_token: "thunderbird/", engine: "Gecko", engine_token: "gecko/", fallback: ""},
        {token: "msie ", name: "IE", version_token: "msie ", engine: "Trident", engine_token: "trident/", fallback: ""},
        {token: "trident/", name: "IE", version_token: "rv:", engine: "Trident", engine_token: "trident/", fallback: ""},
        {token: "konqueror/", name: "Konqueror", version_token: "konqueror/", engine: "KHTML", engine_token: "konqueror/", fallback: ""},
        // Nokia/Symbian browsers use the BrowserNG product token (and some
        // builds expose NokiaBrowser). Match them before the generic Safari
        // fallback because Symbian headers can also embed WebKit/Safari text.
        {token: "nokiabrowser/", name: "Nokia Browser", version_token: "nokiabrowser/", engine: "WebKit", engine_token: "applewebkit/", fallback: "version/"},
        {token: "browserng/", name: "Nokia Browser", version_token: "browserng/", engine: "WebKit", engine_token: "applewebkit/", fallback: "version/"},
        // Console browsers are checked before the generic Safari token because
        // real PlayStation and Nintendo headers also embed "Safari/" and would
        // otherwise be reported as Safari while their device class is console.
        // Concatenated product tokens such as "PlayStation5", "XboxOne", and
        // "NintendoSwitch" need their own rows because the generic console
        // tokens only match at a word boundary.
        {token: "playstation5", name: "PlayStation Browser", version_token: "playstation5/", engine: "WebKit", engine_token: "applewebkit/", fallback: "playstation5 "},
        {token: "playstation4", name: "PlayStation Browser", version_token: "playstation4/", engine: "WebKit", engine_token: "applewebkit/", fallback: "playstation4 "},
        {token: "playstation3", name: "PlayStation Browser", version_token: "playstation3/", engine: "WebKit", engine_token: "applewebkit/", fallback: "playstation3 "},
        {token: "playstationvita", name: "PlayStation Browser", version_token: "playstationvita/", engine: "WebKit", engine_token: "applewebkit/", fallback: "playstationvita "},
        {token: "xboxseriesx", name: "Xbox Browser", version_token: "xboxseriesx/", engine: "EdgeHTML", engine_token: "", fallback: ""},
        {token: "xboxseriess", name: "Xbox Browser", version_token: "xboxseriess/", engine: "EdgeHTML", engine_token: "", fallback: ""},
        {token: "xboxone", name: "Xbox Browser", version_token: "xboxone/", engine: "EdgeHTML", engine_token: "", fallback: ""},
        {token: "nintendoswitch", name: "Nintendo Browser", version_token: "nintendobrowser/", engine: "WebKit", engine_token: "applewebkit/", fallback: "version/"},
        {token: "nintendowiiu", name: "Nintendo Browser", version_token: "nintendobrowser/", engine: "WebKit", engine_token: "applewebkit/", fallback: "version/"},
        {token: "nintendowii", name: "Nintendo Browser", version_token: "nintendobrowser/", engine: "WebKit", engine_token: "applewebkit/", fallback: "version/"},
        {token: "nintendo3ds", name: "Nintendo Browser", version_token: "nintendobrowser/", engine: "WebKit", engine_token: "applewebkit/", fallback: "version/"},
        {token: "nintendodsi", name: "Nintendo Browser", version_token: "nintendobrowser/", engine: "WebKit", engine_token: "applewebkit/", fallback: "version/"},
        {token: "playstation", name: "PlayStation Browser", version_token: "playstation ", engine: "WebKit", engine_token: "applewebkit/", fallback: ""},
        {token: "xbox", name: "Xbox Browser", version_token: "xbox ", engine: "EdgeHTML", engine_token: "", fallback: ""},
        {token: "nintendo", name: "Nintendo Browser", version_token: "nintendobrowser/", engine: "WebKit", engine_token: "applewebkit/", fallback: "version/"},
        // BlackBerry 10 and legacy BlackBerry devices use the native BlackBerry
        // browser, but their headers also carry a generic "Safari/" token. Match
        // the BlackBerry product before the Safari fallback.
        {token: "bb10", name: "BlackBerry Browser", version_token: "version/", engine: "WebKit", engine_token: "applewebkit/", fallback: ""},
        {token: "blackberry", name: "BlackBerry Browser", version_token: "version/", engine: "WebKit", engine_token: "applewebkit/", fallback: ""},
        {token: "safari/", name: "Safari", version_token: "version/", engine: "WebKit", engine_token: "applewebkit/", fallback: "safari/"},
        {token: "lynx/", name: "Lynx", version_token: "lynx/", engine: "Unknown", engine_token: "", fallback: ""},
        {token: "w3m/", name: "w3m", version_token: "w3m/", engine: "Unknown", engine_token: "", fallback: ""},
        {token: "links (", name: "Links", version_token: "links (", engine: "Unknown", engine_token: "", fallback: ""}
    ]

    // Ordered operating-system tokens. iOS and Android are checked before
    // their underlying Darwin/Linux strings, and Chrome OS before Linux.
    constant WUA_OSES to [
        {token: "windows phone", name: "Windows Phone", version_token: "windows phone os ", fallback: "windows phone "},
        {token: "windows mobile", name: "Windows Mobile", version_token: "windows mobile ", fallback: ""},
        {token: "iemobile", name: "Windows Phone", version_token: "iemobile/", fallback: ""},
        {token: "ipad", name: "iOS", version_token: "cpu os ", fallback: "os "},
        {token: "iphone", name: "iOS", version_token: "cpu iphone os ", fallback: "os "},
        {token: "ipod", name: "iOS", version_token: "cpu iphone os ", fallback: "os "},
        {token: "cpu iphone os ", name: "iOS", version_token: "cpu iphone os ", fallback: ""},
        {token: "cpu os ", name: "iOS", version_token: "cpu os ", fallback: ""},
        // Apple Watch headers carry both "Watch OS" and the host "Mac OS X"
        // string. Check the wearable platform before macOS so the OS does not
        // appear to be a desktop.
        {token: "watch os", name: "watchOS", version_token: "watch os", fallback: "watchos"},
        {token: "watchos", name: "watchOS", version_token: "watchos", fallback: "watch os"},
        // KaiOS headers frequently carry an Android compatibility token before
        // the real KaiOS product token. Check the specific platform first.
        {token: "kaios", name: "KaiOS", version_token: "kaios/", fallback: "kaios "},
        {token: "android", name: "Android", version_token: "android ", fallback: "android/"},
        {token: "cros ", name: "Chrome OS", version_token: "cros ", fallback: ""},
        {token: "macintosh", name: "macOS", version_token: "mac os x ", fallback: ""},
        {token: "mac os x", name: "macOS", version_token: "mac os x ", fallback: ""},
        {token: "ubuntu", name: "Ubuntu", version_token: "ubuntu/", fallback: "ubuntu "},
        {token: "debian", name: "Debian", version_token: "debian/", fallback: "debian "},
        {token: "fedora", name: "Fedora", version_token: "fedora/", fallback: "fedora "},
        {token: "freebsd", name: "FreeBSD", version_token: "freebsd ", fallback: ""},
        {token: "openbsd", name: "OpenBSD", version_token: "openbsd ", fallback: ""},
        {token: "netbsd", name: "NetBSD", version_token: "netbsd ", fallback: ""},
        {token: "dragonfly", name: "DragonFly BSD", version_token: "dragonfly ", fallback: ""},
        {token: "sunos", name: "Solaris", version_token: "sunos ", fallback: ""},
        {token: "solaris", name: "Solaris", version_token: "solaris ", fallback: ""},
        {token: "aix ", name: "AIX", version_token: "aix ", fallback: ""},
        {token: "hp-ux", name: "HP-UX", version_token: "hp-ux ", fallback: ""},
        {token: "tizen", name: "Tizen", version_token: "tizen/", fallback: "tizen "},
        {token: "webos", name: "webOS", version_token: "webos/", fallback: "webos "},
        // LG television headers spell the platform "Web0S" with a zero.
        {token: "web0s", name: "webOS", version_token: "web0s/", fallback: "web0s "},
        {token: "hpwos", name: "webOS", version_token: "hpwos/", fallback: ""},
        {token: "blackberry", name: "BlackBerry", version_token: "version/", fallback: "blackberry "},
        {token: "bb10", name: "BlackBerry", version_token: "version/", fallback: ""},
        {token: "symbian", name: "Symbian", version_token: "symbian/", fallback: "symbian "},
        {token: "series60", name: "Symbian", version_token: "series60/", fallback: ""},
        {token: "windows nt ", name: "Windows", version_token: "windows nt ", fallback: ""},
        {token: "windows ", name: "Windows", version_token: "windows ", fallback: ""},
        {token: "linux", name: "Linux", version_token: "", fallback: ""},
        {token: "x11", name: "Linux", version_token: "", fallback: ""}
    ]

    to _wua_field(record, key, fallback)
        if is_record(record) then
            if key is in keys(record) then
                give back collections.field(record, key)
            end
        end
        give back fallback
    end

    constant WUA_ENCODED_ORIGINAL_PREFIX to "wuaenc:"

    // True when a character cannot appear literally in the public
    // original_input field: scanner/sanitizer controls and invisible Unicode,
    // markup/quote/script delimiters, and the escape marker itself.
    to _wua_original_char_needs_escape(character)
        if character is "%" or character is bytes.text([34]) or character is bytes.text([39]) or character is "<" or character is ">" or character is "&" or character is "$" or character is "|" or character is "{" or character is "}" or character is bytes.text([96]) or character is bytes.text([92]) then
            give back yes
        end
        if _wua_is_unsafe_char(character) then
            give back yes
        end
        give back no
    end

    // Encode hostile original input as a display-safe percent escape while
    // preserving ordinary headers byte-for-byte. This keeps lossless,
    // idempotent record reparsing without exposing raw controls/markup in the
    // public original_input field.
    to _wua_encode_original_input(value, safe_value)
        if not is_text(value) then
            give back ""
        end
        set wua_eo_text to _wua_cap_bytes(value, WUA_MAX_RAW)
        // _wua_sanitize_raw already detects controls, invisible Unicode, and
        // markup/quote/backslash delimiters. When it changed nothing and the
        // text does not collide with the encoding prefix, the value is already
        // safe and lexical parsing stays untouched.
        if safe_value is wua_eo_text and not starts_with(wua_eo_text, WUA_ENCODED_ORIGINAL_PREFIX) then
            give back wua_eo_text
        end
        // The public field must itself stay within WUA_MAX_RAW bytes, so cap
        // the post-expansion output as we build it. Truncate only on complete
        // character/escape groups so no partial %HH or UTF-8 sequence escapes.
        set wua_eo_out to []
        set wua_eo_size to length(bytes.from_text(WUA_ENCODED_ORIGINAL_PREFIX))
        set wua_eo_i to 0
        while wua_eo_i < length(wua_eo_text)
            set wua_eo_char to text.slice(wua_eo_text, wua_eo_i, 1)
            set wua_eo_group to []
            if _wua_original_char_needs_escape(wua_eo_char) then
                set wua_eo_bytes to bytes.from_text(wua_eo_char)
                set wua_eo_bi to 0
                while wua_eo_bi < length(wua_eo_bytes)
                    append("wua_eo_group", "%" + hex.encode([wua_eo_bytes[wua_eo_bi]]))
                    set wua_eo_bi to wua_eo_bi + 1
                end
            else
                append("wua_eo_group", wua_eo_char)
            end
            set wua_eo_group_size to 0
            for each wua_eo_token in wua_eo_group
                set wua_eo_group_size to wua_eo_group_size + length(bytes.from_text(wua_eo_token))
            end
            if wua_eo_size + wua_eo_group_size > WUA_MAX_RAW then
                give back WUA_ENCODED_ORIGINAL_PREFIX + text.join(wua_eo_out, "")
            end
            for each wua_eo_token in wua_eo_group
                append("wua_eo_out", wua_eo_token)
            end
            set wua_eo_size to wua_eo_size + wua_eo_group_size
            set wua_eo_i to wua_eo_i + 1
        end
        give back WUA_ENCODED_ORIGINAL_PREFIX + text.join(wua_eo_out, "")
    end

    to _wua_hex_nibble(character)
        set wua_hn_pos to text.index_of("0123456789abcdef", _wua_ascii_lower(character))
        if wua_hn_pos is nothing then
            give back nothing
        end
        give back wua_hn_pos
    end

    to _wua_decode_original_input(value)
        if not is_text(value) then
            give back ""
        end
        // Bound untrusted record input before scanning or expanding percent
        // escapes so a hostile original_input cannot drive unbounded work.
        set wua_do_text to _wua_cap_bytes(value, WUA_MAX_RAW)
        if not starts_with(wua_do_text, WUA_ENCODED_ORIGINAL_PREFIX) then
            give back wua_do_text
        end
        set wua_do_prefix_length to length(WUA_ENCODED_ORIGINAL_PREFIX)
        set wua_do_body to text.slice(wua_do_text, wua_do_prefix_length, length(wua_do_text) - wua_do_prefix_length)
        set wua_do_out to []
        set wua_do_i to 0
        set wua_do_limit to length(wua_do_body)
        while wua_do_i < wua_do_limit
            set wua_do_char to text.slice(wua_do_body, wua_do_i, 1)
            if wua_do_char is "%" and wua_do_i + 2 < wua_do_limit then
                set wua_do_high to _wua_hex_nibble(text.slice(wua_do_body, wua_do_i + 1, 1))
                set wua_do_low to _wua_hex_nibble(text.slice(wua_do_body, wua_do_i + 2, 1))
                if wua_do_high is not nothing and wua_do_low is not nothing then
                    append("wua_do_out", wua_do_high * 16 + wua_do_low)
                    set wua_do_i to wua_do_i + 3
                else
                    set wua_do_plain to bytes.from_text(wua_do_char)
                    for each wua_do_plain_byte in wua_do_plain
                        append("wua_do_out", wua_do_plain_byte)
                    end
                    set wua_do_i to wua_do_i + 1
                end
            else
                set wua_do_plain to bytes.from_text(wua_do_char)
                for each wua_do_plain_byte in wua_do_plain
                    append("wua_do_out", wua_do_plain_byte)
                end
                set wua_do_i to wua_do_i + 1
            end
        end
        // Reject malformed byte sequences instead of letting bytes.text raise
        // or propagating invalid UTF-8 into the parse pipeline.
        set wua_do_decoded to nothing
        try
            set wua_do_decoded to bytes.text(wua_do_out)
        catch wua_do_error
            give back ""
        end
        give back wua_do_decoded
    end

    // Accept either a raw header value or a record returned by parse_user_agent.
    to _wua_input(value)
        if is_text(value) then
            give back value
        end
        if is_record(value) then
            // Deterministic field precedence across every public helper:
            // original_input, user_agent, ua, raw, string. Prefer the canonical
            // input saved on parse records so reparsing a returned record is
            // lossless/idempotent even when display-safe fields had to replace
            // markup or control characters with spaces. A public original_input
            // value is percent-encoded when hostile. Fields that are absent,
            // non-text, or empty (including malformed escaped original_input)
            // fall through to the next key in this fixed order, independent of
            // record key iteration order.
            for each wua_input_key in ["original_input", "user_agent", "ua", "raw", "string"]
                if wua_input_key is in keys(value) then
                    set wua_input_value to collections.field(value, wua_input_key)
                    if wua_input_key is "original_input" then
                        set wua_input_value to _wua_decode_original_input(wua_input_value)
                    end
                    if is_text(wua_input_value) and wua_input_value is not "" then
                        give back wua_input_value
                    end
                end
            end
        end
        give back ""
    end

    // Longest codepoint-aligned prefix of value whose UTF-8 byte length fits
    // within limit. Binary search avoids quadratic prefix rebuilding and never
    // splits a multibyte character.
    to _wua_cap_bytes(value, limit)
        if not is_text(value) then
            give back ""
        end
        set wua_cb_text to value
        if length(wua_cb_text) > limit then
            set wua_cb_text to text.slice(wua_cb_text, 0, limit)
        end
        if length(bytes.from_text(wua_cb_text)) <= limit then
            give back wua_cb_text
        end
        set wua_cb_lo to 0
        set wua_cb_hi to length(wua_cb_text)
        while wua_cb_lo < wua_cb_hi
            set wua_cb_mid to floor((wua_cb_lo + wua_cb_hi + 1) / 2)
            set wua_cb_bytes to bytes.from_text(text.slice(wua_cb_text, 0, wua_cb_mid))
            if length(wua_cb_bytes) <= limit then
                set wua_cb_lo to wua_cb_mid
            else
                set wua_cb_hi to wua_cb_mid - 1
            end
        end
        give back text.slice(wua_cb_text, 0, wua_cb_lo)
    end

    // Native replace with an existence guard: hostile inputs rarely contain
    // every unsafe codepoint, and guarded checks avoid both repeated full-string
    // allocation and per-character interpreter loops.
    to _wua_replace_if_found(value, needle, replacement)
        if text.index_of(value, needle) is nothing then
            give back value
        end
        give back text.replace(value, needle, replacement)
    end

    // Replace characters that behave as separators: C0/C1 controls, DEL, and
    // Unicode line/paragraph separators. HTAB is included because RFC 9110
    // optional whitespace is equivalent to a single space.
    to _wua_replace_scan_separators(value)
        set wua_rs_out to value
        set wua_rs_ascii to length(bytes.from_text(value)) is length(value)
        set wua_rs_code to 0
        while wua_rs_code < 32
            set wua_rs_marker to bytes.text([wua_rs_code])
            if text.index_of(wua_rs_out, wua_rs_marker) is not nothing then
                set wua_rs_out to text.replace(wua_rs_out, wua_rs_marker, " ")
            end
            set wua_rs_code to wua_rs_code + 1
        end
        set wua_rs_del to bytes.text([127])
        if text.index_of(wua_rs_out, wua_rs_del) is not nothing then
            set wua_rs_out to text.replace(wua_rs_out, wua_rs_del, " ")
        end
        if not wua_rs_ascii then
            set wua_rs_c1 to 128
            while wua_rs_c1 <= 159
                set wua_rs_marker to bytes.text([194, wua_rs_c1])
                if text.index_of(wua_rs_out, wua_rs_marker) is not nothing then
                    set wua_rs_out to text.replace(wua_rs_out, wua_rs_marker, " ")
                end
                set wua_rs_c1 to wua_rs_c1 + 1
            end
            // Normalize every Unicode space class to ASCII space so token
            // boundaries, model extraction, and URL masking all see the same
            // separator as an ordinary HTTP optional whitespace.
            set wua_rs_markers to [
                bytes.text([194, 160]),       // U+00A0 NBSP
                bytes.text([225, 154, 128]),  // U+1680 Ogham space
                bytes.text([226, 128, 128]),  // U+2000 en quad
                bytes.text([226, 128, 129]),  // U+2001 em quad
                bytes.text([226, 128, 130]),  // U+2002 en space
                bytes.text([226, 128, 131]),  // U+2003 em space
                bytes.text([226, 128, 132]),  // U+2004 three-per-em
                bytes.text([226, 128, 133]),  // U+2005 four-per-em
                bytes.text([226, 128, 134]),  // U+2006 six-per-em
                bytes.text([226, 128, 135]),  // U+2007 figure space
                bytes.text([226, 128, 136]),  // U+2008 punctuation space
                bytes.text([226, 128, 137]),  // U+2009 thin space
                bytes.text([226, 128, 138]),  // U+200A hair space
                bytes.text([226, 128, 168]),  // U+2028 line separator
                bytes.text([226, 128, 169]),  // U+2029 paragraph separator
                bytes.text([226, 128, 175]),  // U+202F narrow NBSP
                bytes.text([226, 129, 159]),  // U+205F medium math space
                bytes.text([227, 128, 128])   // U+3000 ideographic space
            ]
            for each wua_rs_marker in wua_rs_markers
                if text.index_of(wua_rs_out, wua_rs_marker) is not nothing then
                    set wua_rs_out to text.replace(wua_rs_out, wua_rs_marker, " ")
                end
            end
        end
        give back wua_rs_out
    end

    // Replace or remove every invisible/spoofing codepoint: controls, C1, soft
    // hyphen, Arabic letter mark, Mongolian vowel separator, bidi/zero-width
    // marks, invisible math operators, BOM, variation selectors, and Unicode
    // tag characters.
    to _wua_replace_unsafe_unicode(value, replacement, keep_tab)
        if not is_text(value) or value is "" then
            give back ""
        end
        set wua_ru_ascii to length(bytes.from_text(value)) is length(value)
        if wua_ru_ascii then
            set wua_ru_out to value
            set wua_ru_code to 0
            while wua_ru_code < 32
                if not (keep_tab and wua_ru_code is 9) then
                    set wua_ru_marker to bytes.text([wua_ru_code])
                    if text.index_of(wua_ru_out, wua_ru_marker) is not nothing then
                        set wua_ru_out to text.replace(wua_ru_out, wua_ru_marker, replacement)
                    end
                end
                set wua_ru_code to wua_ru_code + 1
            end
            set wua_ru_del to bytes.text([127])
            if text.index_of(wua_ru_out, wua_ru_del) is not nothing then
                set wua_ru_out to text.replace(wua_ru_out, wua_ru_del, replacement)
            end
            give back wua_ru_out
        end
        // Single linear pass for non-ASCII input: check each codepoint against
        // the same byte-range classifier instead of running 400+ full-string
        // marker scans.
        set wua_ru_chars to []
        set wua_ru_i to 0
        set wua_ru_limit to length(value)
        set wua_ru_tab to bytes.text([9])
        while wua_ru_i < wua_ru_limit
            set wua_ru_char to text.slice(value, wua_ru_i, 1)
            if _wua_is_unsafe_char(wua_ru_char) and not (keep_tab and wua_ru_char is wua_ru_tab) then
                append("wua_ru_chars", replacement)
            else
                append("wua_ru_chars", wua_ru_char)
            end
            set wua_ru_i to wua_ru_i + 1
        end
        give back text.join(wua_ru_chars, "")
    end

    // Bounded view of the input used for every token scan and model lookup.
    // Keeping the byte-aware limit here means all public helpers inherit the
    // same guard. Native guarded replacements avoid per-character interpreter
    // loops and repeated string concatenation.
    to _wua_scan_raw(value)
        set wua_scan_text to _wua_cap_bytes(_wua_input(value), WUA_MAX_SCAN)
        set wua_scan_text to _wua_replace_scan_separators(wua_scan_text)
        set wua_scan_quote to bytes.text([34])
        if text.index_of(wua_scan_text, wua_scan_quote) is not nothing then
            set wua_scan_text to text.replace(wua_scan_text, wua_scan_quote, " ")
        end
        set wua_scan_squote to bytes.text([39])
        if text.index_of(wua_scan_text, wua_scan_squote) is not nothing then
            set wua_scan_text to text.replace(wua_scan_text, wua_scan_squote, " ")
        end
        give back wua_scan_text
    end

    // Token-scan view of invisible Unicode. Scan separators have already
    // become spaces; remaining invisible/bidi/variation/tag marks become
    // spaces too so they cannot split or join tokens in surprising ways.
    // Model extraction uses _wua_scan_raw instead, where sanitization removes
    // invisible marks without inserting a gap.
    to _wua_neutralize_scan_unicode(value)
        if not is_text(value) or value is "" then
            give back value
        end
        if length(bytes.from_text(value)) is length(value) then
            give back value
        end
        set wua_ns_chars to []
        set wua_ns_i to 0
        set wua_ns_limit to length(value)
        while wua_ns_i < wua_ns_limit
            set wua_ns_char to text.slice(value, wua_ns_i, 1)
            if _wua_is_unsafe_char(wua_ns_char) then
                append("wua_ns_chars", " ")
            else
                append("wua_ns_chars", wua_ns_char)
            end
            set wua_ns_i to wua_ns_i + 1
        end
        give back text.join(wua_ns_chars, "")
    end

    // Character-aligned URL-detection view: invisible Unicode marks become a
    // neutral label character instead of a space so they can neither split a
    // URL segment into a fresh token boundary nor break dotted-host detection.
    // The caller masks the original text using offsets from this view, then
    // neutralizes invisible marks to spaces only after URL spans are removed.
    to _wua_url_detect_view(value)
        if not is_text(value) or value is "" then
            give back value
        end
        if length(bytes.from_text(value)) is length(value) then
            if text.index_of(value, bytes.text([92])) is nothing then
                give back value
            end
            // Windows/backslash paths are URL path context just like '/'.
            give back text.replace(value, bytes.text([92]), "/")
        end
        set wua_udv_chars to []
        set wua_udv_i to 0
        set wua_udv_limit to length(value)
        while wua_udv_i < wua_udv_limit
            set wua_udv_char to text.slice(value, wua_udv_i, 1)
            if _wua_is_unsafe_char(wua_udv_char) then
                append("wua_udv_chars", "a")
            else if wua_udv_char is bytes.text([92]) then
                append("wua_udv_chars", "/")
            else
                append("wua_udv_chars", wua_udv_char)
            end
            set wua_udv_i to wua_udv_i + 1
        end
        give back text.join(wua_udv_chars, "")
    end

    // Single offset-preserving normalized view used by both token detection
    // and raw-slice model extraction: ASCII lowercase, URL masking, and unsafe
    // Unicode neutralization each preserve one-character offsets into raw.
    to _wua_aligned_token_view(scan_text)
        set wua_atv_lower to _wua_ascii_lower(scan_text)
        set wua_atv_masked to _wua_mask_urls(wua_atv_lower)
        give back _wua_neutralize_scan_unicode(wua_atv_masked)
    end

    to _wua_token_lower(scan_text)
        give back _wua_aligned_token_view(scan_text)
    end

    to _wua_lower(value)
        give back _wua_token_lower(_wua_scan_raw(value))
    end

    // True for C0/C1 controls, DEL, soft hyphen, Arabic letter mark, bidi and
    // zero-width marks, invisible math operators, Mongolian vowel separator,
    // line/paragraph separators, variation selectors, BOM, and Unicode tag
    // characters. Used by scan, raw, and model sanitizers so hostile headers
    // cannot forge log lines, hide tokens, or inject tag payloads.
    to _wua_is_unsafe_char(character)
        if character is "" then
            give back no
        end
        set wua_iu_bytes to bytes.from_text(character)
        set wua_iu_len to length(wua_iu_bytes)
        if wua_iu_len is 0 then
            give back no
        end
        set wua_iu_first to wua_iu_bytes[0]
        if wua_iu_first < 32 or wua_iu_first is 127 then
            give back yes
        end
        if wua_iu_first is 194 and wua_iu_len >= 2 then
            set wua_iu_second to wua_iu_bytes[1]
            if wua_iu_second >= 128 and wua_iu_second <= 159 then
                give back yes
            end
            if wua_iu_second is 173 then
                give back yes
            end
        end
        if wua_iu_first is 205 and wua_iu_len >= 2 then
            if wua_iu_bytes[1] is 143 then
                give back yes
            end
        end
        if wua_iu_first is 216 and wua_iu_len >= 2 then
            set wua_iu_b1 to wua_iu_bytes[1]
            if (wua_iu_b1 >= 128 and wua_iu_b1 <= 133) or wua_iu_b1 is 156 then
                give back yes
            end
        end
        if wua_iu_first is 219 and wua_iu_len >= 2 then
            if wua_iu_bytes[1] is 157 then
                give back yes
            end
        end
        if wua_iu_first is 220 and wua_iu_len >= 2 then
            if wua_iu_bytes[1] is 143 then
                give back yes
            end
        end
        if wua_iu_first is 224 and wua_iu_len >= 3 then
            set wua_iu_b1 to wua_iu_bytes[1]
            set wua_iu_b2 to wua_iu_bytes[2]
            if wua_iu_b1 is 162 and (wua_iu_b2 is 144 or wua_iu_b2 is 145) then
                give back yes
            end
            if wua_iu_b1 is 163 and wua_iu_b2 is 162 then
                give back yes
            end
        end
        if wua_iu_first is 225 and wua_iu_len >= 3 then
            set wua_iu_b1 to wua_iu_bytes[1]
            set wua_iu_b2 to wua_iu_bytes[2]
            if wua_iu_b1 is 133 and (wua_iu_b2 is 159 or wua_iu_b2 is 160) then
                give back yes
            end
            if wua_iu_b1 is 158 and (wua_iu_b2 is 180 or wua_iu_b2 is 181) then
                give back yes
            end
            if wua_iu_b1 is 160 and wua_iu_b2 >= 139 and wua_iu_b2 <= 143 then
                give back yes
            end
        end
        if wua_iu_first is 227 and wua_iu_len >= 3 then
            if wua_iu_bytes[1] is 133 and wua_iu_bytes[2] is 164 then
                give back yes
            end
        end
        if wua_iu_first is 226 and wua_iu_len >= 3 then
            set wua_iu_b1 to wua_iu_bytes[1]
            set wua_iu_b2 to wua_iu_bytes[2]
            if wua_iu_b1 is 128 then
                if (wua_iu_b2 >= 139 and wua_iu_b2 <= 143) or (wua_iu_b2 >= 168 and wua_iu_b2 <= 174) then
                    give back yes
                end
            end
            if wua_iu_b1 is 129 then
                if wua_iu_b2 >= 160 and wua_iu_b2 <= 175 then
                    give back yes
                end
            end
        end
        if wua_iu_first is 239 and wua_iu_len >= 3 then
            set wua_iu_b1 to wua_iu_bytes[1]
            set wua_iu_b2 to wua_iu_bytes[2]
            if wua_iu_b1 is 187 and wua_iu_b2 is 191 then
                give back yes
            end
            if wua_iu_b1 is 184 and wua_iu_b2 >= 128 and wua_iu_b2 <= 143 then
                give back yes
            end
            if wua_iu_b1 is 190 and wua_iu_b2 is 160 then
                give back yes
            end
            if wua_iu_b1 is 191 and wua_iu_b2 >= 176 and wua_iu_b2 <= 187 then
                give back yes
            end
        end
        if wua_iu_first is 240 and wua_iu_len >= 4 then
            set wua_iu_b1 to wua_iu_bytes[1]
            set wua_iu_b2 to wua_iu_bytes[2]
            set wua_iu_b3 to wua_iu_bytes[3]
            if wua_iu_b1 is 145 and wua_iu_b2 is 130 and wua_iu_b3 is 189 then
                give back yes
            end
            if wua_iu_b1 is 145 and wua_iu_b2 is 131 and wua_iu_b3 is 141 then
                give back yes
            end
            if wua_iu_b1 is 147 and wua_iu_b2 is 144 and wua_iu_b3 >= 176 then
                give back yes
            end
            if wua_iu_b1 is 147 and wua_iu_b2 is 145 and wua_iu_b3 <= 159 then
                give back yes
            end
            if wua_iu_b1 is 155 and wua_iu_b2 is 178 and wua_iu_b3 >= 160 and wua_iu_b3 <= 163 then
                give back yes
            end
            if wua_iu_b1 is 157 and wua_iu_b2 is 133 and wua_iu_b3 >= 179 and wua_iu_b3 <= 186 then
                give back yes
            end
        end
        // U+E0000-U+E0FFF (tags U+E0000-U+E007F, variation selectors
        // supplement U+E0100-U+E01EF, and the default-ignorable reserved
        // remainder of that range).
        if wua_iu_first is 243 and wua_iu_len >= 4 then
            if wua_iu_bytes[1] is 160 then
                give back yes
            end
        end
        give back no
    end

    // In device models, ASCII controls/space and every Unicode space/line/
    // paragraph separator become ASCII spaces, while bidi and zero-width
    // marks are removed without leaving a gap. This includes NBSP, Ogham
    // space, En/Em quad through Hair space, narrow NBSP, medium mathematical
    // space, ideographic space, and U+2028/U+2029.
    to _wua_is_model_space_char(character)
        if character is "" then
            give back no
        end
        set wua_ims_bytes to bytes.from_text(character)
        if length(wua_ims_bytes) is 0 then
            give back no
        end
        set wua_ims_first to wua_ims_bytes[0]
        if wua_ims_first < 32 or wua_ims_first is 127 then
            give back yes
        end
        if wua_ims_first is 194 and length(wua_ims_bytes) >= 2 then
            set wua_ims_second to wua_ims_bytes[1]
            if wua_ims_second >= 128 and wua_ims_second <= 159 then
                give back yes
            end
        end
        if wua_ims_first is 194 and length(wua_ims_bytes) >= 2 then
            if wua_ims_bytes[1] is 160 then
                give back yes
            end
        end
        if wua_ims_first is 225 and length(wua_ims_bytes) >= 3 then
            // U+1680 OGHAM SPACE MARK (E1 9A 80)
            if wua_ims_bytes[1] is 154 and wua_ims_bytes[2] is 128 then
                give back yes
            end
        end
        if wua_ims_first is 226 and length(wua_ims_bytes) >= 3 then
            set wua_ims_second to wua_ims_bytes[1]
            set wua_ims_third to wua_ims_bytes[2]
            // U+2000..U+200A (E2 80 80..8A), U+2028/U+2029 (E2 80 A8/A9),
            // and U+202F NARROW NO-BREAK SPACE (E2 80 AF).
            if wua_ims_second is 128 and wua_ims_third >= 128 and wua_ims_third <= 138 then
                give back yes
            end
            if wua_ims_second is 128 and wua_ims_third is 168 then
                give back yes
            end
            if wua_ims_second is 128 and wua_ims_third is 169 then
                give back yes
            end
            if wua_ims_second is 128 and wua_ims_third is 175 then
                give back yes
            end
            // U+205F MEDIUM MATHEMATICAL SPACE (E2 81 9F)
            if wua_ims_second is 129 and wua_ims_third is 159 then
                give back yes
            end
        end
        if wua_ims_first is 227 and length(wua_ims_bytes) >= 3 then
            // U+3000 IDEOGRAPHIC SPACE (E3 80 80)
            if wua_ims_bytes[1] is 128 and wua_ims_bytes[2] is 128 then
                give back yes
            end
        end
        if text.index_of(WUA_MODEL_SPACE_UNICODE, character) is not nothing then
            give back yes
        end
        give back no
    end

    // Markup/control-safe echo copy of the raw header. One-for-one
    // replacement keeps the output character count aligned with the
    // byte-capped input while neutralising controls (including HTAB so raw
    // fields cannot inject tab-delimited log columns), invisible marks, bidi,
    // variation selectors, tag characters, and HTML/script breakout
    // characters (quotes, angle brackets, ampersand, dollar, pipe, braces,
    // backtick, and backslash). This is a display/log echo only: it is NOT
    // safe as a shell argument, path segment, or unescaped HTML attribute.
    // Use the exported strict context helpers shell_quote,
    // safe_path_segment, html_attribute_escape, csv_quote, and logfmt_quote
    // for those contexts.
    to _wua_sanitize_raw(value)
        if not is_text(value) then
            give back ""
        end
        set wua_sr_clean to _wua_cap_bytes(value, WUA_MAX_RAW)
        set wua_sr_clean to _wua_replace_unsafe_unicode(wua_sr_clean, " ", no)
        for each wua_sr_bad in [bytes.text([34]), bytes.text([39]), "<", ">", "&", "$", "|", "{", "}", bytes.text([96]), bytes.text([92])]
            if text.index_of(wua_sr_clean, wua_sr_bad) is not nothing then
                set wua_sr_clean to text.replace(wua_sr_clean, wua_sr_bad, " ")
            end
        end
        give back wua_sr_clean
    end

    to _wua_is_digit(character)
        if character is "" then
            give back no
        end
        give back text.index_of(WUA_DIGITS, character) is not nothing
    end

    to _wua_is_numeric_label(value)
        if not is_text(value) or value is "" then
            give back no
        end
        set wua_inl_i to 0
        while wua_inl_i < length(value)
            if not _wua_is_digit(text.slice(value, wua_inl_i, 1)) then
                give back no
            end
            set wua_inl_i to wua_inl_i + 1
        end
        give back yes
    end

    to _wua_has_ascii_digit(value)
        if not is_text(value) then
            give back no
        end
        set wua_had_i to 0
        while wua_had_i < length(value)
            if _wua_is_digit(text.slice(value, wua_had_i, 1)) then
                give back yes
            end
            set wua_had_i to wua_had_i + 1
        end
        give back no
    end

    to _wua_has_ascii_letter(value)
        if not is_text(value) then
            give back no
        end
        set wua_hal_lower to _wua_ascii_lower(value)
        set wua_hal_i to 0
        while wua_hal_i < length(wua_hal_lower)
            if text.contains("abcdefghijklmnopqrstuvwxyz", text.slice(wua_hal_lower, wua_hal_i, 1)) then
                give back yes
            end
            set wua_hal_i to wua_hal_i + 1
        end
        give back no
    end

    // Host-label character and letter predicates used by dotted-host URL
    // masking. Every non-ASCII codepoint is treated as an IDN label character
    // (and as a letter) so an accented/CJK label next to a dot cannot defeat
    // host detection and expose parenthesized path decoys.
    to _wua_is_host_label_char(character)
        if not is_text(character) or character is "" then
            give back no
        end
        if text.contains("abcdefghijklmnopqrstuvwxyz0123456789-_", character) then
            give back yes
        end
        if length(bytes.from_text(character)) > 1 then
            give back yes
        end
        give back no
    end

    to _wua_has_host_letter(value)
        if not is_text(value) or value is "" then
            give back no
        end
        set wua_hhl_lower to _wua_ascii_lower(value)
        set wua_hhl_i to 0
        while wua_hhl_i < length(wua_hhl_lower)
            set wua_hhl_char to text.slice(wua_hhl_lower, wua_hhl_i, 1)
            if text.contains("abcdefghijklmnopqrstuvwxyz", wua_hhl_char) then
                give back yes
            end
            if length(bytes.from_text(wua_hhl_char)) > 1 then
                give back yes
            end
            set wua_hhl_i to wua_hhl_i + 1
        end
        give back no
    end

    // Read the first version-looking token after a marker. Whitespace and the
    // common separators '/', ':', '=', '-', '_', '(' and ';' are skipped. If a
    // non-numeric word such as the CPU name in a CrOS UA appears first, that
    // word is skipped and the next token is tried.
    to _wua_version_after(lower, token)
        if token is "" then
            give back ""
        end
        // Locate the version token with the same word-boundary and URL-path
        // guards used for product detection. A raw substring lookup would let
        // an embedded decoy such as "XChrome/999 Chrome/120.0" supply the
        // version while the browser name comes from the real token.
        set wua_ver_pos to _wua_find_browser_token(lower, token)
        if wua_ver_pos is nothing then
            give back ""
        end
        give back _wua_version_scan(lower, wua_ver_pos + length(token))
    end

    // Extract a version starting at a known product-token boundary. Callers
    // that already located a real token use this so a similar token inside a
    // URL path cannot supply the version by appearing earlier in the header.
    to _wua_version_scan(lower, start)
        set wua_vs_index to start
        set wua_vs_guard to 0
        set wua_vs_lower_length to length(lower)
        while wua_vs_index < wua_vs_lower_length and wua_vs_guard < 12
            set wua_vs_char to text.slice(lower, wua_vs_index, 1)
            if _wua_is_digit(wua_vs_char) then
                // Scan the bounded allowed-character run by index, then slice
                // once and trim trailing separators from the end. This is
                // linear and never builds a growing string per character.
                set wua_vs_start to wua_vs_index
                set wua_vs_count to 0
                while wua_vs_index < wua_vs_lower_length and wua_vs_count < WUA_MAX_VERSION
                    set wua_vs_char to text.slice(lower, wua_vs_index, 1)
                    if _wua_is_digit(wua_vs_char) or wua_vs_char is "." or wua_vs_char is "_" or wua_vs_char is "-" or wua_vs_char is "+" or text.contains("abcdefghijklmnopqrstuvwxyz", wua_vs_char) then
                        set wua_vs_index to wua_vs_index + 1
                        set wua_vs_count to wua_vs_count + 1
                    else
                        break
                    end
                end
                set wua_vs_end to wua_vs_index
                while wua_vs_end > wua_vs_start
                    set wua_vs_tail to text.slice(lower, wua_vs_end - 1, 1)
                    if wua_vs_tail is "." or wua_vs_tail is "_" or wua_vs_tail is "-" or wua_vs_tail is "+" then
                        set wua_vs_end to wua_vs_end - 1
                    else
                        break
                    end
                end
                if wua_vs_end > wua_vs_start then
                    set wua_vs_output to text.slice(lower, wua_vs_start, wua_vs_end - wua_vs_start)
                    give back text.replace(wua_vs_output, "_", ".")
                end
            end
            if wua_vs_char is " " or wua_vs_char is "/" or wua_vs_char is ":" or wua_vs_char is "=" or wua_vs_char is "-" or wua_vs_char is "_" or wua_vs_char is "+" or wua_vs_char is "(" or wua_vs_char is ";" or wua_vs_char is ")" or wua_vs_char is "," then
                // Consume a whole contiguous separator/whitespace run at once.
                // Long harmless padding such as Chrome/           120.0 must
                // not exhaust the 12-attempt guard one character at a time.
                while wua_vs_index < wua_vs_lower_length
                    set wua_vs_sep to text.slice(lower, wua_vs_index, 1)
                    if wua_vs_sep is " " or wua_vs_sep is "/" or wua_vs_sep is ":" or wua_vs_sep is "=" or wua_vs_sep is "-" or wua_vs_sep is "_" or wua_vs_sep is "+" or wua_vs_sep is "(" or wua_vs_sep is ";" or wua_vs_sep is ")" or wua_vs_sep is "," then
                        set wua_vs_index to wua_vs_index + 1
                    else
                        break
                    end
                end
            else
                while wua_vs_index < wua_vs_lower_length
                    set wua_vs_char to text.slice(lower, wua_vs_index, 1)
                    if wua_vs_char is " " or wua_vs_char is ")" or wua_vs_char is ";" or wua_vs_char is "(" or wua_vs_char is "," then
                        break
                    end
                    set wua_vs_index to wua_vs_index + 1
                end
                set wua_vs_guard to wua_vs_guard + 1
            end
        end
        give back ""
    end

    to _wua_version_token(lower, primary, fallback)
        set wua_vt_value to _wua_version_after(lower, primary)
        if wua_vt_value is "" and fallback is not "" then
            set wua_vt_value to _wua_version_after(lower, fallback)
        end
        give back wua_vt_value
    end

    to _wua_version_part(version, index)
        if not is_text(version) then
            give back ""
        end
        if version is "" or index < 0 then
            give back ""
        end
        // Find the requested dot-delimited part with a bounded index scan and
        // one slice; no per-character string/list construction.
        set wua_vp_part to 0
        set wua_vp_start to 0
        set wua_vp_i to 0
        set wua_vp_limit to length(version)
        if wua_vp_limit > WUA_MAX_VERSION then
            set wua_vp_limit to WUA_MAX_VERSION
        end
        while wua_vp_i < wua_vp_limit
            if text.slice(version, wua_vp_i, 1) is "." then
                if wua_vp_part is index then
                    give back text.slice(version, wua_vp_start, wua_vp_i - wua_vp_start)
                end
                set wua_vp_part to wua_vp_part + 1
                set wua_vp_start to wua_vp_i + 1
            end
            set wua_vp_i to wua_vp_i + 1
        end
        if wua_vp_part is index then
            give back text.slice(version, wua_vp_start, wua_vp_limit - wua_vp_start)
        end
        give back ""
    end

    // ASCII-only lowercasing preserves a one-to-one character mapping with
    // the original text. Full Unicode lowercase can expand characters (for
    // example U+0130) or fold homoglyphs such as Kelvin sign U+212A to ASCII
    // "k", which would violate the ASCII token invariant and shift offsets.
    to _wua_ascii_lower(value)
        set wua_al_fast to lowercase(value)
        if wua_al_fast is value then
            give back value
        end
        // Pure ASCII has a one-to-one lowercase mapping, so the native fast
        // path is safe without any homoglyph or expansion risk.
        if length(bytes.from_text(value)) is length(value) then
            give back wua_al_fast
        end
        set wua_al_upper to "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
        set wua_al_lower_chars to "abcdefghijklmnopqrstuvwxyz"
        set wua_al_parts to []
        set wua_al_i to 0
        set wua_al_length to length(value)
        while wua_al_i < wua_al_length
            set wua_al_char to text.slice(value, wua_al_i, 1)
            set wua_al_pos to text.index_of(wua_al_upper, wua_al_char)
            if wua_al_pos is not nothing then
                set wua_al_char to text.slice(wua_al_lower_chars, wua_al_pos, 1)
            end
            set wua_al_parts to push(wua_al_parts, wua_al_char)
            set wua_al_i to wua_al_i + 1
        end
        give back text.join(wua_al_parts, "")
    end

    to _wua_has_any(lower, tokens)
        for each wua_any_token in tokens
            if text.contains(lower, wua_any_token) then
                give back yes
            end
        end
        give back no
    end

    to _wua_is_token_edge(character)
        if character is "" then
            give back yes
        end
        if text.contains("abcdefghijklmnopqrstuvwxyz0123456789", character) then
            give back no
        end
        give back yes
    end

    // Product-prefix boundary. Relative paths and punctuation-prefixed runs
    // such as "../../aftm", "/roku", "foo/aftm", or "x-aftm" are not product
    // starts. Only the start of the header or the same delimiters accepted by
    // _wua_token_at may precede a product/model prefix token.
    to _wua_is_product_boundary(character)
        if character is "" or character is " " or character is "(" or character is ";" or character is "," or character is "[" then
            give back yes
        end
        give back no
    end

    // A slash-qualified product token followed by userinfo/email text such as
    // "chrome/120@example.com" must not be harvested from a URL authority.
    // Precompute, once per scan view, whether each character index has an '@'
    // before the next field/segment delimiter (space, ';', ','). This keeps
    // repeated candidate checks O(1) and avoids quadratic tail rescans on
    // hostile headers such as many "(chrome/" prefixes followed by '@'.
    // Grouping punctuation is still scanned through so a crafted
    // "token/(x@host)" or "token/123)@host" tail cannot smuggle an authority.
    // Legitimate trailing-slash probes such as "Chrome/" and "Chrome////"
    // keep their existing behavior because their tails hit a delimiter/end
    // without '@'.
    to _wua_slash_tail_flags(lower)
        set wua_stf_flags to []
        set wua_stf_has_at to no
        set wua_stf_i to length(lower)
        while wua_stf_i > 0
            set wua_stf_i to wua_stf_i - 1
            set wua_stf_char to text.slice(lower, wua_stf_i, 1)
            if wua_stf_char is " " or wua_stf_char is ";" or wua_stf_char is "," then
                set wua_stf_has_at to no
                append("wua_stf_flags", "0")
            else
                if wua_stf_char is "@" then
                    set wua_stf_has_at to yes
                end
                if wua_stf_has_at then
                    append("wua_stf_flags", "1")
                else
                    append("wua_stf_flags", "0")
                end
            end
        end
        give back text.join(reverse(wua_stf_flags), "")
    end

    to _wua_slash_tail_has_at(lower, start)
        set wua_st_i to start
        set wua_st_limit to length(lower)
        while wua_st_i < wua_st_limit
            set wua_st_char to text.slice(lower, wua_st_i, 1)
            if wua_st_char is "@" then
                give back yes
            end
            // Only field/segment delimiters terminate the slash tail. Grouping
            // punctuation such as '(' or ')' is scanned through so a crafted
            // "token/(x@host)" or "token/123)@host" tail cannot smuggle an
            // authority past the check.
            if wua_st_char is " " or wua_st_char is ";" or wua_st_char is "," then
                give back no
            end
            set wua_st_i to wua_st_i + 1
        end
        give back no
    end

    to _wua_slash_tail_has_at_cached(lower, flags, start)
        if flags is nothing then
            give back _wua_slash_tail_has_at(lower, start)
        end
        if start < 0 or start >= length(flags) then
            give back no
        end
        give back text.slice(flags, start, 1) is "1"
    end

    // Only build the cached suffix table when repeated candidate occurrences
    // of this token can actually trigger a slash-tail check. Ordinary tokens
    // and single occurrences keep the bounded direct scan with zero overhead.
    to _wua_positions_need_slash_flags(lower, token, positions)
        if length(positions) <= 1 or token is "" then
            give back no
        end
        set wua_pns_last to text.slice(token, length(token) - 1, 1)
        if wua_pns_last is "/" then
            give back yes
        end
        if _wua_is_token_edge(wua_pns_last) then
            give back no
        end
        set wua_pns_i to 0
        while wua_pns_i < length(positions)
            set wua_pns_end to positions[wua_pns_i] + length(token)
            if wua_pns_end < length(lower) then
                if text.slice(lower, wua_pns_end, 1) is "/" then
                    give back yes
                end
            end
            set wua_pns_i to wua_pns_i + 1
        end
        give back no
    end

    to _wua_token_suffix_ok(lower, token, index, flags)
        set wua_ta_end to index + length(token)
        set wua_ta_last to text.slice(token, length(token) - 1, 1)
        if wua_ta_last is "/" then
            if _wua_slash_tail_has_at_cached(lower, flags, wua_ta_end) then
                give back no
            end
            give back yes
        end
        if _wua_is_token_edge(wua_ta_last) then
            give back yes
        end
        if wua_ta_end >= length(lower) then
            give back yes
        end
        set wua_ta_after to text.slice(lower, wua_ta_end, 1)
        if wua_ta_after is "/" or wua_ta_after is " " or wua_ta_after is ";" or wua_ta_after is ")" or wua_ta_after is "," or wua_ta_after is "]" or wua_ta_after is "-" then
            if wua_ta_after is "/" and _wua_slash_tail_has_at_cached(lower, flags, wua_ta_end) then
                give back no
            end
            give back yes
        end
        give back no
    end

    // Product token boundary. A slash before a token is rejected so relative
    // paths such as "/safari/605.1.15" or "cdn/chrome/120.0.0.0" cannot spoof
    // a product. Known vendor-qualified browser tokens are handled explicitly
    // by _wua_token_at_vendor_slash in _wua_find_browser_token.
    to _wua_token_at(lower, token, index, flags)
        if index > 0 then
            set wua_ta_before to text.slice(lower, index - 1, 1)
            if wua_ta_before is not " " and wua_ta_before is not "(" and wua_ta_before is not ";" and wua_ta_before is not "," and wua_ta_before is not "[" then
                give back no
            end
        end
        give back _wua_token_suffix_ok(lower, token, index, flags)
    end

    to _wua_is_vendor_slash_prefix(lower, index)
        if index <= 1 then
            give back no
        end
        if text.slice(lower, index - 1, 1) is not "/" then
            give back no
        end
        set wua_vsp_start to index - 1
        while wua_vsp_start > 0
            set wua_vsp_char to text.slice(lower, wua_vsp_start - 1, 1)
            if wua_vsp_char is " " or wua_vsp_char is "(" or wua_vsp_char is ";" or wua_vsp_char is "," or wua_vsp_char is "[" or wua_vsp_char is "/" then
                break
            end
            set wua_vsp_start to wua_vsp_start - 1
        end
        // The vendor token itself must begin at a real product boundary.
        // Breaking at an earlier slash (for example "evil/xiaomi/chrome/")
        // would let a relative path smuggle a vendor-qualified product token
        // past the URL/relative-path guards.
        if wua_vsp_start > 0 then
            set wua_vsp_prev to text.slice(lower, wua_vsp_start - 1, 1)
            if wua_vsp_prev is "/" then
                give back no
            end
        end
        set wua_vsp_vendor to text.slice(lower, wua_vsp_start, index - 1 - wua_vsp_start)
        for each wua_vsp_name in ["xiaomi", "huawei", "honor", "samsung", "oppo", "vivo", "redmi", "oneplus", "realme", "motorola", "nokia", "sony", "lg", "lenovo", "asus", "htc", "amazon", "google", "meizu", "zte", "tecno", "infinix", "itel", "nothing"]
            if wua_vsp_vendor is wua_vsp_name then
                give back yes
            end
        end
        give back no
    end

    to _wua_token_at_vendor_slash(lower, token, index, flags)
        if index > 0 then
            set wua_tav_before to text.slice(lower, index - 1, 1)
            if wua_tav_before is "/" then
                if not _wua_is_vendor_slash_prefix(lower, index) then
                    give back no
                end
            else if wua_tav_before is not " " and wua_tav_before is not "(" and wua_tav_before is not ";" and wua_tav_before is not "," and wua_tav_before is not "[" then
                give back no
            end
        end
        give back _wua_token_suffix_ok(lower, token, index, flags)
    end

    // Linear occurrence locator built on native split, avoiding both growing
    // suffix copies and per-character interpreter loops. Every finder below
    // shares this primitive so repeated candidates cannot go quadratic.
    to _wua_literal_positions(haystack, needle)
        set wua_lp_positions to []
        if needle is "" then
            give back wua_lp_positions
        end
        // Fast native absence check avoids allocating a split list for the vast
        // majority of vocabulary tokens that do not occur in a header.
        if text.index_of(haystack, needle) is nothing then
            give back wua_lp_positions
        end
        set wua_lp_parts to text.split(haystack, needle)
        if length(wua_lp_parts) <= 1 then
            give back wua_lp_positions
        end
        set wua_lp_pos to 0
        set wua_lp_needle_length to length(needle)
        set wua_lp_i to 0
        set wua_lp_limit to length(wua_lp_parts) - 1
        while wua_lp_i < wua_lp_limit
            set wua_lp_pos to wua_lp_pos + length(wua_lp_parts[wua_lp_i])
            append("wua_lp_positions", wua_lp_pos)
            set wua_lp_pos to wua_lp_pos + wua_lp_needle_length
            set wua_lp_i to wua_lp_i + 1
        end
        give back wua_lp_positions
    end

    to _wua_find_token(lower, token)
        if token is "" then
            give back nothing
        end
        set wua_ft_positions to _wua_literal_positions(lower, token)
        if length(wua_ft_positions) is 0 then
            give back nothing
        end
        set wua_ft_flags to nothing
        if _wua_positions_need_slash_flags(lower, token, wua_ft_positions) then
            set wua_ft_flags to _wua_slash_tail_flags(lower)
        end
        for each wua_ft_index in wua_ft_positions
            if _wua_token_at(lower, token, wua_ft_index, wua_ft_flags) then
                give back wua_ft_index
            end
        end
        give back nothing
    end

    to _wua_has_token(lower, token)
        if _wua_find_token(lower, token) is nothing then
            give back no
        end
        give back yes
    end

    // Precompute URL-like whitespace-delimited segment context once per parse.
    // Replacing every URL segment with equal-length spaces preserves character
    // offsets for raw model slicing while removing every candidate token in
    // one linear pass, avoiding per-occurrence 1024-char lookback work.
    to _wua_blank_text(count)
        if count <= 0 then
            give back ""
        end
        give back text.pad("", count, " ")
    end

    // Return the first position in a whitespace-delimited segment where the
    // segment becomes URL context. A scheme masks from the scheme start; a
    // dotted hostname masks from the hostname label start (including any path
    // and host prefix before the first slash), while version-like tokens such
    // as "Mozilla/5.0" and "Chrome/120.0" are not treated as hostnames.
    // Relative-path segments do not have a scheme or a dotted host, yet a
    // parenthesized/bracketed product token after a slash (for example
    // "+foo/(chrome/120.0)") is path data, not a product boundary. Return the
    // slash position that starts such a path run, or the segment length when
    // the segment is not path-like.
    to _wua_relative_path_mask_start(segment)
        set wua_rpms_limit to length(segment)
        // The relative-path rule only fires when a pending slash run reaches
        // "(" or "[". Most UA segments contain neither, so skip the scan.
        if text.index_of(segment, "(") is nothing then
            if text.index_of(segment, "[") is nothing then
                give back wua_rpms_limit
            end
        end
        set wua_rpms_pending to -1
        set wua_rpms_i to 0
        while wua_rpms_i < wua_rpms_limit
            set wua_rpms_char to text.slice(segment, wua_rpms_i, 1)
            if wua_rpms_char is "/" then
                if wua_rpms_i + 1 < wua_rpms_limit then
                    set wua_rpms_next to text.slice(segment, wua_rpms_i + 1, 1)
                    if wua_rpms_next is "(" or wua_rpms_next is "[" or wua_rpms_next is ";" or wua_rpms_next is "," then
                        give back wua_rpms_i
                    end
                    // Only a slash followed by a path-label character starts
                    // a relative path run. A digit begins a product version
                    // such as "MicroMessenger/8.0.40(0x...)" or
                    // "XiaoMi/MiuiBrowser/13.0" and separator-only runs such
                    // as "Chrome///:;=+-_(...)" are tolerated version syntax.
                    if _wua_is_digit(wua_rpms_next) then
                        // A numeric path segment followed directly by a
                        // parenthesized token is path data, not a product
                        // version such as "MicroMessenger/8.0.40(...)" which
                        // contains dots before the parenthesis.
                        set wua_rpms_digits_end to wua_rpms_i + 1
                        while wua_rpms_digits_end < wua_rpms_limit
                            if not _wua_is_digit(text.slice(segment, wua_rpms_digits_end, 1)) then
                                break
                            end
                            set wua_rpms_digits_end to wua_rpms_digits_end + 1
                        end
                        if wua_rpms_digits_end < wua_rpms_limit then
                            set wua_rpms_after_digits to text.slice(segment, wua_rpms_digits_end, 1)
                            if wua_rpms_after_digits is "(" or wua_rpms_after_digits is "[" then
                                give back wua_rpms_i
                            end
                        end
                        set wua_rpms_pending to -1
                    else if text.contains("abcdefghijklmnopqrstuvwxyz._-~%", wua_rpms_next) or length(bytes.from_text(wua_rpms_next)) > 1 then
                        set wua_rpms_pending to wua_rpms_i
                    else
                        set wua_rpms_pending to -1
                    end
                end
            else if (wua_rpms_char is "(" or wua_rpms_char is "[") and wua_rpms_pending >= 0 then
                give back wua_rpms_pending
            end
            set wua_rpms_i to wua_rpms_i + 1
        end
        give back wua_rpms_limit
    end

    to _wua_url_mask_start(segment)
        set wua_ums_length to length(segment)
        if wua_ums_length is 0 then
            give back 0
        end
        set wua_ums_start to wua_ums_length
        // A scheme masks from the beginning of the scheme token, not from the
        // "://" delimiter, so tokens such as "android://host" cannot escape.
        set wua_ums_scheme to text.index_of(segment, "://")
        if wua_ums_scheme is not nothing then
            set wua_ums_scheme_start to wua_ums_scheme
            while wua_ums_scheme_start > 0
                set wua_ums_prev to text.slice(segment, wua_ums_scheme_start - 1, 1)
                if text.contains("abcdefghijklmnopqrstuvwxyz0123456789+.-", wua_ums_prev) then
                    set wua_ums_scheme_start to wua_ums_scheme_start - 1
                else
                    break
                end
            end
            if wua_ums_scheme_start < wua_ums_start then
                set wua_ums_start to wua_ums_scheme_start
            end
        end
        // Scheme-less URI forms such as "data:(chrome/120.0)" and
        // "javascript:..." still carry a scheme token followed by a colon.
        // Treat a letter-led scheme run at a token boundary as URI context
        // and mask from the scheme start so no embedded product survives.
        set wua_ums_colon to text.index_of(segment, ":")
        if wua_ums_colon is not nothing then
            if wua_ums_colon > 0 and wua_ums_colon + 1 < length(segment) then
                set wua_ums_colon_next to text.slice(segment, wua_ums_colon + 1, 1)
                // Version markers such as "rv:11.0" are not URI schemes:
                // require a non-digit URI-ish payload after the colon.
                if wua_ums_colon_next is not " " and wua_ums_colon_next is not ")" and wua_ums_colon_next is not ";" and wua_ums_colon_next is not "," and not _wua_is_digit(wua_ums_colon_next) then
                set wua_ums_cs to wua_ums_colon
                while wua_ums_cs > 0
                    set wua_ums_cs_prev to text.slice(segment, wua_ums_cs - 1, 1)
                    if text.contains("abcdefghijklmnopqrstuvwxyz0123456789+.-", wua_ums_cs_prev) then
                        set wua_ums_cs to wua_ums_cs - 1
                    else
                        break
                    end
                end
                while wua_ums_cs < wua_ums_colon
                    if text.contains("abcdefghijklmnopqrstuvwxyz", text.slice(segment, wua_ums_cs, 1)) then
                        break
                    end
                    set wua_ums_cs to wua_ums_cs + 1
                end
                if wua_ums_cs < wua_ums_colon and text.contains("abcdefghijklmnopqrstuvwxyz", text.slice(segment, wua_ums_cs, 1)) then
                    set wua_ums_scheme_ok to no
                    if wua_ums_cs is 0 then
                        set wua_ums_scheme_ok to yes
                    else
                        set wua_ums_cs_before to text.slice(segment, wua_ums_cs - 1, 1)
                        if wua_ums_cs_before is "(" or wua_ums_cs_before is ";" or wua_ums_cs_before is "," or wua_ums_cs_before is "[" or wua_ums_cs_before is "+" then
                            set wua_ums_scheme_ok to yes
                        end
                    end
                    if wua_ums_scheme_ok and wua_ums_cs < wua_ums_start then
                        set wua_ums_start to wua_ums_cs
                    end
                end
                end
            end
        end
        for each wua_ums_marker in ["www.", "http."]
            set wua_ums_pos to text.index_of(segment, wua_ums_marker)
            if wua_ums_pos is not nothing then
                if wua_ums_pos < wua_ums_start then
                    set wua_ums_start to wua_ums_pos
                end
            end
        end
        set wua_ums_rel_path to _wua_relative_path_mask_start(segment)
        if wua_ums_rel_path < wua_ums_start then
            set wua_ums_start to wua_ums_rel_path
        end
        // Scan every dot rather than only the first one. Numeric-leading hosts
        // such as "1.2.android-x.example" have their first dots between digits;
        // a later dot still has ASCII letters on both adjacent labels and must
        // mask the entire segment from the hostname start.
        set wua_ums_i to 0
        while wua_ums_i < wua_ums_length
            if text.slice(segment, wua_ums_i, 1) is "." then
                set wua_ums_left_start to wua_ums_i
                while wua_ums_left_start > 0
                    set wua_ums_prev to text.slice(segment, wua_ums_left_start - 1, 1)
                    if _wua_is_host_label_char(wua_ums_prev) then
                        set wua_ums_left_start to wua_ums_left_start - 1
                    else
                        break
                    end
                end
                set wua_ums_right_end to wua_ums_i + 1
                while wua_ums_right_end < wua_ums_length
                    set wua_ums_next to text.slice(segment, wua_ums_right_end, 1)
                    if _wua_is_host_label_char(wua_ums_next) then
                        set wua_ums_right_end to wua_ums_right_end + 1
                    else
                        break
                    end
                end
                set wua_ums_before_dot to text.slice(segment, wua_ums_left_start, wua_ums_i - wua_ums_left_start)
                set wua_ums_after_dot_len to wua_ums_right_end - wua_ums_i - 1
                if wua_ums_after_dot_len > 0 then
                    set wua_ums_after_dot to text.slice(segment, wua_ums_i + 1, wua_ums_after_dot_len)
                    set wua_ums_before_letter to _wua_has_host_letter(wua_ums_before_dot)
                    set wua_ums_after_letter to _wua_has_host_letter(wua_ums_after_dot)
                    set wua_ums_dotted_host to wua_ums_before_letter and wua_ums_after_letter
                    if wua_ums_before_letter and _wua_is_numeric_label(wua_ums_after_dot) then
                        set wua_ums_dotted_host to yes
                    end
                    if wua_ums_after_letter and _wua_is_numeric_label(wua_ums_before_dot) then
                        set wua_ums_dotted_host to yes
                    end
                    if not wua_ums_dotted_host then
                        if _wua_is_numeric_label(wua_ums_before_dot) and _wua_is_numeric_label(wua_ums_after_dot) then
                            // Numeric-only dotted hosts (IPv4 and similar) are
                            // URL context when followed by a path or port.
                            // Standalone dotted numbers stay version tokens.
                            if wua_ums_right_end < wua_ums_length then
                                set wua_ums_after_num to text.slice(segment, wua_ums_right_end, 1)
                                if wua_ums_after_num is "/" or wua_ums_after_num is ":" then
                                    set wua_ums_dotted_host to yes
                                end
                            end
                        end
                    end
                    if wua_ums_dotted_host then
                        set wua_ums_host_start to wua_ums_left_start
                        while wua_ums_host_start > 0
                            set wua_ums_prev to text.slice(segment, wua_ums_host_start - 1, 1)
                            if _wua_is_host_label_char(wua_ums_prev) or wua_ums_prev is "." then
                                set wua_ums_host_start to wua_ums_host_start - 1
                            else
                                break
                            end
                        end
                        // A slash-prefixed dotted run that starts with a
                        // numeric label is a product version such as
                        // "XiaoMi/MiuiBrowser/16.0.18-g", not a hostname.
                        set wua_ums_version_token to no
                        if wua_ums_host_start > 0 and wua_ums_host_start < wua_ums_length then
                            if text.slice(segment, wua_ums_host_start - 1, 1) is "/" and _wua_is_digit(text.slice(segment, wua_ums_host_start, 1)) then
                                set wua_ums_version_token to yes
                            end
                        end
                        if not wua_ums_version_token then
                            // Userinfo before an '@' belongs to the URL
                            // authority: mask from the segment start so product
                            // tokens such as "chrome/120@example.com" cannot be
                            // harvested from credentials.
                            if wua_ums_host_start > 0 then
                                if text.slice(segment, wua_ums_host_start - 1, 1) is "@" then
                                    set wua_ums_host_start to 0
                                end
                            end
                            if wua_ums_host_start < wua_ums_start then
                                set wua_ums_start to wua_ums_host_start
                            end
                            break
                        else
                            // Slash-prefixed numeric dotted runs are version
                            // tokens; skip the whole run so later dots do not
                            // rescan the same prefix (keeps this pass linear).
                            set wua_ums_run_end to wua_ums_i + 1
                            while wua_ums_run_end < wua_ums_length
                                set wua_ums_next to text.slice(segment, wua_ums_run_end, 1)
                                if text.contains("abcdefghijklmnopqrstuvwxyz0123456789-_.", wua_ums_next) then
                                    set wua_ums_run_end to wua_ums_run_end + 1
                                else
                                    break
                                end
                            end
                            set wua_ums_i to wua_ums_run_end - 1
                        end
                    end
                end
            end
            set wua_ums_i to wua_ums_i + 1
        end
        give back wua_ums_start
    end

    to _wua_mask_urls(lower)
        if lower is "" then
            give back ""
        end
        set wua_mu_view to _wua_url_detect_view(lower)
        if not text.contains(wua_mu_view, "/") and not text.contains(wua_mu_view, ".") then
            give back lower
        end
        set wua_mu_parts to text.split(lower, " ")
        set wua_mu_view_parts to text.split(wua_mu_view, " ")
        if length(wua_mu_parts) is not length(wua_mu_view_parts) then
            give back lower
        end
        set wua_mu_out to []
        set wua_mu_i to 0
        while wua_mu_i < length(wua_mu_parts)
            set wua_mu_part to wua_mu_parts[wua_mu_i]
            set wua_mu_view_part to wua_mu_view_parts[wua_mu_i]
            set wua_mu_start to _wua_url_mask_start(wua_mu_view_part)
            set wua_mu_length to length(wua_mu_part)
            if wua_mu_start < wua_mu_length then
                append("wua_mu_out", text.slice(wua_mu_part, 0, wua_mu_start) + _wua_blank_text(wua_mu_length - wua_mu_start))
            else
                append("wua_mu_out", wua_mu_part)
            end
            set wua_mu_i to wua_mu_i + 1
        end
        give back text.join(wua_mu_out, " ")
    end

    to _wua_find_browser_token(lower, token)
        if token is "" then
            give back nothing
        end
        set wua_fb_positions to _wua_literal_positions(lower, token)
        if length(wua_fb_positions) is 0 then
            give back nothing
        end
        set wua_fb_flags to nothing
        if _wua_positions_need_slash_flags(lower, token, wua_fb_positions) then
            set wua_fb_flags to _wua_slash_tail_flags(lower)
        end
        for each wua_fb_index in wua_fb_positions
            if _wua_token_at_vendor_slash(lower, token, wua_fb_index, wua_fb_flags) then
                set wua_fb_before to ""
                if wua_fb_index > 0 then
                    set wua_fb_before to text.slice(lower, wua_fb_index - 1, 1)
                end
                if wua_fb_before is not "/" and wua_fb_before is not ":" and wua_fb_before is not "." then
                    give back wua_fb_index
                end
                if wua_fb_before is "/" and _wua_is_vendor_slash_prefix(lower, wua_fb_index) then
                    give back wua_fb_index
                end
            end
        end
        give back nothing
    end

    to _wua_has_browser_token(lower, token)
        if _wua_find_browser_token(lower, token) is nothing then
            give back no
        end
        give back yes
    end

    // Platform tokens (OS names and the Android host comment) must not be
    // inferred from a URL path. A crawler header such as
    // "+https://example.com/android" is not an Android product, but a real
    // token after space, "(", ";", "," or "[" still matches. Browser product
    // tokens use _wua_find_browser_token so a URL path cannot supply one either.
    to _wua_find_platform_token(lower, token)
        if token is "" then
            give back nothing
        end
        set wua_fp_positions to _wua_literal_positions(lower, token)
        if length(wua_fp_positions) is 0 then
            give back nothing
        end
        set wua_fp_flags to nothing
        if _wua_positions_need_slash_flags(lower, token, wua_fp_positions) then
            set wua_fp_flags to _wua_slash_tail_flags(lower)
        end
        for each wua_fp_index in wua_fp_positions
            if _wua_token_at(lower, token, wua_fp_index, wua_fp_flags) then
                set wua_fp_before to ""
                if wua_fp_index > 0 then
                    set wua_fp_before to text.slice(lower, wua_fp_index - 1, 1)
                end
                if wua_fp_before is not "/" and wua_fp_before is not ":" and wua_fp_before is not "." then
                    give back wua_fp_index
                end
            end
        end
        give back nothing
    end

    to _wua_has_platform_token(lower, token)
        if _wua_find_platform_token(lower, token) is nothing then
            give back no
        end
        give back yes
    end

    // Same as _wua_has_any but with platform token boundaries, so device-class
    // words in a crawler URL path do not turn an unknown agent into a TV or
    // console.
    to _wua_has_any_platform(lower, tokens)
        for each wua_hap_token in tokens
            if _wua_has_platform_token(lower, wua_hap_token) then
                give back yes
            end
        end
        give back no
    end

    // Some media and tablet codes are prefixes of a longer model token
    // ("AFTMM", "SM-T870", "SM-R860"). Token boundaries would reject those
    // concatenated codes, but a raw substring would also accept a URL path.
    // Match the prefix while still rejecting http(s) path segments.
    to _wua_find_model_prefix(lower, prefix)
        if prefix is "" then
            give back nothing
        end
        for each wua_fmp_index in _wua_literal_positions(lower, prefix)
            set wua_fmp_before to ""
            if wua_fmp_index > 0 then
                set wua_fmp_before to text.slice(lower, wua_fmp_index - 1, 1)
            end
            if _wua_is_product_boundary(wua_fmp_before) then
                give back wua_fmp_index
            end
        end
        give back nothing
    end

    to _wua_has_model_prefix(lower, prefix)
        if _wua_find_model_prefix(lower, prefix) is nothing then
            give back no
        end
        give back yes
    end

    to _wua_has_any_model_prefix(lower, prefixes)
        for each wua_hamp_prefix in prefixes
            if _wua_has_model_prefix(lower, wua_hamp_prefix) then
                give back yes
            end
        end
        give back no
    end

    // Roku headers concatenate the product name and the model code
    // ("Roku4640X/DVP-7.70") instead of separating them with a space. Match
    // "roku" at a product boundary so ordinary words such as "karokuk" are not
    // turned into televisions, while a following model number or slash still
    // matches.
    to _wua_find_roku_token(lower)
        for each wua_rt_index in _wua_literal_positions(lower, "roku")
            set wua_rt_before to ""
            if wua_rt_index > 0 then
                set wua_rt_before to text.slice(lower, wua_rt_index - 1, 1)
            end
            set wua_rt_after to ""
            set wua_rt_end to wua_rt_index + 4
            if wua_rt_end < length(lower) then
                set wua_rt_after to text.slice(lower, wua_rt_end, 1)
            end
            if _wua_is_product_boundary(wua_rt_before) and (_wua_is_token_edge(wua_rt_after) or _wua_is_digit(wua_rt_after)) then
                give back wua_rt_index
            end
        end
        give back nothing
    end

    to _wua_has_roku_token(lower)
        if _wua_find_roku_token(lower) is nothing then
            give back no
        end
        give back yes
    end

    // Bot and client names are product tokens, not URL path segments. A header
    // such as "+https://example.com/googlebot" or ".../curl/8.4.0" must not
    // turn an unknown agent into a crawler or HTTP client, while real product
    // tokens after space, "(", ";", "," and "[" still match.
    to _wua_find_agent_token(lower, token)
        if token is "" then
            give back nothing
        end
        set wua_fa_positions to _wua_literal_positions(lower, token)
        if length(wua_fa_positions) is 0 then
            give back nothing
        end
        set wua_fa_flags to nothing
        if _wua_positions_need_slash_flags(lower, token, wua_fa_positions) then
            set wua_fa_flags to _wua_slash_tail_flags(lower)
        end
        for each wua_fa_index in wua_fa_positions
            if _wua_token_at(lower, token, wua_fa_index, wua_fa_flags) then
                set wua_fa_before to ""
                if wua_fa_index > 0 then
                    set wua_fa_before to text.slice(lower, wua_fa_index - 1, 1)
                end
                if wua_fa_before is not "/" and wua_fa_before is not ":" and wua_fa_before is not "." then
                    give back wua_fa_index
                end
            end
        end
        give back nothing
    end

    to _wua_has_agent_token(lower, token)
        if _wua_find_agent_token(lower, token) is nothing then
            give back no
        end
        give back yes
    end

    to _wua_bot_info(lower)
        set wua_bi_match to nothing
        set wua_bi_index to nothing
        for each wua_bot in WUA_BOTS
            set wua_bi_pos to _wua_find_agent_token(lower, wua_bot.token)
            if wua_bi_pos is not nothing then
                set wua_bi_take to no
                if wua_bi_index is nothing then
                    set wua_bi_take to yes
                else if wua_bi_pos < wua_bi_index then
                    set wua_bi_take to yes
                end
                if wua_bi_take then
                    set wua_bi_index to wua_bi_pos
                    set wua_bi_match to wua_bot
                end
            end
        end
        if wua_bi_match is nothing then
            give back nothing
        end
        set wua_bot_version to _wua_version_scan(lower, wua_bi_index + length(wua_bi_match.token))
        give back {name: wua_bi_match.name, version: wua_bot_version, engine: "Unknown", engine_version: ""}
    end

    to _wua_client_info(lower)
        set wua_ci_match to nothing
        set wua_ci_best to nothing
        for each wua_client in WUA_CLIENTS
            set wua_ci_pos to _wua_find_agent_token(lower, wua_client.token)
            if wua_ci_pos is not nothing then
                set wua_ci_take to no
                if wua_ci_best is nothing then
                    set wua_ci_take to yes
                else if wua_ci_pos < wua_ci_best then
                    set wua_ci_take to yes
                end
                if wua_ci_take then
                    set wua_ci_best to wua_ci_pos
                    set wua_ci_match to wua_client
                end
            end
        end
        if wua_ci_match is nothing then
            give back nothing
        end
        give back {name: wua_ci_match.name, version: _wua_version_scan(lower, wua_ci_best + length(wua_ci_match.token)), engine: "Unknown", engine_version: ""}
    end

    // Single browser/client/bot scan. Callers that already know the bot lookup
    // result pass it in so parse_user_agent does not rescan the full header for
    // bots, browsers, and clients multiple times.
    to _wua_browser_and_bot(lower, wua_bb_bot_info)
        if wua_bb_bot_info is not nothing then
            give back {browser: wua_bb_bot_info, bot: yes}
        end

        set wua_bb_name to WUA_UNKNOWN
        set wua_bb_version to ""
        set wua_bb_engine to WUA_UNKNOWN
        set wua_bb_engine_version to ""
        set wua_bb_found to no

        for each wua_browser in WUA_BROWSERS
            if wua_bb_name is WUA_UNKNOWN and _wua_has_browser_token(lower, wua_browser.token) then
                set wua_bb_found to yes
                set wua_bb_name to wua_browser.name
                set wua_bb_version to _wua_version_token(lower, wua_browser.version_token, wua_browser.fallback)
                set wua_bb_engine to wua_browser.engine
                if wua_browser.engine_token is not "" then
                    set wua_bb_engine_version to _wua_version_after(lower, wua_browser.engine_token)
                end
            end
        end

        // Every browser that ships through the iOS App Store runs on WebKit,
        // even when its desktop product token advertises Blink (Brave,
        // Vivaldi, Yandex Browser, Samsung Internet, and similar). Correct the
        // engine for iPhone/iPad/iPod headers, including desktop-mode iPadOS
        // which advertises Macintosh plus Mobile.
        if wua_bb_engine is "Blink" and not _wua_has_platform_token(lower, "android") and (_wua_has_platform_token(lower, "iphone") or _wua_has_platform_token(lower, "ipad") or _wua_has_platform_token(lower, "ipod") or (_wua_has_platform_token(lower, "macintosh") and _wua_has_platform_token(lower, "mobile"))) then
            set wua_bb_engine to "WebKit"
        end

        // Android System WebView and Chromium-based in-app browsers embed the
        // AppleWebKit compatibility token (AppleWebKit/537.36) but run Blink.
        // Social app rows default to WebKit because their iOS builds do, so
        // correct the engine for Android hosts. Older Android stock WebView and
        // Nokia WebKit builds use AppleWebKit/533-536 and stay WebKit.
        set wua_bb_akv to _wua_version_after(lower, "applewebkit/")
        if wua_bb_engine is "WebKit" and _wua_has_platform_token(lower, "android") and starts_with(wua_bb_akv, "537.36") then
            set wua_bb_engine to "Blink"
        end

        set wua_bb_bot to no
        if wua_bb_name is WUA_UNKNOWN then
            set wua_bb_client to _wua_client_info(lower)
            if wua_bb_client is not nothing then
                set wua_bb_name to wua_bb_client.name
                set wua_bb_version to wua_bb_client.version
                if not wua_bb_found then
                    set wua_bb_bot to yes
                end
            end
        end

        if wua_bb_name is "IE" and wua_bb_version is "" then
            set wua_bb_version to _wua_version_after(lower, "rv:")
        end

        if wua_bb_name is "Opera" and wua_bb_version is "9.80" then
            set wua_bb_version to _wua_version_after(lower, "version/")
        end

        if wua_bb_engine is WUA_UNKNOWN then
            if _wua_has_browser_token(lower, "applewebkit/") then
                set wua_bb_engine to "WebKit"
                set wua_bb_engine_version to _wua_version_after(lower, "applewebkit/")
            else if _wua_has_browser_token(lower, "gecko/") then
                set wua_bb_engine to "Gecko"
                set wua_bb_engine_version to _wua_version_after(lower, "gecko/")
            else if _wua_has_browser_token(lower, "trident/") then
                set wua_bb_engine to "Trident"
                set wua_bb_engine_version to _wua_version_after(lower, "trident/")
            else if _wua_has_browser_token(lower, "presto/") then
                set wua_bb_engine to "Presto"
                set wua_bb_engine_version to _wua_version_after(lower, "presto/")
            end
        end

        give back {
            browser: {
                name: wua_bb_name,
                version: wua_bb_version,
                engine: wua_bb_engine,
                engine_version: wua_bb_engine_version
            },
            bot: wua_bb_bot
        }
    end

    to _wua_browser_info(lower)
        set wua_bi_detail to _wua_browser_and_bot(lower, _wua_bot_info(lower))
        give back _wua_field(wua_bi_detail, "browser", {name: WUA_UNKNOWN, version: "", engine: WUA_UNKNOWN, engine_version: ""})
    end

    // Desktop-mode iPadOS advertises Macintosh plus Mobile. An Android, Linux,
    // or Windows host that merely carries a spoofed Macintosh compatibility
    // token must keep its real platform and device class.
    to _wua_is_desktop_mode_ipad(lower)
        if not _wua_has_platform_token(lower, "macintosh") then
            give back no
        end
        if not _wua_has_token(lower, "mobile") then
            give back no
        end
        if _wua_has_platform_token(lower, "android") or _wua_has_platform_token(lower, "linux") or _wua_has_platform_token(lower, "windows") then
            give back no
        end
        give back yes
    end

    to _wua_os_info(lower)
        set wua_os_name to WUA_UNKNOWN
        set wua_os_version to ""

        // Nintendo handheld and console browsers spoof "like iPhone" in their
        // product comment. That token must not turn a console into an iOS device.
        if _wua_has_any_platform(lower, ["nintendo 3ds", "new nintendo 3ds", "nintendo dsi", "nintendodsi", "nintendo wii", "nintendo wiiu", "nintendowii", "nintendowiiu", "nintendoswitch"]) then
            give back {name: WUA_UNKNOWN, version: "", major: "", minor: "", patch: ""}
        end

        // Desktop-mode iPadOS advertises Macintosh plus Mobile. Treat that as
        // iOS so a tablet is not mistaken for a Mac.
        if _wua_is_desktop_mode_ipad(lower) then
            set wua_os_name to "iOS"
            set wua_os_version to _wua_version_token(lower, "version/", "mac os x ")
        else
            for each wua_os in WUA_OSES
                if wua_os_name is WUA_UNKNOWN and _wua_has_platform_token(lower, wua_os.token) then
                    set wua_os_name to wua_os.name
                    set wua_os_version to _wua_version_token(lower, wua_os.version_token, wua_os.fallback)
                end
            end
        end

        give back {
            name: wua_os_name,
            version: wua_os_version,
            major: _wua_version_part(wua_os_version, 0),
            minor: _wua_version_part(wua_os_version, 1),
            patch: _wua_version_part(wua_os_version, 2)
        }
    end

    to _wua_is_bot(lower)
        set wua_ib_detail to _wua_browser_and_bot(lower, _wua_bot_info(lower))
        give back _wua_field(wua_ib_detail, "bot", no)
    end

    to _wua_device_type_from(lower, os, browser, bot)
        if lower is "" then
            give back "unknown"
        end
        if bot then
            give back "bot"
        end
        if starts_with(lower, "appletv") or _wua_has_any_platform(lower, ["smarttv", "smart-tv", "smart tv", "hbbtv", "netcast", "appletv", "apple tv", "googletv", "google tv", "crkey", "chromecast", "fire tv", "firetv", "bravia", "viera", "android tv", "opera tv", "tizen tv", "webos tv", "web0s", "philips tv", "samsung tv", "lg tv", "vizio"]) or (_wua_has_any_model_prefix(lower, ["aftb", "aftk", "aftm", "aftn", "aftr", "afts", "aftt"]) and not _wua_has_platform_token(lower, "mobile") and not _wua_has_platform_token(lower, "phone")) or _wua_has_roku_token(lower) then
            give back "tv"
        end
        if _wua_has_any_platform(lower, ["playstation", "playstation3", "playstation4", "playstation5", "playstationvita", "xbox", "xboxone", "xboxseriesx", "xboxseriess", "nintendo", "nintendo3ds", "nintendodsi", "nintendowii", "nintendowiiu", "nintendoswitch"]) or _wua_has_model_prefix(lower, "nintendo") or _wua_has_platform_token(lower, "switch") then
            give back "console"
        end
        if _wua_has_any_platform(lower, ["wear os", "wearos", "apple watch", "watch os", "watchos", "smartwatch", "smart watch", "watch/"]) or _wua_has_any_model_prefix(lower, ["gear s", "sm-r"]) then
            give back "wearable"
        end
        if _wua_has_any_platform(lower, ["ipad", "tablet", "android tablet", "playbook", "kindle", "nexus 7", "nexus 9", "nexus 10", "lenovo tab", "mediapad", "matepad", "pixel tablet", "mi pad", "redmi pad", "galaxy tab", "pad", "tab"]) or _wua_has_any_model_prefix(lower, ["sm-t", "sm-x", "sm-p", "gt-p"]) or ((_wua_has_any_model_prefix(lower, ["tb-", "tbx", "tbj", "lenovo tb"])) and not _wua_has_platform_token(lower, "mobile") and not _wua_has_platform_token(lower, "phone")) or (_wua_has_any_model_prefix(lower, ["kft", "kfa", "kfg", "kfk", "kfm", "kfo", "kfs", "kfj"]) and not _wua_has_platform_token(lower, "mobile") and not _wua_has_platform_token(lower, "phone")) or _wua_has_platform_token(lower, "tab2") or _wua_has_platform_token(lower, "tab3") or _wua_has_platform_token(lower, "tab4") then
            give back "tablet"
        end
        // Amazon Silk is preinstalled on both Fire tablets and the Fire Phone.
        // Only treat Silk as a tablet when the header does not explicitly say
        // Mobile/Phone, otherwise a Fire Phone is misclassified as a tablet.
        if _wua_has_platform_token(lower, "silk") and not _wua_has_platform_token(lower, "mobile") and not _wua_has_platform_token(lower, "phone") then
            give back "tablet"
        end
        // Desktop-mode iPadOS advertises Macintosh plus Mobile, so it must be
        // classified as a tablet before the generic mobile token check below.
        if _wua_is_desktop_mode_ipad(lower) then
            give back "tablet"
        end
        if _wua_has_platform_token(lower, "android") then
            if _wua_has_platform_token(lower, "mobile") or _wua_has_agent_token(lower, "dalvik/") or browser is WUA_UNKNOWN or _wua_has_any_platform(lower, ["opera mini", "opera mobi", "windows phone", "windows mobile", "iemobile"]) then
                give back "mobile"
            end
            give back "tablet"
        end
        if _wua_has_any_platform(lower, ["windows phone", "windows mobile", "iemobile", "opera mini", "opera mobi", "smartphone"]) or _wua_has_platform_token(lower, "iphone") or _wua_has_platform_token(lower, "ipod") or _wua_has_platform_token(lower, "blackberry") or _wua_has_platform_token(lower, "bb10") or _wua_has_platform_token(lower, "mobile") or _wua_has_platform_token(lower, "phone") or _wua_has_platform_token(lower, "mobi") then
            give back "mobile"
        end
        // Mobile operating systems do not always repeat a "Mobile" token. Treat
        // them as phones so they are not left as unknown or desktop devices.
        if os is "Tizen" or os is "webOS" or os is "KaiOS" or os is "Symbian" or os is "Windows Phone" or os is "Windows Mobile" then
            give back "mobile"
        end
        if os is "Windows" or os is "macOS" or os is "Linux" or os is "Ubuntu" or os is "Debian" or os is "Fedora" or os is "Chrome OS" or os is "FreeBSD" or os is "OpenBSD" or os is "NetBSD" or os is "Solaris" or os is "AIX" or os is "HP-UX" then
            give back "desktop"
        end
        if browser is not WUA_UNKNOWN then
            give back "desktop"
        end
        give back "unknown"
    end

    to _wua_is_locale_token(value)
        set wua_lt_value to _wua_ascii_lower(value)
        if wua_lt_value is in WUA_LANGUAGES then
            give back yes
        end
        // Android locale fields are not always the simple "en-US" shape. They
        // also appear as BCP-47 language-script/region values such as
        // "zh-Hans", "sr-Latn", "es-419", and the Android-specific "en-rUS".
        // Recognise only real language subtags so model codes such as Nokia
        // "TA-1053" are still kept as models.
        set wua_lt_norm to text.replace(wua_lt_value, "_", "-")
        set wua_lt_parts to text.split(wua_lt_norm, "-")
        if length(wua_lt_parts) < 2 then
            give back no
        end
        set wua_lt_language to wua_lt_parts[0]
        set wua_lt_known to no
        if wua_lt_language is in WUA_LANGUAGES then
            set wua_lt_known to yes
        end
        if wua_lt_known is no then
            give back no
        end
        set wua_lt_region to wua_lt_parts[1]
        if length(wua_lt_region) is 2 then
            set wua_lt_first to text.slice(wua_lt_region, 0, 1)
            set wua_lt_last to text.slice(wua_lt_region, 1, 1)
            if text.contains("abcdefghijklmnopqrstuvwxyz", wua_lt_first) and text.contains("abcdefghijklmnopqrstuvwxyz", wua_lt_last) then
                give back yes
            end
        end
        // 419 is the UN M.49 code used for Latin American Spanish, and Android
        // also emits other three-digit UN M.49 regions such as 001 and 150.
        if length(wua_lt_region) is 3 then
            set wua_lt_region_ok to yes
            set wua_lt_ri to 0
            while wua_lt_ri < 3
                if not _wua_is_digit(text.slice(wua_lt_region, wua_lt_ri, 1)) then
                    set wua_lt_region_ok to no
                end
                set wua_lt_ri to wua_lt_ri + 1
            end
            if wua_lt_region_ok then
                give back yes
            end
        end
        // Android emits legacy region subtags as "r" plus two letters.
        if length(wua_lt_region) is 3 and starts_with(wua_lt_region, "r") then
            set wua_lt_rfirst to text.slice(wua_lt_region, 1, 1)
            set wua_lt_rlast to text.slice(wua_lt_region, 2, 1)
            if text.contains("abcdefghijklmnopqrstuvwxyz", wua_lt_rfirst) and text.contains("abcdefghijklmnopqrstuvwxyz", wua_lt_rlast) then
                give back yes
            end
        end
        for each wua_lt_script in ["hans", "hant", "latn", "cyrl", "arab", "hebr", "grek", "deva", "thai", "jpan", "kore", "hani", "hang"]
            if wua_lt_region is wua_lt_script then
                give back yes
            end
        end
        give back no
    end

    // Android UAs mix the model with locale, platform, and client tokens. Only
    // a field that is none of those should be reported as the device model.
    to _wua_android_model_noise(part)
        set wua_amn_value to _wua_ascii_lower(trim(part))
        if wua_amn_value is "" then
            give back yes
        end
        if length(wua_amn_value) <= 1 then
            give back yes
        end
        if _wua_is_locale_token(wua_amn_value) then
            give back yes
        end
        // A standalone dotted version field ("13.0.1") is OS/build metadata,
        // not a marketing model name.
        if _wua_is_version_like(wua_amn_value) then
            give back yes
        end
        // A dotted field with letters in any label is a scheme-less hostname
        // (including numeric-leading or numeric-TLD forms such as
        // "pixel-x.123" and "1.2.android-x.example"), not a device model.
        if text.contains(wua_amn_value, ".") then
            set wua_amn_dot_parts to text.split(wua_amn_value, ".")
            if length(wua_amn_dot_parts) >= 2 then
                for each wua_amn_dot_part in wua_amn_dot_parts
                    if _wua_has_ascii_letter(wua_amn_dot_part) then
                        give back yes
                    end
                end
            end
        end
        if text.contains(wua_amn_value, "/") then
            give back yes
        end
        if text.contains(wua_amn_value, ":") then
            give back yes
        end
        for each wua_amn_token in ["unknown", "generic", "null", "none", "n/a", "n a", "default", "device", "phone", "smartphone", "android", "linux", "mobile", "tablet", "wv", "u", "k", "opera mini", "opera mobi", "opera", "version", "safari", "chrome", "chromium", "crios", "firefox", "presto", "gecko", "applewebkit", "trident", "rv", "build", "windows", "macintosh", "x11", "ubuntu", "debian", "fedora", "harmonyos", "harmony os", "openharmony", "wear os", "wearos", "watch os", "watchos", "hmscore", "hms core", "miuibrowser", "huaweibrowser", "heytapbrowser", "vivobrowser", "oppobrowser", "samsungbrowser", "ucbrowser", "qqbrowser", "mqqbrowser", "baidubrowser", "sogoumobilebrowser", "quark", "brave", "vivaldi", "yandex", "yabrowser", "micromessenger", "gsa", "electron", "silk", "headlesschrome", "puffin", "dolphin", "maxthon", "whale", "alohabrowser", "mercury", "sleipnir", "epiphany", "falkon", "qutebrowser", "oculusbrowser"]
            if wua_amn_value is wua_amn_token or starts_with(wua_amn_value, wua_amn_token + " ") or starts_with(wua_amn_value, wua_amn_token + "/") then
                give back yes
            end
        end
        // Some app and WebView headers place the CPU ABI where the model would
        // normally appear. A field that is only an ABI name is not a model.
        for each wua_amn_abi in ["arm", "arm64", "arm64-v8a", "armv7", "armv7a", "armv8", "armv8l", "armeabi", "armeabi-v7a", "aarch32", "aarch64", "x86", "x86_64", "x64", "amd64", "i386", "i486", "i586", "i686", "ia64", "mips", "mips64", "ppc", "ppc64", "riscv64"]
            if wua_amn_value is wua_amn_abi then
                give back yes
            end
        end
        give back no
    end

    // Return the index of the `)` that closes the comment this scan text starts
    // inside. The scan begins already inside one open parenthesis, so nested
    // parentheses in marketing model names such as "moto g power (2021)" no
    // longer truncate the model at the inner `)`.
    to _wua_matching_paren(value)
        set wua_mp_depth to 1
        set wua_mp_index to 0
        while wua_mp_index < length(value)
            set wua_mp_char to text.slice(value, wua_mp_index, 1)
            if wua_mp_char is "(" then
                set wua_mp_depth to wua_mp_depth + 1
            else if wua_mp_char is ")" then
                set wua_mp_depth to wua_mp_depth - 1
                if wua_mp_depth is 0 then
                    give back wua_mp_index
                end
            end
            set wua_mp_index to wua_mp_index + 1
        end
        give back nothing
    end

    // Strip a leading vendor word that some headers repeat before the actual
    // model code, e.g. "SAMSUNG SM-A525F" or "Google Pixel 7". Brand detection
    // still runs on the unmodified model, so only the reported model changes.
    to _wua_strip_vendor_prefix(model)
        set wua_sv_value to trim(model)
        set wua_sv_lower to _wua_ascii_lower(wua_sv_value)
        for each wua_sv_prefix in ["samsung ", "huawei ", "honor ", "xiaomi ", "redmi ", "oppo ", "vivo ", "nokia ", "sony ", "lg ", "motorola ", "oneplus ", "realme ", "lenovo ", "asus ", "htc ", "amazon ", "google ", "tecno ", "infinix ", "itel ", "zte ", "meizu ", "tcl ", "alcatel ", "sharp ", "hmd ", "micromax ", "lava ", "coolpad ", "gionee ", "nubia ", "black shark ", "redmagic ", "ulefone ", "doogee ", "umidigi ", "cubot ", "oukitel ", "hisense ", "philips ", "panasonic ", "toshiba ", "vizio ", "jvc ", "grundig ", "vestel "]
            if starts_with(wua_sv_lower, wua_sv_prefix) then
                set wua_sv_rest to trim(text.slice(wua_sv_value, length(wua_sv_prefix), length(wua_sv_value) - length(wua_sv_prefix)))
                if wua_sv_rest is not "" then
                    give back wua_sv_rest
                end
            end
        end
        give back wua_sv_value
    end

    // Some Android headers append a dual-SIM/region suffix after a slash
    // ("SM-S918B/DS") or put a vendor name before it ("Xiaomi/Mi 11"). Keep
    // the model-bearing side instead of discarding the whole field as URL-like.
    to _wua_android_slash_model(part)
        set wua_asm_value to trim(part)
        if not text.contains(wua_asm_value, "/") then
            give back wua_asm_value
        end
        if text.contains(wua_asm_value, "://") then
            give back wua_asm_value
        end
        set wua_asm_slash to text.index_of(wua_asm_value, "/")
        if wua_asm_slash is nothing or wua_asm_slash is 0 or wua_asm_slash is length(wua_asm_value) - 1 then
            give back wua_asm_value
        end
        set wua_asm_left to trim(text.slice(wua_asm_value, 0, wua_asm_slash))
        set wua_asm_right to trim(text.slice(wua_asm_value, wua_asm_slash + 1, length(wua_asm_value) - wua_asm_slash - 1))
        if wua_asm_left is "" or wua_asm_right is "" then
            give back wua_asm_value
        end
        if starts_with(wua_asm_left, "(") or starts_with(wua_asm_left, "[") or starts_with(wua_asm_left, "{") then
            give back wua_asm_value
        end
        // Any further slash makes the field path-like, not a model/suffix
        // pair. Return the original slash-bearing value so the noise filter
        // drops it instead of selecting an arbitrary path component.
        if text.contains(wua_asm_right, "/") then
            give back wua_asm_value
        end
        // A scheme-less host such as "example.com/SM-S918B" is a URL field, not
        // a model. Return the original slash-bearing value so the model-noise
        // filter drops it instead of reporting "example.com" as the model.
        if text.contains(wua_asm_left, ".") and not text.contains(wua_asm_left, " ") then
            give back wua_asm_value
        end
        if _wua_android_model_noise(wua_asm_left) then
            give back wua_asm_value
        end
        set wua_asm_left_lower to _wua_ascii_lower(wua_asm_left)
        for each wua_asm_vendor in ["samsung", "huawei", "honor", "xiaomi", "redmi", "oppo", "vivo", "nokia", "sony", "lg", "motorola", "oneplus", "realme", "lenovo", "asus", "htc", "amazon", "google", "meizu", "zte", "tecno", "infinix", "itel", "nothing"]
            if wua_asm_left_lower is wua_asm_vendor then
                if _wua_android_model_noise(wua_asm_right) then
                    give back wua_asm_value
                end
                give back wua_asm_left + " " + wua_asm_right
            end
        end
        // Unknown vendor fields only accept a model-code-shaped left side
        // (letters and digits, no path punctuation) paired with a known
        // dual-SIM/region suffix. Arbitrary "secret/token" paths are rejected.
        if not _wua_has_ascii_letter(wua_asm_left) or not _wua_has_ascii_digit(wua_asm_left) then
            give back wua_asm_value
        end
        if length(wua_asm_left) > 64 then
            give back wua_asm_value
        end
        set wua_asm_model_chars to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 _-"
        set wua_asm_ci to 0
        while wua_asm_ci < length(wua_asm_left)
            if text.index_of(wua_asm_model_chars, text.slice(wua_asm_left, wua_asm_ci, 1)) is nothing then
                give back wua_asm_value
            end
            set wua_asm_ci to wua_asm_ci + 1
        end
        set wua_asm_right_lower to _wua_ascii_lower(wua_asm_right)
        for each wua_asm_suffix in ["ds", "dsn", "dsds", "ss", "duos", "dual", "dualsim", "global", "in", "cn", "tw", "hk", "kr", "jp", "us", "eu", "uk", "au", "ca", "mx", "br", "ru", "tr", "ae", "sa", "za", "sg", "id", "my", "th", "vn", "ph", "pro", "plus", "max", "ultra", "lite", "n", "s", "5g", "4g"]
            if wua_asm_right_lower is wua_asm_suffix then
                give back wua_asm_left
            end
        end
        give back wua_asm_value
    end

    to _wua_android_model(lower, raw)
        // Search an ASCII-lowercased copy whose character offsets stay exactly
        // aligned with raw. Full Unicode lowercase can expand (for example
        // U+0130), so slicing raw with a lowercased index would corrupt models.
        set wua_am_aligned to _wua_aligned_token_view(raw)
        set wua_am_pos to _wua_find_platform_token(wua_am_aligned, "android")
        if wua_am_pos is nothing then
            give back ""
        end
        set wua_am_rest to text.slice(raw, wua_am_pos, length(raw) - wua_am_pos)
        set wua_am_close to _wua_matching_paren(wua_am_rest)
        if wua_am_close is not nothing then
            set wua_am_rest to text.slice(wua_am_rest, 0, wua_am_close)
        end
        set wua_am_parts to text.split(wua_am_rest, ";")
        set wua_am_index to 1
        while wua_am_index < length(wua_am_parts)
            set wua_am_part to trim(wua_am_parts[wua_am_index])
            set wua_am_build to text.index_of(_wua_ascii_lower(wua_am_part), " build/")
            if wua_am_build is not nothing then
                set wua_am_part to trim(text.slice(wua_am_part, 0, wua_am_build))
            end
            set wua_am_build to text.index_of(_wua_ascii_lower(wua_am_part), " build")
            if wua_am_build is not nothing then
                set wua_am_part to trim(text.slice(wua_am_part, 0, wua_am_build))
            end
            set wua_am_part to _wua_android_slash_model(wua_am_part)
            if not _wua_android_model_noise(wua_am_part) then
                set wua_am_part to _wua_sanitize_model(wua_am_part)
                if wua_am_part is not "" and not _wua_android_model_noise(wua_am_part) then
                    give back wua_am_part
                end
            end
            set wua_am_index to wua_am_index + 1
        end
        give back ""
    end

    // Windows Phone and Windows Mobile headers frequently include the OS
    // version as a standalone semicolon field. A bare "8.1" or "10.0" is not a
    // device model, so it must not leak into device_model/device_family.
    to _wua_is_version_like(value)
        set wua_vl_value to trim(value)
        if length(wua_vl_value) is 0 then
            give back no
        end
        if not _wua_is_digit(text.slice(wua_vl_value, 0, 1)) then
            give back no
        end
        set wua_vl_dotted to no
        set wua_vl_index to 0
        while wua_vl_index < length(wua_vl_value)
            set wua_vl_char to text.slice(wua_vl_value, wua_vl_index, 1)
            if wua_vl_char is "." or wua_vl_char is "_" then
                set wua_vl_dotted to yes
            else if not _wua_is_digit(wua_vl_char) and wua_vl_char is not "-" and wua_vl_char is not "+" then
                give back no
            end
            set wua_vl_index to wua_vl_index + 1
        end
        give back wua_vl_dotted
    end

    to _wua_windows_phone_model(lower, raw)
        // Every non-parameter local uses the wua_ namespace to avoid Redblue
        // dynamic-scope collisions with caller or enclosing wwa_* bindings.
        set wua_wpm_aligned to _wua_aligned_token_view(raw)
        set wua_wpm_pos to _wua_find_agent_token(wua_wpm_aligned, "windows phone")
        if wua_wpm_pos is nothing then
            set wua_wpm_pos to _wua_find_agent_token(wua_wpm_aligned, "windows mobile")
        end
        if wua_wpm_pos is nothing then
            set wua_wpm_pos to _wua_find_agent_token(wua_wpm_aligned, "iemobile")
        end
        if wua_wpm_pos is nothing then
            give back ""
        end
        set wua_wpm_rest to text.slice(raw, wua_wpm_pos, length(raw) - wua_wpm_pos)
        set wua_wpm_close to _wua_matching_paren(wua_wpm_rest)
        if wua_wpm_close is not nothing then
            set wua_wpm_rest to text.slice(wua_wpm_rest, 0, wua_wpm_close)
        end
        // Truncated headers often keep the spoofed iOS compatibility text. Drop
        // that trailer so it cannot become part of the device model. Search an
        // ASCII-lowercased aligned copy so offsets remain valid in raw text.
        set wua_wpm_stop to text.index_of(_wua_ascii_lower(wua_wpm_rest), " like iphone")
        if wua_wpm_stop is not nothing then
            set wua_wpm_rest to text.slice(wua_wpm_rest, 0, wua_wpm_stop)
        end
        set wua_wpm_stop to text.index_of(_wua_ascii_lower(wua_wpm_rest), " mac os x")
        if wua_wpm_stop is not nothing then
            set wua_wpm_rest to text.slice(wua_wpm_rest, 0, wua_wpm_stop)
        end
        set wua_wpm_parts to text.split(wua_wpm_rest, ";")
        set wua_wpm_index to length(wua_wpm_parts) - 1
        while wua_wpm_index >= 0
            set wua_wpm_part to trim(wua_wpm_parts[wua_wpm_index])
            set wua_wpm_lower_part to _wua_ascii_lower(wua_wpm_part)
            if wua_wpm_part is not "" and wua_wpm_lower_part is not "mobile" and wua_wpm_lower_part is not "touch" and wua_wpm_lower_part is not "nokia" and wua_wpm_lower_part is not "microsoft" and wua_wpm_lower_part is not "os" and not starts_with(wua_wpm_lower_part, "os ") and not starts_with(wua_wpm_lower_part, "os/") and not starts_with(wua_wpm_lower_part, "windows phone") and not starts_with(wua_wpm_lower_part, "windows mobile") and not starts_with(wua_wpm_lower_part, "iemobile") and not starts_with(wua_wpm_lower_part, "android") and not starts_with(wua_wpm_lower_part, "trident/") and not starts_with(wua_wpm_lower_part, "rv:") and not starts_with(wua_wpm_lower_part, "arm") and not starts_with(wua_wpm_lower_part, "mobile ") and not starts_with(wua_wpm_lower_part, "safari/") and not starts_with(wua_wpm_lower_part, "version/") and not starts_with(wua_wpm_lower_part, "applewebkit") and not starts_with(wua_wpm_lower_part, "gecko/") and not text.contains(wua_wpm_lower_part, " like iphone") and not _wua_is_version_like(wua_wpm_part) and length(wua_wpm_part) > 1 then
                give back wua_wpm_part
            end
            set wua_wpm_index to wua_wpm_index - 1
        end
        give back ""
    end

    to _wua_brand_for_model(model)
        set wua_bm_model to _wua_ascii_lower(model)
        if starts_with(wua_bm_model, "sm-") or starts_with(wua_bm_model, "gt-") or starts_with(wua_bm_model, "sch-") or starts_with(wua_bm_model, "sgh-") or starts_with(wua_bm_model, "sph-") or text.contains(wua_bm_model, "samsung") then
            give back "Samsung"
        end
        if starts_with(wua_bm_model, "pixel") or text.contains(wua_bm_model, "google") or text.contains(wua_bm_model, "nexus") then
            give back "Google"
        end
        if text.contains(wua_bm_model, "huawei") or starts_with(wua_bm_model, "hwa") then
            give back "Huawei"
        end
        for each wua_hw_prefix in ["els-", "lya-", "vog-", "ane-", "mar-", "ele-", "pot-", "pra-", "tel-", "jny-", "was-", "sne-", "hma-", "clt-", "bla-", "eml-", "lon-", "mha-", "vtr-", "fig-", "lld-", "stk-", "jat-", "hry-", "hdy-", "noh-", "nxt-", "pct-"]
            if starts_with(wua_bm_model, wua_hw_prefix) then
                give back "Huawei"
            end
        end
        if text.contains(wua_bm_model, "honor") then
            give back "Honor"
        end
        for each wua_hn_prefix in ["duk-", "bvl-", "any-", "eli-", "rea-", "crt-", "rky-", "tna-", "bmh-", "fne-", "mrg-", "bkl-", "bnd-", "abr-", "agr-", "brq-", "crr-"]
            if starts_with(wua_bm_model, wua_hn_prefix) then
                give back "Honor"
            end
        end
        if text.contains(wua_bm_model, "xiaomi") or starts_with(wua_bm_model, "mi ") or text.contains(wua_bm_model, "redmi") or text.contains(wua_bm_model, "poco") then
            give back "Xiaomi"
        end
        if starts_with(wua_bm_model, "m2") and length(wua_bm_model) >= 6 then
            give back "Xiaomi"
        end
        if (starts_with(wua_bm_model, "20") or starts_with(wua_bm_model, "21") or starts_with(wua_bm_model, "22") or starts_with(wua_bm_model, "23")) and length(wua_bm_model) >= 8 then
            give back "Xiaomi"
        end
        if text.contains(wua_bm_model, "oneplus") or starts_with(wua_bm_model, "le2") or starts_with(wua_bm_model, "ne2") then
            give back "OnePlus"
        end
        if text.contains(wua_bm_model, "oppo") or starts_with(wua_bm_model, "cph") then
            give back "OPPO"
        end
        if text.contains(wua_bm_model, "vivo") or starts_with(wua_bm_model, "v2") then
            give back "vivo"
        end
        if text.contains(wua_bm_model, "motorola") or starts_with(wua_bm_model, "moto") or starts_with(wua_bm_model, "xt") then
            give back "Motorola"
        end
        if starts_with(wua_bm_model, "lg-") or starts_with(wua_bm_model, "lg") or starts_with(wua_bm_model, "lm-") then
            give back "LG"
        end
        if text.contains(wua_bm_model, "sony") or starts_with(wua_bm_model, "xperia") or starts_with(wua_bm_model, "xq-") or text.contains(wua_bm_model, "bravia") then
            give back "Sony"
        end
        if text.contains(wua_bm_model, "htc") then
            give back "HTC"
        end
        if text.contains(wua_bm_model, "nokia") or starts_with(wua_bm_model, "ta-") then
            give back "Nokia"
        end
        if starts_with(wua_bm_model, "lumia") then
            give back "Nokia"
        end
        if text.contains(wua_bm_model, "lenovo") or starts_with(wua_bm_model, "tb") then
            give back "Lenovo"
        end
        if text.contains(wua_bm_model, "asus") then
            give back "Asus"
        end
        if text.contains(wua_bm_model, "realme") or starts_with(wua_bm_model, "rmx") then
            give back "Realme"
        end
        if text.contains(wua_bm_model, "nothing") or starts_with(wua_bm_model, "a063") then
            give back "Nothing"
        end
        if text.contains(wua_bm_model, "fire phone") or starts_with(wua_bm_model, "sd4930ur") then
            give back "Amazon"
        end
        if text.contains(wua_bm_model, "amazon") or text.contains(wua_bm_model, "kindle") or (starts_with(wua_bm_model, "kf") and length(wua_bm_model) >= 4) or (starts_with(wua_bm_model, "aft") and length(wua_bm_model) >= 4) then
            give back "Amazon"
        end
        if text.contains(wua_bm_model, "nvidia") or text.contains(wua_bm_model, "shield") then
            give back "NVIDIA"
        end
        if text.contains(wua_bm_model, "blackberry") then
            give back "BlackBerry"
        end
        // Additional Android vendors commonly seen in the model slot. Match
        // the vendor as a leading word so arbitrary model text cannot donate a
        // brand by coincidence.
        for each wua_bm_extra in [
            {prefix: "tecno", name: "Tecno"},
            {prefix: "infinix", name: "Infinix"},
            {prefix: "itel", name: "itel"},
            {prefix: "zte", name: "ZTE"},
            {prefix: "meizu", name: "Meizu"},
            {prefix: "tcl", name: "TCL"},
            {prefix: "alcatel", name: "Alcatel"},
            {prefix: "sharp", name: "Sharp"},
            {prefix: "hmd", name: "HMD"},
            {prefix: "micromax", name: "Micromax"},
            {prefix: "lava", name: "Lava"},
            {prefix: "coolpad", name: "Coolpad"},
            {prefix: "gionee", name: "Gionee"},
            {prefix: "nubia", name: "Nubia"},
            {prefix: "black shark", name: "Black Shark"},
            {prefix: "redmagic", name: "RedMagic"},
            {prefix: "ulefone", name: "Ulefone"},
            {prefix: "doogee", name: "Doogee"},
            {prefix: "umidigi", name: "UMIDIGI"},
            {prefix: "cubot", name: "Cubot"},
            {prefix: "oukitel", name: "Oukitel"},
            {prefix: "hisense", name: "Hisense"},
            {prefix: "philips", name: "Philips"},
            {prefix: "panasonic", name: "Panasonic"},
            {prefix: "toshiba", name: "Toshiba"},
            {prefix: "vizio", name: "Vizio"},
            {prefix: "jvc", name: "JVC"},
            {prefix: "grundig", name: "Grundig"},
            {prefix: "vestel", name: "Vestel"}
        ]
            if starts_with(wua_bm_model, wua_bm_extra.prefix) then
                give back wua_bm_extra.name
            end
        end
        give back ""
    end

    // Normalize fullwidth ASCII and common Cyrillic/Greek confusable letters
    // to their ASCII lookalikes for device model/brand output. The rest of
    // the model pipeline still allows legitimate non-ASCII names (accented
    // Latin, CJK, emoji-free scripts) unchanged, but a visual spoof such as
    // fullwidth "Ｐｉｘｅｌ" or Cyrillic "Рixel" cannot masquerade as a known
    // model or brand.
    to _wua_normalize_model_char(character)
        if not is_text(character) or character is "" then
            give back character
        end
        set wua_nmc_bytes to bytes.from_text(character)
        set wua_nmc_len to length(wua_nmc_bytes)
        if wua_nmc_len is 3 then
            set wua_nmc_b0 to wua_nmc_bytes[0]
            set wua_nmc_b1 to wua_nmc_bytes[1]
            set wua_nmc_b2 to wua_nmc_bytes[2]
            if wua_nmc_b0 is 239 and wua_nmc_b1 >= 188 then
                // U+FF01..U+FF5E FULLWIDTH ASCII !..~
                set wua_nmc_cp to (wua_nmc_b0 - 224) * 4096 + (wua_nmc_b1 - 128) * 64 + (wua_nmc_b2 - 128)
                if wua_nmc_cp >= 65281 and wua_nmc_cp <= 65374 then
                    give back bytes.text([wua_nmc_cp - 65248])
                end
                if wua_nmc_cp is 12288 then
                    give back " "
                end
            end
        end
        if wua_nmc_len is 2 then
            set wua_nmc_b0 to wua_nmc_bytes[0]
            set wua_nmc_b1 to wua_nmc_bytes[1]
            if wua_nmc_b0 is 208 then
                // Cyrillic А В Е К М Н О Р С Т У Х
                if wua_nmc_b1 is 144 then
                    give back "A"
                end
                if wua_nmc_b1 is 146 then
                    give back "B"
                end
                if wua_nmc_b1 is 149 then
                    give back "E"
                end
                if wua_nmc_b1 is 154 then
                    give back "K"
                end
                if wua_nmc_b1 is 156 then
                    give back "M"
                end
                if wua_nmc_b1 is 157 then
                    give back "H"
                end
                if wua_nmc_b1 is 158 then
                    give back "O"
                end
                if wua_nmc_b1 is 160 then
                    give back "P"
                end
                if wua_nmc_b1 is 161 then
                    give back "C"
                end
                if wua_nmc_b1 is 162 then
                    give back "T"
                end
                if wua_nmc_b1 is 163 then
                    give back "Y"
                end
                if wua_nmc_b1 is 165 then
                    give back "X"
                end
                // Cyrillic а е о
                if wua_nmc_b1 is 176 then
                    give back "a"
                end
                if wua_nmc_b1 is 181 then
                    give back "e"
                end
                if wua_nmc_b1 is 190 then
                    give back "o"
                end
            end
            if wua_nmc_b0 is 209 then
                // Cyrillic р с у х ѕ і ј
                if wua_nmc_b1 is 128 then
                    give back "p"
                end
                if wua_nmc_b1 is 129 then
                    give back "c"
                end
                if wua_nmc_b1 is 131 then
                    give back "y"
                end
                if wua_nmc_b1 is 133 then
                    give back "x"
                end
                if wua_nmc_b1 is 133 then
                    give back "x"
                end
                if wua_nmc_b1 is 149 then
                    give back "s"
                end
                if wua_nmc_b1 is 150 then
                    give back "i"
                end
                if wua_nmc_b1 is 152 then
                    give back "j"
                end
            end
            if wua_nmc_b0 is 206 then
                // Greek Α Β Ε Ζ Η Ι Κ Μ Ν Ο Ρ Τ Υ Χ
                if wua_nmc_b1 is 145 then
                    give back "A"
                end
                if wua_nmc_b1 is 146 then
                    give back "B"
                end
                if wua_nmc_b1 is 149 then
                    give back "E"
                end
                if wua_nmc_b1 is 150 then
                    give back "Z"
                end
                if wua_nmc_b1 is 151 then
                    give back "H"
                end
                if wua_nmc_b1 is 153 then
                    give back "I"
                end
                if wua_nmc_b1 is 154 then
                    give back "K"
                end
                if wua_nmc_b1 is 156 then
                    give back "M"
                end
                if wua_nmc_b1 is 157 then
                    give back "N"
                end
                if wua_nmc_b1 is 159 then
                    give back "O"
                end
                if wua_nmc_b1 is 161 then
                    give back "P"
                end
                if wua_nmc_b1 is 164 then
                    give back "T"
                end
                if wua_nmc_b1 is 165 then
                    give back "Y"
                end
                if wua_nmc_b1 is 167 then
                    give back "X"
                end
                // Greek α ε ι κ ν ο
                if wua_nmc_b1 is 177 then
                    give back "a"
                end
                if wua_nmc_b1 is 181 then
                    give back "e"
                end
                if wua_nmc_b1 is 185 then
                    give back "i"
                end
                if wua_nmc_b1 is 186 then
                    give back "k"
                end
                if wua_nmc_b1 is 189 then
                    give back "v"
                end
                if wua_nmc_b1 is 191 then
                    give back "o"
                end
            end
            if wua_nmc_b0 is 207 then
                // Greek ρ τ υ χ
                if wua_nmc_b1 is 129 then
                    give back "p"
                end
                if wua_nmc_b1 is 132 then
                    give back "t"
                end
                if wua_nmc_b1 is 133 then
                    give back "u"
                end
                if wua_nmc_b1 is 135 then
                    give back "x"
                end
            end
        end
        give back character
    end

    // Single-pass model sanitizer over a small byte-capped candidate: trim,
    // normalize fullwidth/confusable characters, replace controls/line
    // separators/blocked punctuation with a space, drop invisible marks,
    // collapse whitespace, and enforce a final codepoint-aligned 128-byte cap.
    // No full-string Unicode marker loops over hostile raw input are performed.
    to _wua_sanitize_model(value)
        if not is_text(value) then
            give back ""
        end
        set wua_sm_clean to _wua_cap_bytes(value, WUA_MAX_MODEL_PRECAP)
        set wua_sm_clean to trim(wua_sm_clean)
        if wua_sm_clean is "" then
            give back ""
        end
        set wua_sm_chars to []
        set wua_sm_pending_space to no
        set wua_sm_i to 0
        set wua_sm_limit to length(wua_sm_clean)
        while wua_sm_i < wua_sm_limit
            set wua_sm_char to _wua_normalize_model_char(text.slice(wua_sm_clean, wua_sm_i, 1))
            if _wua_is_model_space_char(wua_sm_char) or wua_sm_char is " " or text.contains(WUA_MODEL_BLOCKED, wua_sm_char) then
                set wua_sm_pending_space to yes
            else if not _wua_is_unsafe_char(wua_sm_char) then
                if wua_sm_pending_space and length(wua_sm_chars) > 0 then
                    append("wua_sm_chars", " ")
                end
                append("wua_sm_chars", wua_sm_char)
                set wua_sm_pending_space to no
            end
            set wua_sm_i to wua_sm_i + 1
        end
        set wua_sm_clean to text.join(wua_sm_chars, "")
        give back trim(_wua_cap_bytes(wua_sm_clean, WUA_MAX_MODEL))
    end

    to _wua_device_info(lower, raw, device_type_value, os_name)
        set wua_dev_brand to ""
        set wua_dev_model to ""
        set wua_dev_model_sanitized to no

        if _wua_has_any_platform(lower, ["windows phone", "windows mobile", "iemobile"]) then
            set wua_dev_model to _wua_windows_phone_model(lower, raw)
            set wua_dev_brand to _wua_brand_for_model(wua_dev_model)
            if wua_dev_brand is "" and _wua_has_platform_token(lower, "nokia") then
                set wua_dev_brand to "Nokia"
            end
            if wua_dev_brand is "" and _wua_has_platform_token(lower, "microsoft") then
                set wua_dev_brand to "Microsoft"
            end
        else if os_name is "iOS" and _wua_has_platform_token(lower, "ipod") and not _wua_has_any_platform(lower, ["nintendo", "playstation", "xbox"]) then
            set wua_dev_brand to "Apple"
            set wua_dev_model to "iPod"
        else if os_name is "iOS" and _wua_has_platform_token(lower, "iphone") and not _wua_has_any_platform(lower, ["nintendo", "playstation", "xbox"]) then
            set wua_dev_brand to "Apple"
            set wua_dev_model to "iPhone"
        else if os_name is "iOS" and _wua_has_platform_token(lower, "ipad") and not _wua_has_any_platform(lower, ["nintendo", "playstation", "xbox"]) then
            set wua_dev_brand to "Apple"
            set wua_dev_model to "iPad"
        else if _wua_has_platform_token(lower, "apple watch") then
            set wua_dev_brand to "Apple"
            set wua_dev_model to "Apple Watch"
        else if starts_with(lower, "appletv") or _wua_has_any_platform(lower, ["appletv", "apple tv"]) then
            set wua_dev_brand to "Apple"
            set wua_dev_model to "Apple TV"
        else if _wua_is_desktop_mode_ipad(lower) then
            set wua_dev_brand to "Apple"
            set wua_dev_model to "iPad"
        else if os_name is "macOS" and _wua_has_platform_token(lower, "macintosh") then
            set wua_dev_brand to "Apple"
            set wua_dev_model to "Mac"
        else         if _wua_has_any_platform(lower, ["playstation 5", "playstation5"]) then
            set wua_dev_brand to "Sony"
            set wua_dev_model to "PlayStation 5"
        else if _wua_has_any_platform(lower, ["playstation 4", "playstation4"]) then
            set wua_dev_brand to "Sony"
            set wua_dev_model to "PlayStation 4"
        else if _wua_has_platform_token(lower, "playstation vita") then
            set wua_dev_brand to "Sony"
            set wua_dev_model to "PlayStation Vita"
        else if _wua_has_any_platform(lower, ["playstation portable", "psp"]) then
            set wua_dev_brand to "Sony"
            set wua_dev_model to "PlayStation Portable"
        else if _wua_has_any_platform(lower, ["playstation 3", "playstation3"]) then
            set wua_dev_brand to "Sony"
            set wua_dev_model to "PlayStation 3"
        else if _wua_has_platform_token(lower, "playstation") then
            set wua_dev_brand to "Sony"
            set wua_dev_model to "PlayStation"
        else if _wua_has_any_platform(lower, ["xbox series x", "xboxseriesx"]) then
            set wua_dev_brand to "Microsoft"
            set wua_dev_model to "Xbox Series X"
        else if _wua_has_any_platform(lower, ["xbox series s", "xboxseriess"]) then
            set wua_dev_brand to "Microsoft"
            set wua_dev_model to "Xbox Series S"
        else if _wua_has_any_platform(lower, ["xbox one", "xboxone"]) then
            set wua_dev_brand to "Microsoft"
            set wua_dev_model to "Xbox One"
        else if _wua_has_platform_token(lower, "xbox") then
            set wua_dev_brand to "Microsoft"
            set wua_dev_model to "Xbox"
        else if _wua_has_any_platform(lower, ["nintendo switch", "nintendoswitch"]) then
            set wua_dev_brand to "Nintendo"
            set wua_dev_model to "Switch"
        else if _wua_has_any_platform(lower, ["new nintendo 3ds", "new nintendo3ds"]) then
            set wua_dev_brand to "Nintendo"
            set wua_dev_model to "New Nintendo 3DS"
        else if _wua_has_any_platform(lower, ["nintendo 3ds", "nintendo3ds"]) then
            set wua_dev_brand to "Nintendo"
            set wua_dev_model to "Nintendo 3DS"
        else if _wua_has_any_platform(lower, ["nintendo dsi", "nintendodsi"]) then
            set wua_dev_brand to "Nintendo"
            set wua_dev_model to "Nintendo DSi"
        else if _wua_has_any_platform(lower, ["nintendo wiiu", "nintendo wii u", "nintendowiiu"]) then
            set wua_dev_brand to "Nintendo"
            set wua_dev_model to "Wii U"
        else if _wua_has_any_platform(lower, ["nintendo wii", "nintendowii"]) then
            set wua_dev_brand to "Nintendo"
            set wua_dev_model to "Wii"
        else if _wua_has_platform_token(lower, "nintendo") then
            set wua_dev_brand to "Nintendo"
            set wua_dev_model to "Nintendo"
        else if _wua_has_any_platform(lower, ["fire phone", "sd4930ur"]) then
            set wua_dev_brand to "Amazon"
            set wua_dev_model to "Fire Phone"
        else if _wua_has_any_platform(lower, ["fire tv", "firetv"]) or (_wua_has_any_model_prefix(lower, ["aftb", "aftk", "aftm", "aftn", "aftr", "afts", "aftt"]) and (_wua_has_platform_token(lower, "silk") or not _wua_has_platform_token(lower, "mobile"))) then
            set wua_dev_brand to "Amazon"
            set wua_dev_model to "Fire TV"
        else if _wua_has_any_platform(lower, ["crkey", "chromecast"]) then
            set wua_dev_brand to "Google"
            set wua_dev_model to "Chromecast"
        else if _wua_has_roku_token(lower) then
            set wua_dev_brand to "Roku"
            set wua_dev_model to "Roku"
        else if _wua_has_platform_token(lower, "kindle") or (_wua_has_any_model_prefix(lower, ["kft", "kfa", "kfg", "kfk", "kfm", "kfo", "kfs", "kfj"]) and not _wua_has_platform_token(lower, "mobile") and not _wua_has_platform_token(lower, "phone")) or (_wua_has_platform_token(lower, "silk") and not _wua_has_platform_token(lower, "mobile")) then
            set wua_dev_brand to "Amazon"
            set wua_dev_model to "Kindle"
        else if _wua_has_platform_token(lower, "web0s") or _wua_has_any_platform(lower, ["webos tv", "netcast"]) then
            set wua_dev_brand to "LG"
            set wua_dev_model to "LG TV"
        else if device_type_value is "tv" and _wua_has_platform_token(lower, "tizen") then
            set wua_dev_brand to "Samsung"
            set wua_dev_model to "Samsung TV"
        else if _wua_has_platform_token(lower, "android") then
            set wua_dev_model to _wua_android_model(lower, raw)
            set wua_dev_model_sanitized to yes
            set wua_dev_brand to _wua_brand_for_model(wua_dev_model)
            set wua_dev_model to _wua_strip_vendor_prefix(wua_dev_model)
        else if _wua_has_platform_token(lower, "cros") then
            set wua_dev_brand to "Google"
            set wua_dev_model to "Chromebook"
        else if _wua_has_platform_token(lower, "vizio") then
            set wua_dev_brand to "Vizio"
            set wua_dev_model to "Vizio TV"
        end

        set wua_dev_brand to _wua_sanitize_model(wua_dev_brand)
        if not wua_dev_model_sanitized then
            set wua_dev_model to _wua_sanitize_model(wua_dev_model)
        end
        give back {
            type: device_type_value,
            brand: wua_dev_brand,
            vendor: wua_dev_brand,
            model: wua_dev_model,
            family: wua_dev_model
        }
    end

    // CPU detection uses token boundaries so ordinary words such as
    // "appcache", "charm", or "alarm" are not mistaken for ppc/arm.
    // CPU markers must not be inferred from URL paths or embedded inside
    // unrelated product words. Prefix matches cover ABI spellings such as
    // armv7l/ppc64le while still requiring a token edge before the marker.
    to _wua_has_cpu_prefix(lower, token)
        if token is "" then
            give back no
        end
        for each wua_cp_index in _wua_literal_positions(lower, token)
            set wua_cp_before to ""
            if wua_cp_index > 0 then
                set wua_cp_before to text.slice(lower, wua_cp_index - 1, 1)
            end
            if _wua_is_token_edge(wua_cp_before) then
                give back yes
            end
        end
        give back no
    end

    to _wua_cpu_arch(lower)
        // armv8l is the 32-bit ARMv8 ABI and must be checked before the
        // 64-bit armv8/aarch64 forms.
        if _wua_has_cpu_prefix(lower, "armv8l") then
            give back "arm"
        end
        if _wua_has_platform_token(lower, "arm64") or _wua_has_cpu_prefix(lower, "aarch64") or _wua_has_platform_token(lower, "armv8") then
            give back "arm64"
        end
        if _wua_has_platform_token(lower, "arm") or _wua_has_platform_token(lower, "aarch32") or _wua_has_cpu_prefix(lower, "armv7") or _wua_has_cpu_prefix(lower, "armv6") or _wua_has_cpu_prefix(lower, "armv5") or _wua_has_cpu_prefix(lower, "armeabi") then
            give back "arm"
        end
        if _wua_has_platform_token(lower, "x86_64") or _wua_has_platform_token(lower, "x64") or _wua_has_platform_token(lower, "win64") or _wua_has_platform_token(lower, "amd64") or _wua_has_platform_token(lower, "wow64") or _wua_has_cpu_prefix(lower, "x86-64") then
            give back "amd64"
        end
        if _wua_has_platform_token(lower, "i386") or _wua_has_platform_token(lower, "i486") or _wua_has_platform_token(lower, "i586") or _wua_has_platform_token(lower, "i686") or _wua_has_platform_token(lower, "x86") then
            give back "x86"
        end
        if _wua_has_platform_token(lower, "ia64") then
            give back "ia64"
        end
        if _wua_has_platform_token(lower, "ppc") or _wua_has_cpu_prefix(lower, "ppc64") or _wua_has_cpu_prefix(lower, "powerpc") then
            give back "ppc"
        end
        give back ""
    end

    // Strict context helpers. The parse_user_agent raw/user_agent/ua/string
    // fields are markup/control-safe display echoes, not boundary-safe
    // serialization. These helpers enforce an explicit allowlist/escaping
    // contract for shell arguments, path segments, and HTML attributes.
    // Maximum byte length of any serializer result. Escaped output is capped
    // after expansion (not just the input), so quote/backslash/entity floods
    // cannot amplify a bounded header past the storage/logging bound.
    to _wua_trim_odd_trailing(value, marker, limit)
        set wua_tot_out to _wua_cap_bytes(value, limit)
        if wua_tot_out is "" then
            give back ""
        end
        set wua_tot_run to 0
        set wua_tot_i to length(wua_tot_out) - 1
        while wua_tot_i >= 0
            if text.slice(wua_tot_out, wua_tot_i, 1) is not marker then
                break
            end
            set wua_tot_run to wua_tot_run + 1
            set wua_tot_i to wua_tot_i - 1
        end
        if wua_tot_run > 0 and wua_tot_run - 2 * floor(wua_tot_run / 2) is 1 then
            give back text.slice(wua_tot_out, 0, length(wua_tot_out) - 1)
        end
        give back wua_tot_out
    end

    to _wua_trim_incomplete_entity(value)
        if not is_text(value) or value is "" then
            give back ""
        end
        set wua_tie_i to length(value) - 1
        while wua_tie_i >= 0
            set wua_tie_char to text.slice(value, wua_tie_i, 1)
            if wua_tie_char is ";" then
                give back value
            end
            if wua_tie_char is "&" then
                give back text.slice(value, 0, wua_tie_i)
            end
            set wua_tie_i to wua_tie_i - 1
        end
        give back value
    end

    to _wua_shell_escape_content(value)
        give back text.replace(value, bytes.text([39]), bytes.text([39, 92, 39, 39]))
    end

    to shell_quote(value)
        set wua_sq_clean to _wua_cap_bytes(_wua_input(value), WUA_MAX_RAW)
        set wua_sq_clean to _wua_replace_unsafe_unicode(wua_sq_clean, " ", no)
        set wua_sq_escaped to _wua_shell_escape_content(wua_sq_clean)
        set wua_sq_limit to WUA_MAX_RAW - 2
        if length(bytes.from_text(wua_sq_escaped)) > wua_sq_limit then
            // Binary-search the largest input prefix whose escaped form fits
            // within the post-escape cap (including the two outer quotes);
            // this never cuts a '\'' sequence.
            set wua_sq_lo to 0
            set wua_sq_hi to length(wua_sq_clean)
            while wua_sq_lo < wua_sq_hi
                set wua_sq_mid to floor((wua_sq_lo + wua_sq_hi + 1) / 2)
                set wua_sq_candidate to _wua_shell_escape_content(text.slice(wua_sq_clean, 0, wua_sq_mid))
                if length(bytes.from_text(wua_sq_candidate)) <= wua_sq_limit then
                    set wua_sq_lo to wua_sq_mid
                else
                    set wua_sq_hi to wua_sq_mid - 1
                end
            end
            set wua_sq_escaped to _wua_shell_escape_content(text.slice(wua_sq_clean, 0, wua_sq_lo))
        end
        give back bytes.text([39]) + wua_sq_escaped + bytes.text([39])
    end

    to html_attribute_escape(value)
        set wua_ha_clean to _wua_cap_bytes(_wua_input(value), WUA_MAX_RAW)
        set wua_ha_clean to _wua_replace_unsafe_unicode(wua_ha_clean, " ", no)
        set wua_ha_clean to text.replace(wua_ha_clean, "&", "&amp;")
        set wua_ha_clean to text.replace(wua_ha_clean, "<", "&lt;")
        set wua_ha_clean to text.replace(wua_ha_clean, ">", "&gt;")
        set wua_ha_clean to text.replace(wua_ha_clean, bytes.text([34]), "&quot;")
        set wua_ha_clean to text.replace(wua_ha_clean, bytes.text([39]), "&#39;")
        // Unquoted HTML attribute values also end at ASCII whitespace or '=',
        // and legacy parsers treat backtick as a quote delimiter. Encode those
        // characters too so the helper is safe in quoted and unquoted slots.
        set wua_ha_clean to text.replace(wua_ha_clean, "=", "&#61;")
        set wua_ha_clean to text.replace(wua_ha_clean, bytes.text([96]), "&#96;")
        set wua_ha_clean to text.replace(wua_ha_clean, " ", "&#32;")
        set wua_ha_clean to _wua_trim_incomplete_entity(_wua_cap_bytes(wua_ha_clean, WUA_MAX_RAW))
        give back wua_ha_clean
    end

    // Strict data-serialization helpers for structured logs. Raw echo fields
    // preserve readable UA delimiters (commas, semicolons, equals, colons,
    // spaces), which are injection characters in unquoted CSV or logfmt lines.
    // These helpers sanitize controls/invisible Unicode then wrap and escape
    // the whole value so delimiters cannot break out of one field.
    // Spreadsheet formula prefixes are dangerous even inside a quoted CSV
    // field: Excel/Sheets evaluate a cell whose first non-whitespace character
    // is '=', '+', '-', or '@'. Detect that condition after sanitization.
    to _wua_csv_formula_risk(value)
        if not is_text(value) or value is "" then
            give back no
        end
        set wua_cfr_i to 0
        set wua_cfr_limit to length(value)
        while wua_cfr_i < wua_cfr_limit
            set wua_cfr_char to text.slice(value, wua_cfr_i, 1)
            if wua_cfr_char is " " or wua_cfr_char is bytes.text([9]) or wua_cfr_char is bytes.text([10]) or wua_cfr_char is bytes.text([13]) or _wua_is_model_space_char(wua_cfr_char) or _wua_is_unsafe_char(wua_cfr_char) then
                set wua_cfr_i to wua_cfr_i + 1
            else
                break
            end
        end
        if wua_cfr_i >= wua_cfr_limit then
            give back no
        end
        set wua_cfr_first to text.slice(value, wua_cfr_i, 1)
        if wua_cfr_first is "=" or wua_cfr_first is "+" or wua_cfr_first is "-" or wua_cfr_first is "@" then
            give back yes
        end
        give back no
    end

    to csv_quote(value)
        set wua_cq_clean to _wua_cap_bytes(_wua_input(value), WUA_MAX_RAW)
        set wua_cq_clean to _wua_replace_unsafe_unicode(wua_cq_clean, " ", no)
        // Neutralize spreadsheet formula-leading cells (including after
        // leading whitespace) with a leading apostrophe before RFC 4180
        // quoting. Keep the overall byte cap intact when the prefix is added.
        if _wua_csv_formula_risk(wua_cq_clean) then
            if length(bytes.from_text(wua_cq_clean)) >= WUA_MAX_RAW then
                set wua_cq_clean to _wua_cap_bytes(wua_cq_clean, WUA_MAX_RAW - 1)
            end
            set wua_cq_clean to bytes.text([39]) + wua_cq_clean
        end
        // RFC 4180 CSV escaping: double every double quote and always wrap the
        // field in quotes so commas and whitespace stay inside the field. Cap
        // the escaped payload (and drop a half-cut doubled quote pair) so the
        // complete output including the two outer quotes stays within WUA_MAX_RAW.
        set wua_cq_clean to _wua_replace_if_found(wua_cq_clean, bytes.text([34]), bytes.text([34, 34]))
        set wua_cq_clean to _wua_trim_odd_trailing(wua_cq_clean, bytes.text([34]), WUA_MAX_RAW - 2)
        give back bytes.text([34]) + wua_cq_clean + bytes.text([34])
    end

    // logfmt quoted value: escape backslashes and double quotes, sanitize
    // controls/line breaks/invisible Unicode so a value cannot terminate the
    // quote or add another key=value pair outside the quoted payload.
    to logfmt_quote(value)
        set wua_lq_clean to _wua_cap_bytes(_wua_input(value), WUA_MAX_RAW)
        set wua_lq_clean to _wua_replace_unsafe_unicode(wua_lq_clean, " ", no)
        set wua_lq_clean to _wua_replace_if_found(wua_lq_clean, bytes.text([92]), bytes.text([92, 92]))
        set wua_lq_clean to _wua_replace_if_found(wua_lq_clean, bytes.text([34]), bytes.text([92, 34]))
        // Cap post-escape output including the two outer quotes and never
        // leave a dangling escape backslash before the closing quote.
        set wua_lq_clean to _wua_trim_odd_trailing(wua_lq_clean, bytes.text([92]), WUA_MAX_RAW - 2)
        give back bytes.text([34]) + wua_lq_clean + bytes.text([34])
    end

    // Single path segment with only ASCII letters, digits, dot, underscore,
    // and hyphen. Every other character (including slash, backslash,
    // percent, quotes, and controls) becomes underscore, and dot-dot runs
    // collapse so the result can never be "." or ".." or traverse upward.
    // Non-text inputs fail closed to "_" just like empty text, so callers
    // concatenating dir + "/" + safe_path_segment(value) never receive an
    // empty trailing or parent path component.
    to safe_path_segment(value)
        if not is_text(value) then
            give back "_"
        end
        set wua_sp_text to _wua_cap_bytes(value, WUA_MAX_SEGMENT)
        if wua_sp_text is "" then
            give back "_"
        end
        set wua_sp_allowed to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-"
        set wua_sp_chars to []
        set wua_sp_i to 0
        while wua_sp_i < length(wua_sp_text)
            set wua_sp_char to text.slice(wua_sp_text, wua_sp_i, 1)
            if text.index_of(wua_sp_allowed, wua_sp_char) is nothing then
                append("wua_sp_chars", "_")
            else
                append("wua_sp_chars", wua_sp_char)
            end
            set wua_sp_i to wua_sp_i + 1
        end
        set wua_sp_out to text.join(wua_sp_chars, "")
        while text.index_of(wua_sp_out, "..") is not nothing
            set wua_sp_out to text.replace(wua_sp_out, "..", "_")
        end
        if wua_sp_out is "." or wua_sp_out is ".." or wua_sp_out is "" then
            set wua_sp_out to "_"
        end
        // Normalize aliases and reserved names, then re-check after the final
        // 255-byte slice: prefixing a reserved name can push a 255-byte value
        // over the cap and cutting it back can expose a trailing dot alias.
        set wua_sp_guard to 0
        while wua_sp_guard < 3
            if length(wua_sp_out) > WUA_MAX_SEGMENT then
                set wua_sp_out to text.slice(wua_sp_out, 0, WUA_MAX_SEGMENT)
            end
            if wua_sp_out is "." or wua_sp_out is ".." or wua_sp_out is "" then
                set wua_sp_out to "_"
            end
            // Windows strips trailing dots from a path segment, so "foo."
            // aliases "foo"; replace a trailing dot instead of emitting one.
            if text.slice(wua_sp_out, length(wua_sp_out) - 1, 1) is "." then
                set wua_sp_out to text.slice(wua_sp_out, 0, length(wua_sp_out) - 1) + "_"
            end
            // Windows reserved device names (including extension forms such
            // as CON.txt) are unsafe as ordinary segment names, even after
            // path character sanitization. Prefix them rather than moving on.
            set wua_sp_lower to _wua_ascii_lower(wua_sp_out)
            set wua_sp_reserved_hit to no
            for each wua_sp_reserved in ["con", "prn", "aux", "nul", "conin$", "conout$", "clock$", "com0", "com1", "com2", "com3", "com4", "com5", "com6", "com7", "com8", "com9", "lpt0", "lpt1", "lpt2", "lpt3", "lpt4", "lpt5", "lpt6", "lpt7", "lpt8", "lpt9"]
                if wua_sp_lower is wua_sp_reserved or starts_with(wua_sp_lower, wua_sp_reserved + ".") then
                    set wua_sp_reserved_hit to yes
                    break
                end
            end
            if not wua_sp_reserved_hit then
                break
            end
            set wua_sp_out to "_" + wua_sp_out
            set wua_sp_guard to wua_sp_guard + 1
        end
        if length(wua_sp_out) > WUA_MAX_SEGMENT then
            set wua_sp_out to text.slice(wua_sp_out, 0, WUA_MAX_SEGMENT)
        end
        if text.slice(wua_sp_out, length(wua_sp_out) - 1, 1) is "." then
            set wua_sp_out to text.slice(wua_sp_out, 0, length(wua_sp_out) - 1) + "_"
        end
        give back wua_sp_out
    end

    to parse_user_agent(value)
        set wua_parse_input to _wua_input(value)
        set wua_parse_raw_original to _wua_cap_bytes(wua_parse_input, WUA_MAX_RAW)
        set wua_parse_raw to wua_parse_raw_original
        set wua_parse_scan to _wua_scan_raw(value)
        set wua_parse_lower to _wua_token_lower(wua_parse_scan)
        set wua_parse_bot_info to _wua_bot_info(wua_parse_lower)
        set wua_parse_browser_detail to _wua_browser_and_bot(wua_parse_lower, wua_parse_bot_info)
        set wua_parse_browser to _wua_field(wua_parse_browser_detail, "browser", {name: WUA_UNKNOWN, version: "", engine: WUA_UNKNOWN, engine_version: ""})
        set wua_parse_os to _wua_os_info(wua_parse_lower)
        set wua_parse_browser_name to _wua_field(wua_parse_browser, "name", WUA_UNKNOWN)
        set wua_parse_os_name to _wua_field(wua_parse_os, "name", WUA_UNKNOWN)
        set wua_parse_bot to _wua_field(wua_parse_browser_detail, "bot", no)
        set wua_parse_device_type to _wua_device_type_from(wua_parse_lower, wua_parse_os_name, wua_parse_browser_name, wua_parse_bot)
        set wua_parse_device to _wua_device_info(wua_parse_lower, wua_parse_scan, wua_parse_device_type, wua_parse_os_name)
        set wua_parse_raw_safe to _wua_sanitize_raw(wua_parse_raw)
        set wua_parse_public_original to wua_parse_raw
        if wua_parse_raw_safe is not wua_parse_raw then
            set wua_parse_public_original to _wua_encode_original_input(wua_parse_raw, wua_parse_raw_safe)
        else
            if starts_with(wua_parse_raw, WUA_ENCODED_ORIGINAL_PREFIX) then
                set wua_parse_public_original to _wua_encode_original_input(wua_parse_raw, wua_parse_raw_safe)
            end
        end
        set wua_parse_browser_version to _wua_field(wua_parse_browser, "version", "")
        set wua_parse_engine to _wua_field(wua_parse_browser, "engine", WUA_UNKNOWN)
        set wua_parse_engine_version to _wua_field(wua_parse_browser, "engine_version", "")
        set wua_parse_os_version to _wua_field(wua_parse_os, "version", "")
        set wua_parse_browser_major to _wua_version_part(wua_parse_browser_version, 0)
        set wua_parse_browser_minor to _wua_version_part(wua_parse_browser_version, 1)
        set wua_parse_browser_patch to _wua_version_part(wua_parse_browser_version, 2)
        set wua_parse_os_major to _wua_field(wua_parse_os, "major", "")
        set wua_parse_os_minor to _wua_field(wua_parse_os, "minor", "")
        set wua_parse_os_patch to _wua_field(wua_parse_os, "patch", "")
        set wua_parse_cpu to _wua_cpu_arch(wua_parse_lower)

        set wua_parse_is_mobile to wua_parse_device_type is "mobile"
        set wua_parse_is_tablet to wua_parse_device_type is "tablet"
        set wua_parse_is_desktop to wua_parse_device_type is "desktop"
        set wua_parse_is_bot to wua_parse_bot
        set wua_parse_is_tv to wua_parse_device_type is "tv"
        set wua_parse_is_console to wua_parse_device_type is "console"
        set wua_parse_is_wearable to wua_parse_device_type is "wearable"
        set wua_parse_is_touch to wua_parse_is_mobile or wua_parse_is_tablet or _wua_has_token(wua_parse_lower, "touch") or _wua_has_token(wua_parse_lower, "touchscreen")
        set wua_parse_is_email to _wua_has_token(wua_parse_lower, "thunderbird") or _wua_has_token(wua_parse_lower, "outlook") or _wua_has_token(wua_parse_lower, "apple mail") or _wua_has_token(wua_parse_lower, "yahoo mail") or _wua_has_token(wua_parse_lower, "aol mail") or _wua_has_token(wua_parse_lower, "lotus notes") or _wua_has_token(wua_parse_lower, "lotus-notes")

        give back {
            user_agent: wua_parse_raw_safe,
            ua: wua_parse_raw_safe,
            raw: wua_parse_raw_safe,
            string: wua_parse_raw_safe,
            original_input: wua_parse_public_original,
            browser: wua_parse_browser_name,
            browser_name: wua_parse_browser_name,
            browser_family: wua_parse_browser_name,
            browser_version: wua_parse_browser_version,
            browser_version_string: wua_parse_browser_version,
            browser_major: wua_parse_browser_major,
            browser_minor: wua_parse_browser_minor,
            browser_patch: wua_parse_browser_patch,
            browser_info: {
                name: wua_parse_browser_name,
                family: wua_parse_browser_name,
                version: wua_parse_browser_version,
                version_string: wua_parse_browser_version,
                major: wua_parse_browser_major,
                minor: wua_parse_browser_minor,
                patch: wua_parse_browser_patch
            },
            engine: wua_parse_engine,
            engine_name: wua_parse_engine,
            engine_version: wua_parse_engine_version,
            os: wua_parse_os_name,
            os_name: wua_parse_os_name,
            os_family: wua_parse_os_name,
            os_version: wua_parse_os_version,
            os_version_string: wua_parse_os_version,
            os_major: wua_parse_os_major,
            os_minor: wua_parse_os_minor,
            os_patch: wua_parse_os_patch,
            os_info: {
                name: wua_parse_os_name,
                family: wua_parse_os_name,
                version: wua_parse_os_version,
                version_string: wua_parse_os_version,
                major: wua_parse_os_major,
                minor: wua_parse_os_minor,
                patch: wua_parse_os_patch
            },
            device: wua_parse_device_type,
            device_type: wua_parse_device_type,
            device_brand: _wua_field(wua_parse_device, "brand", ""),
            device_vendor: _wua_field(wua_parse_device, "vendor", ""),
            device_model: _wua_field(wua_parse_device, "model", ""),
            device_family: _wua_field(wua_parse_device, "family", ""),
            device_info: wua_parse_device,
            cpu: wua_parse_cpu,
            cpu_architecture: wua_parse_cpu,
            is_mobile: wua_parse_is_mobile,
            is_tablet: wua_parse_is_tablet,
            is_desktop: wua_parse_is_desktop,
            is_pc: wua_parse_is_desktop,
            is_bot: wua_parse_is_bot,
            is_tv: wua_parse_is_tv,
            is_smarttv: wua_parse_is_tv,
            is_console: wua_parse_is_console,
            is_wearable: wua_parse_is_wearable,
            is_touch_capable: wua_parse_is_touch,
            is_email_client: wua_parse_is_email,
            bot: wua_parse_is_bot,
            mobile: wua_parse_is_mobile,
            tablet: wua_parse_is_tablet,
            desktop: wua_parse_is_desktop
        }
    end

    to parse(value)
        give back parse_user_agent(value)
    end

    to browser_name(value)
        give back _wua_field(_wua_browser_info(_wua_lower(value)), "name", WUA_UNKNOWN)
    end

    to browser_version(value)
        give back _wua_field(_wua_browser_info(_wua_lower(value)), "version", "")
    end

    to os_name(value)
        give back _wua_field(_wua_os_info(_wua_lower(value)), "name", WUA_UNKNOWN)
    end

    to os_version(value)
        give back _wua_field(_wua_os_info(_wua_lower(value)), "version", "")
    end

    to device_type(value)
        set wua_dt_lower to _wua_lower(value)
        set wua_dt_os_info to _wua_os_info(wua_dt_lower)
        set wua_dt_browser_detail to _wua_browser_and_bot(wua_dt_lower, _wua_bot_info(wua_dt_lower))
        set wua_dt_os to _wua_field(wua_dt_os_info, "name", WUA_UNKNOWN)
        set wua_dt_browser to _wua_field(_wua_field(wua_dt_browser_detail, "browser", nothing), "name", WUA_UNKNOWN)
        set wua_dt_bot to _wua_field(wua_dt_browser_detail, "bot", no)
        give back _wua_device_type_from(wua_dt_lower, wua_dt_os, wua_dt_browser, wua_dt_bot)
    end

    to device_brand(value)
        set wua_db_raw to _wua_scan_raw(value)
        set wua_db_lower to _wua_token_lower(wua_db_raw)
        set wua_db_os_info to _wua_os_info(wua_db_lower)
        set wua_db_os to _wua_field(wua_db_os_info, "name", WUA_UNKNOWN)
        set wua_db_detail to _wua_browser_and_bot(wua_db_lower, _wua_bot_info(wua_db_lower))
        set wua_db_browser to _wua_field(_wua_field(wua_db_detail, "browser", nothing), "name", WUA_UNKNOWN)
        set wua_db_bot to _wua_field(wua_db_detail, "bot", no)
        set wua_db_type to _wua_device_type_from(wua_db_lower, wua_db_os, wua_db_browser, wua_db_bot)
        give back _wua_field(_wua_device_info(wua_db_lower, wua_db_raw, wua_db_type, wua_db_os), "brand", "")
    end

    to device_model(value)
        set wua_dm_raw to _wua_scan_raw(value)
        set wua_dm_lower to _wua_token_lower(wua_dm_raw)
        set wua_dm_os_info to _wua_os_info(wua_dm_lower)
        set wua_dm_os to _wua_field(wua_dm_os_info, "name", WUA_UNKNOWN)
        set wua_dm_detail to _wua_browser_and_bot(wua_dm_lower, _wua_bot_info(wua_dm_lower))
        set wua_dm_browser to _wua_field(_wua_field(wua_dm_detail, "browser", nothing), "name", WUA_UNKNOWN)
        set wua_dm_bot to _wua_field(wua_dm_detail, "bot", no)
        set wua_dm_type to _wua_device_type_from(wua_dm_lower, wua_dm_os, wua_dm_browser, wua_dm_bot)
        give back _wua_field(_wua_device_info(wua_dm_lower, wua_dm_raw, wua_dm_type, wua_dm_os), "model", "")
    end

    to engine_name(value)
        give back _wua_field(_wua_browser_info(_wua_lower(value)), "engine", WUA_UNKNOWN)
    end

    to engine_version(value)
        give back _wua_field(_wua_browser_info(_wua_lower(value)), "engine_version", "")
    end

    to is_mobile(value)
        give back device_type(value) is "mobile"
    end

    to is_tablet(value)
        give back device_type(value) is "tablet"
    end

    to is_desktop(value)
        give back device_type(value) is "desktop"
    end

    to is_bot(value)
        give back _wua_is_bot(_wua_lower(value))
    end

    to is_tv(value)
        give back device_type(value) is "tv"
    end

    to is_console(value)
        give back device_type(value) is "console"
    end

    to is_wearable(value)
        give back device_type(value) is "wearable"
    end

    export parse_user_agent, parse, browser_name, browser_version, os_name, os_version, device_type, device_brand, device_model, engine_name, engine_version, is_mobile, is_tablet, is_desktop, is_bot, is_tv, is_console, is_wearable, shell_quote, html_attribute_escape, safe_path_segment, csv_quote, logfmt_quote
end
