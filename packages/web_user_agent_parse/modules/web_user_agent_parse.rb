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

    // Real User-Agent values are a few hundred bytes. Cap the portion used for
    // token matching so a malicious or corrupted header cannot force the
    // parser to scan an unbounded string. The original text is still returned
    // unchanged in the user_agent/ua/raw/string fields.
    constant WUA_MAX_SCAN to 16384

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

    // Accept either a raw header value or a record returned by parse_user_agent.
    to _wua_input(value)
        if is_text(value) then
            give back value
        end
        if is_record(value) then
            for each wua_input_key in ["user_agent", "ua", "raw", "string"]
                if wua_input_key is in keys(value) then
                    set wua_input_value to collections.field(value, wua_input_key)
                    if is_text(wua_input_value) then
                        give back wua_input_value
                    end
                end
            end
        end
        give back ""
    end

    // Bounded view of the input used for every token scan and model lookup.
    // Keeping the limit here means all public helpers inherit the same guard.
    to _wua_scan_raw(value)
        set wua_scan_text to _wua_input(value)
        // Cap before normalising. The whitespace replacements are one-for-one
        // character substitutions, so the bounded view is identical, but an
        // oversized hostile header no longer pays for five full-string scans.
        if length(wua_scan_text) > WUA_MAX_SCAN then
            set wua_scan_text to text.slice(wua_scan_text, 0, WUA_MAX_SCAN)
        end
        // RFC 9110 optional whitespace is SP / HTAB. Normalise HTAB, CR, LF,
        // FF, and VT to a single space so tokens remain detectable without
        // letting line breaks split a header value.
        set wua_scan_text to text.replace(wua_scan_text, "\t", " ")
        set wua_scan_text to text.replace(wua_scan_text, "\r", " ")
        set wua_scan_text to text.replace(wua_scan_text, "\n", " ")
        set wua_scan_text to text.replace(wua_scan_text, bytes.text([11]), " ")
        set wua_scan_text to text.replace(wua_scan_text, bytes.text([12]), " ")
        // Header field values must not carry C0 controls or DEL. Treat any that
        // slip through as separators so they cannot merge or hide a product
        // token, and so token-boundary scans remain fail-soft.
        set wua_scan_control to 0
        while wua_scan_control < 32
            set wua_scan_text to text.replace(wua_scan_text, bytes.text([wua_scan_control]), " ")
            set wua_scan_control to wua_scan_control + 1
        end
        set wua_scan_text to text.replace(wua_scan_text, bytes.text([127]), " ")
        // A proxy or caller may hand over the field value still wrapped in
        // double quotes. Replacing the quote with a space keeps the scan length
        // aligned with the raw text while allowing a bare quoted product token
        // such as "\"Chrome/120.0\"" to match.
        set wua_scan_text to text.replace(wua_scan_text, bytes.text([34]), " ")
        give back wua_scan_text
    end

    to _wua_lower(value)
        give back lowercase(_wua_scan_raw(value))
    end

    to _wua_is_digit(character)
        if character is "" then
            give back no
        end
        give back text.index_of(WUA_DIGITS, character) is not nothing
    end

    // Read the first version-looking token after a marker. Whitespace and the
    // common separators '/', ':', '=', '-', '_', '(' and ';' are skipped. If a
    // non-numeric word such as the CPU name in a CrOS UA appears first, that
    // word is skipped and the next token is tried.
    to _wua_version_after(lower, token)
        if token is "" then
            give back ""
        end
        // Skip a matching token inside an http(s) URL path so a crawler URL
        // cannot supply the version for a real product token later in the
        // header, and so a URL-only token does not produce a version.
        set wua_ver_pos to _wua_find_model_prefix(lower, token)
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
        while wua_vs_index < length(lower) and wua_vs_guard < 12
            set wua_vs_char to text.slice(lower, wua_vs_index, 1)
            if _wua_is_digit(wua_vs_char) then
                set wua_vs_output to ""
                while wua_vs_index < length(lower)
                    set wua_vs_char to text.slice(lower, wua_vs_index, 1)
                    if _wua_is_digit(wua_vs_char) or wua_vs_char is "." or wua_vs_char is "_" or wua_vs_char is "-" or wua_vs_char is "+" or text.contains("abcdefghijklmnopqrstuvwxyz", wua_vs_char) then
                        set wua_vs_output to wua_vs_output + wua_vs_char
                        set wua_vs_index to wua_vs_index + 1
                    else
                        break
                    end
                end
                while ends_with(wua_vs_output, ".") or ends_with(wua_vs_output, "_") or ends_with(wua_vs_output, "-") or ends_with(wua_vs_output, "+")
                    set wua_vs_output to text.slice(wua_vs_output, 0, length(wua_vs_output) - 1)
                end
                if wua_vs_output is not "" then
                    give back text.replace(wua_vs_output, "_", ".")
                end
            end
            if wua_vs_char is " " or wua_vs_char is "/" or wua_vs_char is ":" or wua_vs_char is "=" or wua_vs_char is "-" or wua_vs_char is "_" or wua_vs_char is "+" or wua_vs_char is "(" or wua_vs_char is ";" or wua_vs_char is ")" or wua_vs_char is "," then
                set wua_vs_index to wua_vs_index + 1
            else
                while wua_vs_index < length(lower)
                    set wua_vs_char to text.slice(lower, wua_vs_index, 1)
                    if wua_vs_char is " " or wua_vs_char is ")" or wua_vs_char is ";" or wua_vs_char is "(" or wua_vs_char is "," then
                        break
                    end
                    set wua_vs_index to wua_vs_index + 1
                end
            end
            set wua_vs_guard to wua_vs_guard + 1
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
        if version is "" then
            give back ""
        end
        set wua_vp_parts to text.split(version, ".")
        if index < length(wua_vp_parts) then
            give back wua_vp_parts[index]
        end
        give back ""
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

    to _wua_token_at(lower, token, index)
        set wua_ta_end to index + length(token)
        if index > 0 then
            set wua_ta_before to text.slice(lower, index - 1, 1)
            if wua_ta_before is not " " and wua_ta_before is not "(" and wua_ta_before is not ";" and wua_ta_before is not "," and wua_ta_before is not "[" and wua_ta_before is not "/" then
                give back no
            end
        end
        set wua_ta_last to text.slice(token, length(token) - 1, 1)
        if _wua_is_token_edge(wua_ta_last) then
            give back yes
        end
        if wua_ta_end >= length(lower) then
            give back yes
        end
        set wua_ta_after to text.slice(lower, wua_ta_end, 1)
        if wua_ta_after is "/" or wua_ta_after is " " or wua_ta_after is ";" or wua_ta_after is ")" or wua_ta_after is "," or wua_ta_after is "]" or wua_ta_after is "-" then
            give back yes
        end
        give back no
    end

    to _wua_find_token(lower, token)
        if token is "" then
            give back nothing
        end
        set wua_ft_offset to 0
        while wua_ft_offset < length(lower)
            set wua_ft_rest to text.slice(lower, wua_ft_offset, length(lower) - wua_ft_offset)
            set wua_ft_found to text.index_of(wua_ft_rest, token)
            if wua_ft_found is nothing then
                give back nothing
            end
            set wua_ft_index to wua_ft_offset + wua_ft_found
            if _wua_token_at(lower, token, wua_ft_index) then
                give back wua_ft_index
            end
            set wua_ft_offset to wua_ft_index + 1
        end
        give back nothing
    end

    to _wua_has_token(lower, token)
        if _wua_find_token(lower, token) is nothing then
            give back no
        end
        give back yes
    end

    // Browser product tokens legitimately follow a slash in names such as
    // "XiaoMi/MiuiBrowser/", but a URL path such as
    // "https://example.com/chrome/120" is not a browser. Look back to the
    // start of the current path-like segment and reject matches that belong
    // to an http(s) URL. Scheme-less hosts such as "example.com/chrome/120"
    // are rejected too, while a vendor product segment such as
    // "XiaoMi/MiuiBrowser/" has no dotted host and still matches.
    to _wua_in_url_context(lower, index)
        set wua_uc_start to index
        while wua_uc_start > 0
            set wua_uc_prev to text.slice(lower, wua_uc_start - 1, 1)
            if wua_uc_prev is " " or wua_uc_prev is "(" or wua_uc_prev is ")" or wua_uc_prev is ";" or wua_uc_prev is "," or wua_uc_prev is "[" or wua_uc_prev is "]" then
                break
            end
            set wua_uc_start to wua_uc_start - 1
        end
        set wua_uc_segment to text.slice(lower, wua_uc_start, index - wua_uc_start)
        if text.contains(wua_uc_segment, "://") then
            give back yes
        end
        if starts_with(wua_uc_segment, "www.") or starts_with(wua_uc_segment, "http.") then
            give back yes
        end
        // A dotted host followed by a slash is URL-like even without a scheme.
        // Do not require this for slash-separated product tokens, because real
        // headers use "XiaoMi/MiuiBrowser/" and "HUAWEI/Brave/" shapes.
        if text.contains(wua_uc_segment, ".") and text.contains(wua_uc_segment, "/") then
            give back yes
        end
        give back no
    end

    to _wua_find_browser_token(lower, token)
        if token is "" then
            give back nothing
        end
        set wua_fb_offset to 0
        while wua_fb_offset < length(lower)
            set wua_fb_rest to text.slice(lower, wua_fb_offset, length(lower) - wua_fb_offset)
            set wua_fb_found to text.index_of(wua_fb_rest, token)
            if wua_fb_found is nothing then
                give back nothing
            end
            set wua_fb_index to wua_fb_offset + wua_fb_found
            if _wua_token_at(lower, token, wua_fb_index) and not _wua_in_url_context(lower, wua_fb_index) then
                give back wua_fb_index
            end
            set wua_fb_offset to wua_fb_index + 1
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
        set wua_fp_offset to 0
        while wua_fp_offset < length(lower)
            set wua_fp_rest to text.slice(lower, wua_fp_offset, length(lower) - wua_fp_offset)
            set wua_fp_found to text.index_of(wua_fp_rest, token)
            if wua_fp_found is nothing then
                give back nothing
            end
            set wua_fp_index to wua_fp_offset + wua_fp_found
            if _wua_token_at(lower, token, wua_fp_index) then
                set wua_fp_before to ""
                if wua_fp_index > 0 then
                    set wua_fp_before to text.slice(lower, wua_fp_index - 1, 1)
                end
                if wua_fp_before is not "/" and wua_fp_before is not ":" and wua_fp_before is not "." then
                    give back wua_fp_index
                end
            end
            set wua_fp_offset to wua_fp_index + 1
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
        set wua_fmp_offset to 0
        while wua_fmp_offset < length(lower)
            set wua_fmp_rest to text.slice(lower, wua_fmp_offset, length(lower) - wua_fmp_offset)
            set wua_fmp_found to text.index_of(wua_fmp_rest, prefix)
            if wua_fmp_found is nothing then
                give back nothing
            end
            set wua_fmp_index to wua_fmp_offset + wua_fmp_found
            if not _wua_in_url_context(lower, wua_fmp_index) then
                give back wua_fmp_index
            end
            set wua_fmp_offset to wua_fmp_index + 1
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
        set wua_rt_offset to 0
        while wua_rt_offset < length(lower)
            set wua_rt_rest to text.slice(lower, wua_rt_offset, length(lower) - wua_rt_offset)
            set wua_rt_found to text.index_of(wua_rt_rest, "roku")
            if wua_rt_found is nothing then
                give back nothing
            end
            set wua_rt_index to wua_rt_offset + wua_rt_found
            set wua_rt_before to ""
            if wua_rt_index > 0 then
                set wua_rt_before to text.slice(lower, wua_rt_index - 1, 1)
            end
            set wua_rt_after to ""
            set wua_rt_end to wua_rt_index + 4
            if wua_rt_end < length(lower) then
                set wua_rt_after to text.slice(lower, wua_rt_end, 1)
            end
            if _wua_is_token_edge(wua_rt_before) and (_wua_is_token_edge(wua_rt_after) or _wua_is_digit(wua_rt_after)) and not _wua_in_url_context(lower, wua_rt_index) then
                give back wua_rt_index
            end
            set wua_rt_offset to wua_rt_index + 1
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
        set wua_fa_offset to 0
        while wua_fa_offset < length(lower)
            set wua_fa_rest to text.slice(lower, wua_fa_offset, length(lower) - wua_fa_offset)
            set wua_fa_found to text.index_of(wua_fa_rest, token)
            if wua_fa_found is nothing then
                give back nothing
            end
            set wua_fa_index to wua_fa_offset + wua_fa_found
            if _wua_token_at(lower, token, wua_fa_index) then
                set wua_fa_before to ""
                if wua_fa_index > 0 then
                    set wua_fa_before to text.slice(lower, wua_fa_index - 1, 1)
                end
                if wua_fa_before is not "/" and wua_fa_before is not ":" and wua_fa_before is not "." then
                    give back wua_fa_index
                end
            end
            set wua_fa_offset to wua_fa_index + 1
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
        for each wua_client in WUA_CLIENTS
            set wua_ci_pos to _wua_find_agent_token(lower, wua_client.token)
            if wua_ci_pos is not nothing then
                give back {name: wua_client.name, version: _wua_version_scan(lower, wua_ci_pos + length(wua_client.token)), engine: "Unknown", engine_version: ""}
            end
        end
        give back nothing
    end

    to _wua_browser_info(lower)
        set wua_br_bot to _wua_bot_info(lower)
        if wua_br_bot is not nothing then
            give back wua_br_bot
        end

        set wua_br_name to WUA_UNKNOWN
        set wua_br_version to ""
        set wua_br_engine to WUA_UNKNOWN
        set wua_br_engine_version to ""

        for each wua_browser in WUA_BROWSERS
            if wua_br_name is WUA_UNKNOWN and _wua_has_browser_token(lower, wua_browser.token) then
                set wua_br_name to wua_browser.name
                set wua_br_version to _wua_version_token(lower, wua_browser.version_token, wua_browser.fallback)
                set wua_br_engine to wua_browser.engine
                if wua_browser.engine_token is not "" then
                    set wua_br_engine_version to _wua_version_after(lower, wua_browser.engine_token)
                end
            end
        end

        // Every browser that ships through the iOS App Store runs on WebKit,
        // even when its desktop product token advertises Blink (Brave,
        // Vivaldi, Yandex Browser, Samsung Internet, and similar). Correct the
        // engine for iPhone/iPad/iPod headers, including desktop-mode iPadOS
        // which advertises Macintosh plus Mobile.
        if wua_br_engine is "Blink" and not _wua_has_platform_token(lower, "android") and (_wua_has_platform_token(lower, "iphone") or _wua_has_platform_token(lower, "ipad") or _wua_has_platform_token(lower, "ipod") or (_wua_has_platform_token(lower, "macintosh") and _wua_has_platform_token(lower, "mobile"))) then
            set wua_br_engine to "WebKit"
        end

        // Android System WebView and Chromium-based in-app browsers embed the
        // AppleWebKit compatibility token (AppleWebKit/537.36) but run Blink.
        // Social app rows default to WebKit because their iOS builds do, so
        // correct the engine for Android hosts. Older Android stock WebView and
        // Nokia WebKit builds use AppleWebKit/533-536 and stay WebKit.
        if wua_br_engine is "WebKit" and _wua_has_platform_token(lower, "android") and text.contains(lower, "applewebkit/537.36") then
            set wua_br_engine to "Blink"
        end

        if wua_br_name is WUA_UNKNOWN then
            set wua_br_client to _wua_client_info(lower)
            if wua_br_client is not nothing then
                set wua_br_name to wua_br_client.name
                set wua_br_version to wua_br_client.version
            end
        end

        if wua_br_name is "IE" and wua_br_version is "" then
            set wua_br_version to _wua_version_after(lower, "rv:")
        end

        if wua_br_name is "Opera" and wua_br_version is "9.80" then
            set wua_br_version to _wua_version_after(lower, "version/")
        end

        if wua_br_engine is WUA_UNKNOWN then
            if text.contains(lower, "applewebkit/") then
                set wua_br_engine to "WebKit"
                set wua_br_engine_version to _wua_version_after(lower, "applewebkit/")
            else if text.contains(lower, "gecko/") then
                set wua_br_engine to "Gecko"
                set wua_br_engine_version to _wua_version_after(lower, "gecko/")
            else if text.contains(lower, "trident/") then
                set wua_br_engine to "Trident"
                set wua_br_engine_version to _wua_version_after(lower, "trident/")
            else if text.contains(lower, "presto/") then
                set wua_br_engine to "Presto"
                set wua_br_engine_version to _wua_version_after(lower, "presto/")
            end
        end

        give back {
            name: wua_br_name,
            version: wua_br_version,
            engine: wua_br_engine,
            engine_version: wua_br_engine_version
        }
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
        if _wua_has_any(lower, ["nintendo 3ds", "new nintendo 3ds", "nintendo dsi", "nintendodsi", "nintendo wii", "nintendo wiiu", "nintendowii", "nintendowiiu", "nintendoswitch"]) then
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
        if _wua_bot_info(lower) is not nothing then
            give back yes
        end
        if _wua_client_info(lower) is not nothing then
            give back yes
        end
        give back no
    end

    to _wua_device_type_from(lower, os, browser)
        if lower is "" then
            give back "unknown"
        end
        if _wua_is_bot(lower) then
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
        if _wua_has_any_platform(lower, ["ipad", "tablet", "playbook", "kindle", "nexus 7", "nexus 9", "nexus 10", "lenovo tab", "mediapad", "matepad", "pixel tablet", "mi pad", "redmi pad", "galaxy tab"]) or _wua_has_any_model_prefix(lower, ["sm-t", "sm-x", "sm-p", "gt-p"]) or (_wua_has_any_model_prefix(lower, ["kft", "kfa", "kfg", "kfk", "kfm", "kfo", "kfs", "kfj"]) and not _wua_has_platform_token(lower, "mobile") and not _wua_has_platform_token(lower, "phone")) or _wua_has_platform_token(lower, "tab2") or _wua_has_platform_token(lower, "tab3") or _wua_has_platform_token(lower, "tab4") then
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
            if _wua_has_platform_token(lower, "mobile") or text.contains(lower, "dalvik/") or browser is WUA_UNKNOWN or _wua_has_any_platform(lower, ["opera mini", "opera mobi", "windows phone", "windows mobile", "iemobile"]) then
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
        set wua_lt_value to lowercase(value)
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
            give back yes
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
        set wua_amn_value to lowercase(trim(part))
        if wua_amn_value is "" then
            give back yes
        end
        if length(wua_amn_value) <= 1 then
            give back yes
        end
        if _wua_is_locale_token(wua_amn_value) then
            give back yes
        end
        if text.contains(wua_amn_value, "/") then
            give back yes
        end
        if text.contains(wua_amn_value, ":") then
            give back yes
        end
        for each wua_amn_token in ["unknown", "generic", "null", "none", "n/a", "default", "device", "phone", "smartphone", "android", "linux", "mobile", "tablet", "wv", "u", "k", "opera mini", "opera mobi", "opera", "version", "safari", "chrome", "chromium", "crios", "firefox", "presto", "gecko", "applewebkit", "trident", "rv", "build", "windows", "macintosh", "x11", "ubuntu", "debian", "fedora", "harmonyos", "harmony os", "openharmony", "wear os", "wearos", "watch os", "watchos", "hmscore", "hms core", "miuibrowser", "huaweibrowser", "heytapbrowser", "vivobrowser", "oppobrowser", "samsungbrowser", "ucbrowser", "qqbrowser", "mqqbrowser", "baidubrowser", "sogoumobilebrowser", "quark", "brave", "vivaldi", "yandex", "yabrowser", "micromessenger", "gsa", "electron", "silk", "headlesschrome", "puffin", "dolphin", "maxthon", "whale", "alohabrowser", "mercury", "sleipnir", "epiphany", "falkon", "qutebrowser", "oculusbrowser"]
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
        set wua_sv_lower to lowercase(wua_sv_value)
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
        if wua_asm_slash is nothing or wua_asm_slash is 0 then
            give back wua_asm_value
        end
        set wua_asm_left to trim(text.slice(wua_asm_value, 0, wua_asm_slash))
        set wua_asm_right to trim(text.slice(wua_asm_value, wua_asm_slash + 1, length(wua_asm_value) - wua_asm_slash - 1))
        if starts_with(wua_asm_left, "(") or starts_with(wua_asm_left, "[") or starts_with(wua_asm_left, "{") then
            give back wua_asm_value
        end
        // A scheme-less host such as "example.com/SM-S918B" is a URL field, not
        // a model. Return the original slash-bearing value so the model-noise
        // filter drops it instead of reporting "example.com" as the model.
        if text.contains(wua_asm_left, ".") and not text.contains(wua_asm_left, " ") then
            give back wua_asm_value
        end
        if text.contains(wua_asm_right, "/") then
            set wua_asm_second to text.index_of(wua_asm_right, "/")
            if wua_asm_second is not nothing then
                set wua_asm_right to trim(text.slice(wua_asm_right, 0, wua_asm_second))
            end
        end
        if wua_asm_right is "" then
            give back wua_asm_left
        end
        if _wua_android_model_noise(wua_asm_left) then
            give back wua_asm_value
        end
        set wua_asm_left_lower to lowercase(wua_asm_left)
        for each wua_asm_vendor in ["samsung", "huawei", "honor", "xiaomi", "redmi", "oppo", "vivo", "nokia", "sony", "lg", "motorola", "oneplus", "realme", "lenovo", "asus", "htc", "amazon", "google", "meizu", "zte", "tecno", "infinix", "itel", "nothing"]
            if wua_asm_left_lower is wua_asm_vendor then
                if _wua_android_model_noise(wua_asm_right) then
                    give back wua_asm_value
                end
                give back wua_asm_left + " " + wua_asm_right
            end
        end
        give back wua_asm_left
    end

    to _wua_android_model(lower, raw)
        // Use a token boundary rather than a bare substring so an Android path
        // inside a crawler URL is not parsed as the platform comment.
        set wua_am_pos to _wua_find_platform_token(lower, "android")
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
            set wua_am_build to text.index_of(lowercase(wua_am_part), " build/")
            if wua_am_build is not nothing then
                set wua_am_part to trim(text.slice(wua_am_part, 0, wua_am_build))
            end
            set wua_am_build to text.index_of(lowercase(wua_am_part), " build")
            if wua_am_build is not nothing then
                set wua_am_part to trim(text.slice(wua_am_part, 0, wua_am_build))
            end
            set wua_am_part to _wua_android_slash_model(wua_am_part)
            if not _wua_android_model_noise(wua_am_part) then
                give back wua_am_part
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
        set wwa_pos to text.index_of(lower, "windows phone")
        if wwa_pos is nothing then
            set wwa_pos to text.index_of(lower, "windows mobile")
        end
        if wwa_pos is nothing then
            set wwa_pos to text.index_of(lower, "iemobile")
        end
        if wwa_pos is nothing then
            give back ""
        end
        set wwa_rest to text.slice(raw, wwa_pos, length(raw) - wwa_pos)
        set wwa_close to _wua_matching_paren(wwa_rest)
        if wwa_close is not nothing then
            set wwa_rest to text.slice(wwa_rest, 0, wwa_close)
        end
        // Truncated headers often keep the spoofed iOS compatibility text. Drop
        // that trailer so it cannot become part of the device model.
        set wwa_stop to text.index_of(lowercase(wwa_rest), " like iphone")
        if wwa_stop is not nothing then
            set wwa_rest to text.slice(wwa_rest, 0, wwa_stop)
        end
        set wwa_stop to text.index_of(lowercase(wwa_rest), " mac os x")
        if wwa_stop is not nothing then
            set wwa_rest to text.slice(wwa_rest, 0, wwa_stop)
        end
        set wwa_parts to text.split(wwa_rest, ";")
        set wwa_index to length(wwa_parts) - 1
        while wwa_index >= 0
            set wwa_part to trim(wwa_parts[wwa_index])
            set wwa_lower_part to lowercase(wwa_part)
            if wwa_part is not "" and wwa_lower_part is not "mobile" and wwa_lower_part is not "touch" and wwa_lower_part is not "nokia" and wwa_lower_part is not "microsoft" and wwa_lower_part is not "os" and not starts_with(wwa_lower_part, "os ") and not starts_with(wwa_lower_part, "os/") and not starts_with(wwa_lower_part, "windows phone") and not starts_with(wwa_lower_part, "windows mobile") and not starts_with(wwa_lower_part, "iemobile") and not starts_with(wwa_lower_part, "android") and not starts_with(wwa_lower_part, "trident/") and not starts_with(wwa_lower_part, "rv:") and not starts_with(wwa_lower_part, "arm") and not starts_with(wwa_lower_part, "mobile ") and not starts_with(wwa_lower_part, "safari/") and not starts_with(wwa_lower_part, "version/") and not starts_with(wwa_lower_part, "applewebkit") and not starts_with(wwa_lower_part, "gecko/") and not text.contains(wwa_lower_part, " like iphone") and not _wua_is_version_like(wwa_part) and length(wwa_part) > 1 then
                give back wwa_part
            end
            set wwa_index to wwa_index - 1
        end
        give back ""
    end

    to _wua_brand_for_model(model)
        set wua_bm_model to lowercase(model)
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

    to _wua_device_info(lower, raw, device_type_value, os_name)
        set wua_dev_brand to ""
        set wua_dev_model to ""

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
            set wua_dev_brand to _wua_brand_for_model(wua_dev_model)
            set wua_dev_model to _wua_strip_vendor_prefix(wua_dev_model)
        else if _wua_has_platform_token(lower, "cros") then
            set wua_dev_brand to "Google"
            set wua_dev_model to "Chromebook"
        else if _wua_has_platform_token(lower, "vizio") then
            set wua_dev_brand to "Vizio"
            set wua_dev_model to "Vizio TV"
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
    to _wua_cpu_arch(lower)
        // armv8l is the 32-bit ARMv8 ABI and must be checked before the
        // 64-bit armv8/aarch64 forms.
        if text.contains(lower, "armv8l") then
            give back "arm"
        end
        if _wua_has_token(lower, "arm64") or text.contains(lower, "aarch64") or _wua_has_token(lower, "armv8") then
            give back "arm64"
        end
        if _wua_has_token(lower, "arm") or _wua_has_token(lower, "aarch32") or text.contains(lower, "armv7") or text.contains(lower, "armv6") or text.contains(lower, "armv5") or text.contains(lower, "armeabi") then
            give back "arm"
        end
        if _wua_has_token(lower, "x86_64") or _wua_has_token(lower, "x64") or _wua_has_token(lower, "win64") or _wua_has_token(lower, "amd64") or _wua_has_token(lower, "wow64") or text.contains(lower, "x86-64") then
            give back "amd64"
        end
        if _wua_has_token(lower, "i386") or _wua_has_token(lower, "i486") or _wua_has_token(lower, "i586") or _wua_has_token(lower, "i686") or _wua_has_token(lower, "x86") then
            give back "x86"
        end
        if _wua_has_token(lower, "ia64") then
            give back "ia64"
        end
        if _wua_has_token(lower, "ppc") or text.contains(lower, "ppc64") or text.contains(lower, "powerpc") then
            give back "ppc"
        end
        give back ""
    end

    to parse_user_agent(value)
        set wua_parse_raw to _wua_input(value)
        set wua_parse_scan to _wua_scan_raw(value)
        set wua_parse_lower to lowercase(wua_parse_scan)
        set wua_parse_browser to _wua_browser_info(wua_parse_lower)
        set wua_parse_os to _wua_os_info(wua_parse_lower)
        set wua_parse_browser_name to _wua_field(wua_parse_browser, "name", WUA_UNKNOWN)
        set wua_parse_os_name to _wua_field(wua_parse_os, "name", WUA_UNKNOWN)
        set wua_parse_device_type to _wua_device_type_from(wua_parse_lower, wua_parse_os_name, wua_parse_browser_name)
        set wua_parse_device to _wua_device_info(wua_parse_lower, wua_parse_scan, wua_parse_device_type, wua_parse_os_name)
        set wua_parse_bot to _wua_is_bot(wua_parse_lower)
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
        set wua_parse_is_touch to wua_parse_is_mobile or wua_parse_is_tablet or text.contains(wua_parse_lower, "touch")
        set wua_parse_is_email to text.contains(wua_parse_lower, "thunderbird") or text.contains(wua_parse_lower, "outlook") or text.contains(wua_parse_lower, "apple mail") or text.contains(wua_parse_lower, "yahoo mail") or text.contains(wua_parse_lower, "aol mail") or text.contains(wua_parse_lower, "lotus notes")

        give back {
            user_agent: wua_parse_raw,
            ua: wua_parse_raw,
            raw: wua_parse_raw,
            string: wua_parse_raw,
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
        set wua_dt_os to _wua_field(_wua_os_info(wua_dt_lower), "name", WUA_UNKNOWN)
        set wua_dt_browser to _wua_field(_wua_browser_info(wua_dt_lower), "name", WUA_UNKNOWN)
        give back _wua_device_type_from(wua_dt_lower, wua_dt_os, wua_dt_browser)
    end

    to device_brand(value)
        set wua_db_raw to _wua_scan_raw(value)
        set wua_db_lower to lowercase(wua_db_raw)
        set wua_db_type to device_type(wua_db_raw)
        set wua_db_os to os_name(wua_db_raw)
        give back _wua_field(_wua_device_info(wua_db_lower, wua_db_raw, wua_db_type, wua_db_os), "brand", "")
    end

    to device_model(value)
        set wua_dm_raw to _wua_scan_raw(value)
        set wua_dm_lower to lowercase(wua_dm_raw)
        set wua_dm_type to device_type(wua_dm_raw)
        set wua_dm_os to os_name(wua_dm_raw)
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

    export parse_user_agent, parse, browser_name, browser_version, os_name, os_version, device_type, device_brand, device_model, engine_name, engine_version, is_mobile, is_tablet, is_desktop, is_bot, is_tv, is_console, is_wearable
end
