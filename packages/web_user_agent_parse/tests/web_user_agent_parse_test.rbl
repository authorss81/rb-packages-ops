// Tests for the web_user_agent_parse package.

test "parses Chrome on Windows"
    import web_user_agent_parse as U
    set ua to "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
    set parsed to U.parse_user_agent(ua)
    expect parsed.browser to be "Chrome"
    expect parsed.browser_name to be "Chrome"
    expect parsed.browser_version to be "120.0.0.0"
    expect parsed.browser_major to be "120"
    expect parsed.os to be "Windows"
    expect parsed.os_name to be "Windows"
    expect parsed.os_version to be "10.0"
    expect parsed.device_type to be "desktop"
    expect parsed.engine to be "Blink"
    expect parsed.is_desktop to be yes
    expect parsed.is_mobile to be no
    expect U.browser_name(ua) to be "Chrome"
    expect U.os_name(ua) to be "Windows"
    expect U.device_type(ua) to be "desktop"
end

test "parses Safari on iPhone"
    import web_user_agent_parse as U
    set ua to "Mozilla/5.0 (iPhone; CPU iPhone OS 17_1 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.1 Mobile/15E148 Safari/604.1"
    set parsed to U.parse_user_agent(ua)
    expect parsed.browser to be "Safari"
    expect parsed.browser_version to be "17.1"
    expect parsed.os_name to be "iOS"
    expect parsed.os_version to be "17.1"
    expect parsed.device_type to be "mobile"
    expect parsed.device_brand to be "Apple"
    expect parsed.device_model to be "iPhone"
    expect parsed.engine to be "WebKit"
    expect parsed.is_mobile to be yes
    expect parsed.is_touch_capable to be yes
end

test "parses Chrome on Android"
    import web_user_agent_parse as U
    set ua to "Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/119.0.0.0 Mobile Safari/537.36"
    set parsed to U.parse_user_agent(ua)
    expect parsed.browser_name to be "Chrome"
    expect parsed.browser_version to be "119.0.0.0"
    expect parsed.os_name to be "Android"
    expect parsed.os_version to be "13"
    expect parsed.device_type to be "mobile"
    expect parsed.device_brand to be "Google"
    expect parsed.device_model to be "Pixel 7"
end

test "parses an Android tablet without Mobile"
    import web_user_agent_parse as U
    set ua to "Mozilla/5.0 (Linux; Android 12; SM-T870) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/118.0.0.0 Safari/537.36"
    set parsed to U.parse_user_agent(ua)
    expect parsed.os_name to be "Android"
    expect parsed.device_type to be "tablet"
    expect parsed.device_brand to be "Samsung"
    expect parsed.device_model to be "SM-T870"
end

test "does not treat Android platform or locale tokens as models"
    import web_user_agent_parse as U
    set ua to "Mozilla/5.0 (Linux; Android 12; Linux; en-US) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/118.0.0.0 Safari/537.36"
    expect U.device_type(ua) to be "tablet"
    expect U.device_model(ua) to be ""
end

test "parses Firefox on Ubuntu"
    import web_user_agent_parse as U
    set ua to "Mozilla/5.0 (X11; Ubuntu; Linux x86_64; rv:121.0) Gecko/20100101 Firefox/121.0"
    set parsed to U.parse_user_agent(ua)
    expect parsed.browser_name to be "Firefox"
    expect parsed.browser_version to be "121.0"
    expect parsed.os_name to be "Ubuntu"
    expect parsed.device_type to be "desktop"
    expect parsed.engine to be "Gecko"
    expect parsed.cpu_architecture to be "amd64"
end

test "parses Chromium Edge"
    import web_user_agent_parse as U
    set ua to "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36 Edg/120.0.2210.91"
    set parsed to U.parse_user_agent(ua)
    expect parsed.browser_name to be "Edge"
    expect parsed.browser_version to be "120.0.2210.91"
    expect parsed.os_name to be "Windows"
    expect parsed.device_type to be "desktop"
end

test "parses legacy EdgeHTML"
    import web_user_agent_parse as U
    set ua to "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Edge/18.19041"
    set parsed to U.parse_user_agent(ua)
    expect parsed.browser_name to be "Edge"
    expect parsed.browser_version to be "18.19041"
    expect parsed.engine to be "EdgeHTML"
end

test "parses Internet Explorer 11"
    import web_user_agent_parse as U
    set ua to "Mozilla/5.0 (Windows NT 6.1; Trident/7.0; rv:11.0) like Gecko"
    set parsed to U.parse_user_agent(ua)
    expect parsed.browser_name to be "IE"
    expect parsed.browser_version to be "11.0"
    expect parsed.os_name to be "Windows"
    expect parsed.engine to be "Trident"
end

test "parses Opera Chromium and Opera Mini"
    import web_user_agent_parse as U
    set opera_ua to "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/119.0.0.0 Safari/537.36 OPR/105.0.0.0"
    expect U.browser_name(opera_ua) to be "Opera"
    expect U.browser_version(opera_ua) to be "105.0.0.0"
    set mini_ua to "Opera/9.80 (Android; Opera Mini/36.2.2254/119.132; U; en) Presto/2.12.423 Version/12.16"
    expect U.browser_name(mini_ua) to be "Opera Mini"
    expect U.browser_version(mini_ua) to be "36.2.2254"
    expect U.engine_name(mini_ua) to be "Presto"
    expect U.device_type(mini_ua) to be "mobile"
    expect U.device_model(mini_ua) to be ""
    set mobi_ua to "Opera/9.80 (Android 4.4; Linux; Opera Mobi/ADR-1407141146) Presto/2.12.423 Version/12.16"
    expect U.browser_name(mobi_ua) to be "Opera Mobile"
    expect U.device_type(mobi_ua) to be "mobile"
    expect U.device_model(mobi_ua) to be ""
end

test "parses Samsung Internet and UC Browser before Chrome"
    import web_user_agent_parse as U
    set samsung_ua to "Mozilla/5.0 (Linux; Android 13; SM-S918B) AppleWebKit/537.36 (KHTML, like Gecko) SamsungBrowser/23.0 Chrome/115.0.0.0 Mobile Safari/537.36"
    expect U.browser_name(samsung_ua) to be "Samsung Internet"
    expect U.browser_version(samsung_ua) to be "23.0"
    set uc_ua to "Mozilla/5.0 (Linux; U; Android 12; en-US; Pixel 6 Build/SP2A.220505.002) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/100.0.4896.127 UCBrowser/13.4.0.1306 Mobile Safari/537.36"
    expect U.browser_name(uc_ua) to be "UC Browser"
    expect U.browser_version(uc_ua) to be "13.4.0.1306"
end

test "parses Brave Vivaldi and Yandex Browser"
    import web_user_agent_parse as U
    set brave_ua to "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36 Brave/1.61.109"
    expect U.browser_name(brave_ua) to be "Brave"
    expect U.browser_version(brave_ua) to be "1.61.109"
    set vivaldi_ua to "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36 Vivaldi/6.5.3206.53"
    expect U.browser_name(vivaldi_ua) to be "Vivaldi"
    set yandex_ua to "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/118.0.0.0 YaBrowser/23.11.0.0 Safari/537.36"
    expect U.browser_name(yandex_ua) to be "Yandex Browser"
    expect U.browser_version(yandex_ua) to be "23.11.0.0"
end

test "parses iOS variants of Chrome and Firefox"
    import web_user_agent_parse as U
    set crios_ua to "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) CriOS/120.0.6099.119 Mobile/15E148 Safari/604.1"
    expect U.browser_name(crios_ua) to be "Chrome"
    expect U.browser_version(crios_ua) to be "120.0.6099.119"
    expect U.os_name(crios_ua) to be "iOS"
    set fxios_ua to "Mozilla/5.0 (iPad; CPU OS 16_6 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) FxiOS/119.0 Mobile/15E148 Safari/605.1.15"
    expect U.browser_name(fxios_ua) to be "Firefox"
    expect U.browser_version(fxios_ua) to be "119.0"
    expect U.device_type(fxios_ua) to be "tablet"
    expect U.engine_name(fxios_ua) to be "WebKit"
end

test "parses macOS and Chrome OS"
    import web_user_agent_parse as U
    set mac_ua to "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.1 Safari/605.1.15"
    expect U.os_name(mac_ua) to be "macOS"
    expect U.os_version(mac_ua) to be "10.15.7"
    expect U.device_type(mac_ua) to be "desktop"
    expect U.device_brand(mac_ua) to be "Apple"
    set cros_ua to "Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
    expect U.os_name(cros_ua) to be "Chrome OS"
    expect U.os_version(cros_ua) to be "14541.0.0"
    expect U.device_type(cros_ua) to be "desktop"
    expect U.device_model(cros_ua) to be "Chromebook"
end

test "parses desktop-mode iPadOS as a tablet"
    import web_user_agent_parse as U
    set ua to "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1"
    set parsed to U.parse_user_agent(ua)
    expect parsed.os_name to be "iOS"
    expect parsed.os_version to be "17.5"
    expect parsed.device_type to be "tablet"
    expect parsed.is_tablet to be yes
    expect parsed.is_mobile to be no
    expect parsed.device_brand to be "Apple"
    expect parsed.device_model to be "iPad"
end

test "classifies smart TVs consoles and wearables"
    import web_user_agent_parse as U
    set tv_ua to "Mozilla/5.0 (Linux; Android 9; BRAVIA 4K GB) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/90.0.4430.93 Safari/537.36"
    expect U.device_type(tv_ua) to be "tv"
    set console_ua to "Mozilla/5.0 (PlayStation 5 4.03) AppleWebKit/605.1.15 (KHTML, like Gecko)"
    expect U.device_type(console_ua) to be "console"
    expect U.device_brand(console_ua) to be "Sony"
    expect U.device_model(console_ua) to be "PlayStation 5"
    set watch_ua to "Mozilla/5.0 (Linux; Android 11; Wear OS) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/90.0.4430.91 Mobile Safari/537.36"
    expect U.device_type(watch_ua) to be "wearable"
end

test "detects crawlers and command-line clients"
    import web_user_agent_parse as U
    set googlebot to "Mozilla/5.0 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)"
    expect U.browser_name(googlebot) to be "Googlebot"
    expect U.browser_version(googlebot) to be "2.1"
    expect U.device_type(googlebot) to be "bot"
    expect U.is_bot(googlebot) to be yes
    set bingbot to "Mozilla/5.0 (compatible; bingbot/2.0; +http://www.bing.com/bingbot.htm)"
    expect U.browser_name(bingbot) to be "Bingbot"
    set curl_ua to "curl/8.4.0"
    expect U.browser_name(curl_ua) to be "curl"
    expect U.browser_version(curl_ua) to be "8.4.0"
    expect U.device_type(curl_ua) to be "bot"
    set requests_ua to "python-requests/2.31.0"
    expect U.browser_name(requests_ua) to be "Python Requests"
    expect U.browser_version(requests_ua) to be "2.31.0"
end

test "detects modern AI crawlers and social bots"
    import web_user_agent_parse as U
    expect U.browser_name("Mozilla/5.0 AppleWebKit/537.36 (KHTML, like Gecko; compatible; GPTBot/1.0; +https://openai.com/gptbot)") to be "GPTBot"
    expect U.browser_name("Mozilla/5.0 (compatible; ClaudeBot/1.0; +claudebot@anthropic.com)") to be "ClaudeBot"
    expect U.browser_name("facebookexternalhit/1.1 (+http://www.facebook.com/externalhit_uatext.php)") to be "Facebook"
    expect U.browser_name("Twitterbot/1.0") to be "Twitterbot"
    expect U.device_type("facebookexternalhit/1.1") to be "bot"
end

test "handles empty and non-text input without failing"
    import web_user_agent_parse as U
    set empty to U.parse_user_agent("")
    expect empty.browser_name to be "Unknown"
    expect empty.os_name to be "Unknown"
    expect empty.device_type to be "unknown"
    expect empty.is_bot to be no
    set missing to U.parse_user_agent(nothing)
    expect missing.browser_name to be "Unknown"
    expect missing.device_type to be "unknown"
    set wrong to U.parse_user_agent(42)
    expect wrong.os_name to be "Unknown"
    expect U.browser_name(nothing) to be "Unknown"
    expect U.os_name(42) to be "Unknown"
    expect U.device_type("") to be "unknown"
end

test "handles empty records and invalid helper input"
    import web_user_agent_parse as U
    set empty_record to U.parse_user_agent({})
    expect empty_record.browser_name to be "Unknown"
    expect empty_record.device_type to be "unknown"
    expect empty_record.raw to be ""
    set numeric_record to U.parse_user_agent({ua: 42})
    expect numeric_record.browser_name to be "Unknown"
    expect numeric_record.device_type to be "unknown"
    expect U.device_brand(nothing) to be ""
    expect U.device_model(42) to be ""
    expect U.engine_version("") to be ""
end

test "accepts a parsed record as input"
    import web_user_agent_parse as U
    set ua to "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
    set parsed to U.parse_user_agent(ua)
    expect U.browser_name(parsed) to be "Chrome"
    expect U.os_name(parsed) to be "Windows"
    expect U.device_type(parsed) to be "desktop"
    expect U.parse(parsed).browser_name to be "Chrome"
end

test "nested info records mirror the flat fields"
    import web_user_agent_parse as U
    set parsed to U.parse_user_agent("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36")
    expect parsed.browser_info.name to be "Chrome"
    expect parsed.browser_info.family to be "Chrome"
    expect parsed.browser_info.major to be "120"
    expect parsed.os_info.name to be "Windows"
    expect parsed.os_info.major to be "10"
    expect parsed.os_info.minor to be "0"
    expect parsed.device_info.type to be "desktop"
end

test "extracts Edge on Android and Opera on iOS"
    import web_user_agent_parse as U
    set edga to "Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36 EdgA/120.0.2210.91"
    expect U.browser_name(edga) to be "Edge"
    expect U.browser_version(edga) to be "120.0.2210.91"
    set edgios to "Mozilla/5.0 (iPhone; CPU iPhone OS 17_1 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) EdgiOS/120.0.2210.91 Version/17.0 Mobile/15E148 Safari/604.1"
    expect U.browser_name(edgios) to be "Edge"
    expect U.os_name(edgios) to be "iOS"
end

test "recognises older browsers and alternative engines"
    import web_user_agent_parse as U
    expect U.browser_name("Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chromium/120.0.6099.109 Safari/537.36") to be "Chromium"
    expect U.browser_name("Mozilla/5.0 (X11; Linux x86_64; rv:52.0) Gecko/20100101 SeaMonkey/2.49.5") to be "SeaMonkey"
    expect U.browser_name("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36 Electron/28.0.0") to be "Electron"
    expect U.browser_name("Mozilla/5.0 (compatible; Konqueror/5.0; Linux) KHTML/5.0") to be "Konqueror"
end

test "browser and OS helper functions agree with parse_user_agent"
    import web_user_agent_parse as U
    set samples to [
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.1 Safari/605.1.15",
        "Mozilla/5.0 (X11; Linux x86_64; rv:121.0) Gecko/20100101 Firefox/121.0",
        "Mozilla/5.0 (iPhone; CPU iPhone OS 17_1 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.1 Mobile/15E148 Safari/604.1"
    ]
    for each sample in samples
        set parsed to U.parse_user_agent(sample)
        expect U.browser_name(sample) to be parsed.browser_name
        expect U.os_name(sample) to be parsed.os_name
        expect U.device_type(sample) to be parsed.device_type
    end
end

test "version extraction tolerates missing and unusual version text"
    import web_user_agent_parse as U
    expect U.browser_version("Mozilla/5.0 Chrome/") to be ""
    expect U.browser_name("Mozilla/5.0 Chrome/") to be "Chrome"
    expect U.os_version("Mozilla/5.0 (Linux; Android)") to be ""
    expect U.os_name("Mozilla/5.0 (Linux; Android)") to be "Android"
    expect U.browser_name("SomeUnknownAgent/1.0") to be "Unknown"
    expect U.os_name("SomeUnknownAgent/1.0") to be "Unknown"
    expect U.device_type("SomeUnknownAgent/1.0") to be "unknown"
end

test "recognises common email clients"
    import web_user_agent_parse as U
    set thunderbird to "Mozilla/5.0 (X11; Linux x86_64; rv:115.0) Gecko/20100101 Thunderbird/115.5.0"
    expect U.browser_name(thunderbird) to be "Thunderbird"
    set parsed to U.parse_user_agent(thunderbird)
    expect parsed.is_email_client to be yes
end

test "does not confuse Windows Phone with Android"
    import web_user_agent_parse as U
    set ua to "Mozilla/5.0 (Mobile; Windows Phone 8.1; Android 4.0; ARM; Trident/7.0; Touch; rv:11.0; IEMobile/11.0; NOKIA; Lumia 930) like iPhone OS 7_0_3 Mac OS X AppleWebKit/537 (KHTML, like Gecko) Mobile Safari/537"
    set parsed to U.parse_user_agent(ua)
    expect parsed.os_name to be "Windows Phone"
    expect parsed.os_version to be "8.1"
    expect parsed.device_type to be "mobile"
    expect parsed.browser_name to be "IE"
    expect parsed.device_brand to be "Nokia"
    expect parsed.device_model to be "Lumia 930"
end

test "parses iPod touch as an iPod rather than an iPhone"
    import web_user_agent_parse as U
    set ua to "Mozilla/5.0 (iPod touch; CPU iPhone OS 15_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/15.7 Mobile/15E148 Safari/604.1"
    set parsed to U.parse_user_agent(ua)
    expect parsed.browser_name to be "Safari"
    expect parsed.os_name to be "iOS"
    expect parsed.device_type to be "mobile"
    expect parsed.device_brand to be "Apple"
    expect parsed.device_model to be "iPod"
end

test "extracts WhatsApp and Facebook in-app versions"
    import web_user_agent_parse as U
    set whatsapp to "WhatsApp/2.23.24.76"
    expect U.browser_name(whatsapp) to be "WhatsApp"
    expect U.browser_version(whatsapp) to be "2.23.24.76"
    set facebook to "Mozilla/5.0 (iPhone; CPU iPhone OS 17_1 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 [FBAN/FBIOS;FBAV/438.0.0.33.108;FBBV/123456789;FBDV/iPhone15,2;FBMD/iPhone;FBSN/iOS;FBSV/17.1;FBSS/3;FBID/phone;FBLC/en_US;FBOP/5]"
    expect U.browser_name(facebook) to be "Facebook"
    expect U.browser_version(facebook) to be "438.0.0.33.108"
end

test "does not match tokens without word boundaries"
    import web_user_agent_parse as U
    expect U.browser_name("Knowledge/1.0") to be "Unknown"
    expect U.os_name("Knowledge/1.0") to be "Unknown"
    expect U.os_name("Maix") to be "Unknown"
    expect U.browser_name("Maix") to be "Unknown"
    expect U.browser_name("mongot/1.2") to be "Unknown"
    expect U.is_bot("mongot/1.2") to be no
    expect U.device_type("mongot/1.2") to be "unknown"
end

test "recognises bots embedded in full browser-style strings"
    import web_user_agent_parse as U
    set ua to "Mozilla/5.0 (Linux; Android 6.0.1; Nexus 5X Build/MMB29P) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)"
    expect U.browser_name(ua) to be "Googlebot"
    expect U.device_type(ua) to be "bot"
    expect U.is_bot(ua) to be yes
end

test "recognises tablet and mobile aliases"
    import web_user_agent_parse as U
    set kindle to "Mozilla/5.0 (Linux; U; Android 4.0.3; en-us; KFTT Build/IML74K) AppleWebKit/537.36 (KHTML, like Gecko) Silk/3.13 Safari/537.36 Silk-Accelerated=true"
    expect U.device_type(kindle) to be "tablet"
    expect U.device_brand(kindle) to be "Amazon"
    set blackberry to "Mozilla/5.0 (BB10; Touch) AppleWebKit/537.10+ (KHTML, like Gecko) Version/10.0.9.2372 Mobile Safari/537.10+"
    expect U.device_type(blackberry) to be "mobile"
    expect U.os_name(blackberry) to be "BlackBerry"
end

test "recognises OEM browsers and old Opera versions"
    import web_user_agent_parse as U
    set huawei to "Mozilla/5.0 (Linux; Android 12; ELS-NX9) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/99.0.4844.88 HuaweiBrowser/13.0.1.300 Mobile Safari/537.36"
    expect U.browser_name(huawei) to be "Huawei Browser"
    expect U.browser_version(huawei) to be "13.0.1.300"
    set miui to "Mozilla/5.0 (Linux; U; Android 12; en-us; M2101K6G) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/89.0.4389.116 Mobile Safari/537.36 XiaoMi/MiuiBrowser/16.0.18-g"
    expect U.browser_name(miui) to be "MIUI Browser"
    expect U.browser_version(miui) to be "16.0.18-g"
    set opera to "Opera/9.80 (Windows NT 6.1; WOW64) Presto/2.12.388 Version/12.16"
    set parsed to U.parse_user_agent(opera)
    expect parsed.browser_name to be "Opera"
    expect parsed.browser_version to be "12.16"
    expect parsed.engine to be "Presto"
    expect parsed.os_name to be "Windows"
    expect parsed.device_type to be "desktop"
end

test "exposes engine and device-class helper functions"
    import web_user_agent_parse as U
    set desktop to "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
    expect U.engine_name(desktop) to be "Blink"
    expect U.engine_version(desktop) to be "537.36"
    expect U.is_mobile(desktop) to be no
    expect U.is_tablet(desktop) to be no
    expect U.is_desktop(desktop) to be yes
    set mobile to "Mozilla/5.0 (iPhone; CPU iPhone OS 17_1 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.1 Mobile/15E148 Safari/604.1"
    expect U.is_mobile(mobile) to be yes
    set tablet to "Mozilla/5.0 (Linux; Android 12; SM-T870) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/118.0.0.0 Safari/537.36"
    expect U.is_tablet(tablet) to be yes
    set tv to "Mozilla/5.0 (Linux; Android 9; BRAVIA 4K GB) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/90.0.4430.93 Safari/537.36"
    expect U.is_tv(tv) to be yes
    set console to "Mozilla/5.0 (PlayStation 5 4.03) AppleWebKit/605.1.15 (KHTML, like Gecko)"
    expect U.is_console(console) to be yes
    set wearable to "Mozilla/5.0 (Linux; Android 11; Wear OS) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/90.0.4430.91 Mobile Safari/537.36"
    expect U.is_wearable(wearable) to be yes
end

test "accepts a record with only a ua field"
    import web_user_agent_parse as U
    set ua to "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
    set record to {ua: ua}
    expect U.parse_user_agent(record).browser_name to be "Chrome"
    expect U.browser_name(record) to be "Chrome"
    expect U.os_name(record) to be "Windows"
    expect U.device_type(record) to be "desktop"
end

test "handles whitespace-only input"
    import web_user_agent_parse as U
    set parsed to U.parse_user_agent("   ")
    expect parsed.browser_name to be "Unknown"
    expect parsed.os_name to be "Unknown"
    expect parsed.device_type to be "unknown"
    expect parsed.is_bot to be no
    expect U.device_type("\t\n") to be "unknown"
end

test "handles only-token and malformed version inputs"
    import web_user_agent_parse as U
    expect U.browser_name("Chrome") to be "Unknown"
    expect U.device_type("Chrome") to be "unknown"
    expect U.browser_name("Safari/605.1.15") to be "Safari"
    expect U.browser_version("Safari/605.1.15") to be "605.1.15"
    expect U.browser_name("Chrome////") to be "Chrome"
    expect U.browser_version("Chrome////") to be ""
    expect U.browser_name("Chrome/....") to be "Chrome"
    expect U.browser_version("Chrome/....") to be ""
end

test "extracts CPU architectures and version components"
    import web_user_agent_parse as U
    expect U.parse_user_agent("Mozilla/5.0 (X11; Linux i686)").cpu_architecture to be "x86"
    expect U.parse_user_agent("Mozilla/5.0 (X11; Linux ia64)").cpu_architecture to be "ia64"
    expect U.parse_user_agent("Mozilla/5.0 (X11; Linux ppc)").cpu_architecture to be "ppc"
    set chrome to U.parse_user_agent("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.5.7.1 Safari/537.36")
    expect chrome.browser_major to be "120"
    expect chrome.browser_minor to be "5"
    expect chrome.browser_patch to be "7"
    set mac to U.parse_user_agent("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.1 Safari/605.1.15")
    expect mac.os_major to be "10"
    expect mac.os_minor to be "15"
    expect mac.os_patch to be "7"
end

test "detects hyphenated bot variants"
    import web_user_agent_parse as U
    set image_ua to "Mozilla/5.0 (compatible; Googlebot-Image/1.0; +http://www.google.com/bot.html)"
    set news_ua to "Mozilla/5.0 (compatible; Googlebot-News)"
    set video_ua to "Mozilla/5.0 (compatible; Googlebot-Video/1.0)"
    set ads_ua to "AdsBot-Google-Mobile (+http://www.google.com/mobile/adsbot.html) Mozilla/5.0"
    set slack_ua to "Slackbot-LinkExpanding 1.0 (+https://api.slack.com/robots)"
    for each ua in [image_ua, news_ua, video_ua, ads_ua, slack_ua]
        set parsed to U.parse_user_agent(ua)
        expect parsed.is_bot to be yes
        expect parsed.device_type to be "bot"
    end
    expect U.browser_name(image_ua) to be "Googlebot"
    expect U.browser_name(news_ua) to be "Googlebot"
    expect U.browser_name(video_ua) to be "Googlebot"
    expect U.browser_name(ads_ua) to be "Google AdsBot"
    expect U.browser_name(slack_ua) to be "Slackbot"
end

test "prefers the earliest bot token in the user agent"
    import web_user_agent_parse as U
    set ua to "TelegramBot (like TwitterBot)"
    set parsed to U.parse_user_agent(ua)
    expect parsed.browser_name to be "TelegramBot"
    expect parsed.is_bot to be yes
    expect parsed.device_type to be "bot"
end

test "prefers Amazon Silk over Chrome in modern Fire UAs"
    import web_user_agent_parse as U
    set ua to "Mozilla/5.0 (Linux; Android 9; KFTRWI) AppleWebKit/537.36 (KHTML, like Gecko) Silk/98.2.1 like Chrome/98.0.4758.136 Safari/537.36"
    set parsed to U.parse_user_agent(ua)
    expect parsed.browser_name to be "Amazon Silk"
    expect parsed.browser_version to be "98.2.1"
    expect parsed.device_type to be "tablet"
    expect parsed.device_brand to be "Amazon"
end

test "does not report Firefox version tokens as Android device models"
    import web_user_agent_parse as U
    set firefox_ua to "Mozilla/5.0 (Android 13; Mobile; rv:121.0) Gecko/121.0 Firefox/121.0"
    set firefox to U.parse_user_agent(firefox_ua)
    expect firefox.browser_name to be "Firefox"
    expect firefox.device_type to be "mobile"
    expect firefox.device_model to be ""
    set focus_ua to "Mozilla/5.0 (Android 13; Mobile; rv:121.0) Gecko/121.0 Firefox/121.0 Focus/121.0"
    expect U.browser_name(focus_ua) to be "Firefox Focus"
    expect U.device_model(focus_ua) to be ""
end

test "parses Opera on iOS instead of Safari"
    import web_user_agent_parse as U
    set ua to "Mozilla/5.0 (iPhone; CPU iPhone OS 16_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) OPiOS/16.0.14.125856 Mobile/15E148 Safari/9537.53"
    set parsed to U.parse_user_agent(ua)
    expect parsed.browser_name to be "Opera"
    expect parsed.browser_version to be "16.0.14.125856"
    expect parsed.os_name to be "iOS"
    expect parsed.device_type to be "mobile"
end

test "extracts slash-form versions for social apps"
    import web_user_agent_parse as U
    set snapchat to "Snapchat/12.44.0.0 (iPhone; iOS 17.1)"
    set tiktok to "TikTok/30.1.0 (iPhone; iOS 17.1)"
    set instagram to "Instagram/312.0.0 (iPhone; iOS 17.1)"
    expect U.browser_name(snapchat) to be "Snapchat"
    expect U.browser_version(snapchat) to be "12.44.0.0"
    expect U.browser_name(tiktok) to be "TikTok"
    expect U.browser_version(tiktok) to be "30.1.0"
    expect U.browser_name(instagram) to be "Instagram"
    expect U.browser_version(instagram) to be "312.0.0"
end

test "classifies Dalvik and browserless Android phone traffic as mobile"
    import web_user_agent_parse as U
    set dalvik_ua to "Dalvik/2.1.0 (Linux; U; Android 13; Pixel 7 Build/TQ3A.230901.001)"
    set dalvik to U.parse_user_agent(dalvik_ua)
    expect dalvik.os_name to be "Android"
    expect dalvik.device_type to be "mobile"
    expect dalvik.is_mobile to be yes
    expect dalvik.device_model to be "Pixel 7"
    set app_ua to "MyApp/1.0 (Linux; Android 13; Pixel 7)"
    expect U.device_type(app_ua) to be "mobile"
    expect U.device_model(app_ua) to be "Pixel 7"
end

test "preserves non-ASCII models and handles emoji-only input"
    import web_user_agent_parse as U
    set unicode_ua to "Mozilla/5.0 (Linux; Android 13; Café Phone) AppleWebKit/537.36 Chrome/119.0.0.0 Mobile Safari/537.36"
    set unicode to U.parse_user_agent(unicode_ua)
    expect unicode.browser_name to be "Chrome"
    expect unicode.device_type to be "mobile"
    expect unicode.device_model to be "Café Phone"
    set emoji to U.parse_user_agent("😀😀😀")
    expect emoji.browser_name to be "Unknown"
    expect emoji.os_name to be "Unknown"
    expect emoji.device_type to be "unknown"
    expect U.browser_version("Chrome/" + "....................") to be ""
    expect U.browser_version("Chrome/" + "////////////") to be ""
end
