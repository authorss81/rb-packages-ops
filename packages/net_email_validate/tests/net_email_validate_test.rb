// Tests for the net_email_validate package.

test "net_email_validate: is_email accepts ordinary ASCII addresses"
    import net_email_validate as E
    expect E.is_email("user@example.com") to be yes
    expect E.is_email("User.Name@Example.COM") to be yes
    expect E.is_email("first.last@sub.example.co.uk") to be yes
    expect E.is_email("user+tag@example.com") to be yes
    expect E.is_email("user_name@example.com") to be yes
    expect E.is_email("user-name@example.com") to be yes
    expect E.is_email("a@b.co") to be yes
    expect E.is_email("a@localhost") to be yes
    expect E.is_email("3com@example.com") to be yes
end

test "net_email_validate: is_email accepts RFC 5322 atext characters"
    import net_email_validate as E
    expect E.is_email("!def!xyz%abc@example.com") to be yes
    expect E.is_email("customer/department=shipping@example.com") to be yes
    expect E.is_email("$A12345@example.com") to be yes
    expect E.is_email("_somename@example.com") to be yes
    expect E.is_email("test'email@example.com") to be yes
    expect E.is_email("name&company@example.com") to be yes
    expect E.is_email("user*mail@example.com") to be yes
    expect E.is_email("a.b-c+d_e=f@example.com") to be yes
end

test "net_email_validate: is_email accepts quoted local parts"
    import net_email_validate as E
    expect E.is_email("\"john..doe\"@example.com") to be yes
    expect E.is_email("\"john doe\"@example.com") to be yes
    expect E.is_email("\"john@doe\"@example.com") to be yes
    expect E.is_email("\"john\\\"doe\"@example.com") to be yes
    expect E.is_email("\"back\\slash\"@example.com") to be yes
    expect E.is_email("\" leading and trailing \"@example.com") to be yes
end

test "net_email_validate: is_email is strict about surrounding spaces"
    import net_email_validate as E
    expect E.is_email("  user@example.com  ") to be no
    expect E.is_email(" user@example.com") to be no
    expect E.is_email("user@example.com ") to be no
    expect E.is_email("user@example.com") to be yes
    expect E.is_email("   ") to be no
    expect E.normalize_email("  user@example.com  ") to be "user@example.com"
end

test "net_email_validate: is_email rejects missing or extra separators"
    import net_email_validate as E
    expect E.is_email("") to be no
    expect E.is_email("user") to be no
    expect E.is_email("@example.com") to be no
    expect E.is_email("user@") to be no
    expect E.is_email("user@@example.com") to be no
    expect E.is_email("a@b@c") to be no
    expect E.is_email("user@example.com@example.com") to be no
end

test "net_email_validate: is_email rejects malformed local parts"
    import net_email_validate as E
    expect E.is_email(".user@example.com") to be no
    expect E.is_email("user.@example.com") to be no
    expect E.is_email("us..er@example.com") to be no
    expect E.is_email("us er@example.com") to be no
    expect E.is_email("us(er)@example.com") to be no
    expect E.is_email("us<er>@example.com") to be no
    expect E.is_email("us[er]@example.com") to be no
    expect E.is_email("us:er@example.com") to be no
    expect E.is_email("us;er@example.com") to be no
    expect E.is_email("us\\er@example.com") to be no
    expect E.is_email("us\"er@example.com") to be no
    expect E.is_email("us,er@example.com") to be no
end

test "net_email_validate: is_email rejects malformed quoted local parts"
    import net_email_validate as E
    expect E.is_email("\"\"@example.com") to be yes
    expect E.is_email("\"john@example.com") to be no
    expect E.is_email("\"john\"doe@example.com") to be no
    expect E.is_email("\"john\"doe\"@example.com") to be no
    expect E.is_email("\"john\\\"@example.com") to be no
end

test "net_email_validate: is_email rejects malformed domains"
    import net_email_validate as E
    expect E.is_email("user@.example.com") to be no
    expect E.is_email("user@example.com.") to be no
    expect E.is_email("user@example..com") to be no
    expect E.is_email("user@-example.com") to be no
    expect E.is_email("user@example-.com") to be no
    expect E.is_email("user@exa_mple.com") to be no
    expect E.is_email("user@example+com") to be no
    expect E.is_email("user@exa mple.com") to be no
    expect E.is_email("user@ example.com") to be no
    expect E.is_email("user@[127.0.0.1]") to be no
end

test "net_email_validate: is_email rejects controls, non-ASCII, and non-text"
    import net_email_validate as E
    expect E.is_email("us\ner@example.com") to be no
    expect E.is_email("user@exam\tple.com") to be no
    expect E.is_email("user@example.com\n") to be no
    expect E.is_email("\tuser@example.com") to be no
    expect E.is_email("üser@example.com") to be no
    expect E.is_email("user@münchen.de") to be no
    expect E.is_email("用户@例子.广告") to be no
    expect E.is_email("\u00A0user@example.com") to be no
    expect E.is_email("user@example.com\u00A0") to be no
    expect E.is_email("\u0085user@example.com") to be no
    expect E.is_email("user@example.com\u0085") to be no
    expect E.is_email("\u2000user@example.com") to be no
    expect E.is_email("user@example.com\u2000") to be no
    expect E.is_email("\u2003user@example.com") to be no
    expect E.is_email("user@example.com\u2003") to be no
    expect E.is_email("\u200Auser@example.com") to be no
    expect E.is_email("user@example.com\u200A") to be no
    expect E.is_email("\u2028user@example.com") to be no
    expect E.is_email("user@example.com\u2028") to be no
    expect E.is_email("\u2029user@example.com") to be no
    expect E.is_email("user@example.com\u2029") to be no
    expect E.is_email("\u202Fuser@example.com") to be no
    expect E.is_email("user@example.com\u202F") to be no
    expect E.is_email("\u205Fuser@example.com") to be no
    expect E.is_email("user@example.com\u205F") to be no
    expect E.is_email("\u3000user@example.com") to be no
    expect E.is_email("user@example.com\u3000") to be no
    expect E.is_email("us\u2028er@example.com") to be no
    expect E.is_email("\uFEFFuser@example.com") to be no
    expect E.is_email(42) to be no
    expect E.is_email(nothing) to be no
    expect E.is_email([]) to be no
    expect E.is_email({}) to be no
end

test "net_email_validate: local and total length limits are enforced"
    import net_email_validate as E
    set local64 to ""
    set index to 0
    while index < 64
        set local64 to local64 + "a"
        set index to index + 1
    end
    set local65 to local64 + "a"
    expect length(local64) to be 64
    expect E.local_part_valid(local64) to be yes
    expect E.local_part_valid(local65) to be no
    expect E.is_email(local64 + "@example.com") to be yes
    expect E.is_email(local65 + "@example.com") to be no
    set label63 to ""
    set index to 0
    while index < 63
        set label63 to label63 + "a"
        set index to index + 1
    end
    set label61 to text.slice(label63, 0, 61)
    set label62 to text.slice(label63, 0, 62)
    set fit_address to local64 + "@" + label63 + "." + label63 + "." + label61
    set long_address to local64 + "@" + label63 + "." + label63 + "." + label62
    expect length(fit_address) to be 254
    expect E.is_email(fit_address) to be yes
    expect length(long_address) to be 255
    expect E.is_email(long_address) to be no
end

test "net_email_validate: domain label and size limits are enforced"
    import net_email_validate as E
    set label63 to ""
    set index to 0
    while index < 63
        set label63 to label63 + "a"
        set index to index + 1
    end
    set label64 to label63 + "a"
    set label61 to text.slice(label63, 0, 61)
    set label62 to text.slice(label63, 0, 62)
    expect E.domain_part_valid(label63) to be yes
    expect E.domain_part_valid(label64) to be no
    expect E.domain_part_valid(label63 + "." + label63 + "." + label63 + "." + label61) to be yes
    expect E.domain_part_valid(label63 + "." + label63 + "." + label63 + "." + label62) to be no
    expect E.is_email("a@" + label63) to be yes
    expect E.is_email("a@" + label64) to be no
end

test "net_email_validate: split_email separates the local part and domain"
    import net_email_validate as E
    expect E.split_email("user@example.com") to be {local: "user", domain: "example.com"}
    expect E.split_email("  user@example.com  ") to be {local: "user", domain: "example.com"}
    expect E.split_email("User.Name@Example.COM") to be {local: "User.Name", domain: "Example.COM"}
    expect E.split_email("\"john@doe\"@example.com") to be {local: "\"john@doe\"", domain: "example.com"}
    expect E.split_email("a@b@c") to be {local: "a@b", domain: "c"}
    expect E.split_email("a..b@example.com") to be {local: "a..b", domain: "example.com"}
end

test "net_email_validate: split_email rejects inputs without two parts"
    import net_email_validate as E
    expect E.split_email("") to be nothing
    expect E.split_email("user") to be nothing
    expect E.split_email("@example.com") to be nothing
    expect E.split_email("user@") to be nothing
    expect E.split_email("\"john@doe\"") to be nothing
    expect E.split_email(42) to be nothing
    expect E.split_email(nothing) to be nothing
end

test "net_email_validate: normalize_email trims and lowercases the domain"
    import net_email_validate as E
    expect E.normalize_email("User.Name@Example.COM") to be "User.Name@example.com"
    expect E.normalize_email("  User@Example.COM  ") to be "User@example.com"
    expect E.normalize_email("user+tag@SUB.EXAMPLE.COM") to be "user+tag@sub.example.com"
    expect E.normalize_email("\"John.Doe\"@Example.COM") to be "\"John.Doe\"@example.com"
    expect E.normalize_email("a@LOCALHOST") to be "a@localhost"
end

test "net_email_validate: normalize_email rejects invalid addresses"
    import net_email_validate as E
    expect E.normalize_email("not-an-email") to be nothing
    expect E.normalize_email("user@-bad.com") to be nothing
    expect E.normalize_email("user@example..com") to be nothing
    expect E.normalize_email("") to be nothing
    expect E.normalize_email("  ") to be nothing
    expect E.normalize_email("\u00A0User@Example.COM\u00A0") to be nothing
    expect E.normalize_email("\u0085User@Example.COM") to be nothing
    expect E.normalize_email("\u2000User@Example.COM") to be nothing
    expect E.normalize_email("\u2003User@Example.COM") to be nothing
    expect E.normalize_email("\u2028User@Example.COM") to be nothing
    expect E.normalize_email("User@Example.COM\u2028") to be nothing
    expect E.normalize_email("\u2029User@Example.COM") to be nothing
    expect E.normalize_email("User@Example.COM\u2029") to be nothing
    expect E.normalize_email("\u202FUser@Example.COM") to be nothing
    expect E.normalize_email("User@Example.COM\u202F") to be nothing
    expect E.normalize_email("\u205FUser@Example.COM") to be nothing
    expect E.normalize_email("User@Example.COM\u205F") to be nothing
    expect E.normalize_email("\u3000User@Example.COM") to be nothing
    expect E.normalize_email("User@Example.COM\u3000") to be nothing
    expect E.normalize_email(42) to be nothing
    expect E.normalize_email(nothing) to be nothing
end

test "net_email_validate: split_email accepts only ASCII space padding"
    import net_email_validate as E
    expect E.split_email("  user@example.com  ") to be {local: "user", domain: "example.com"}
    expect E.split_email("\u00A0user@example.com") to be nothing
    expect E.split_email("user@example.com\u3000") to be nothing
    expect E.split_email("\u2028user@example.com\u2029") to be nothing
    expect E.split_email("\tuser@example.com") to be nothing
    expect E.split_email("user@example.com\n") to be nothing
end

test "net_email_validate: local_part_valid covers dot-atoms and quoted strings"
    import net_email_validate as E
    expect E.local_part_valid("user") to be yes
    expect E.local_part_valid("user.name") to be yes
    expect E.local_part_valid("user+tag") to be yes
    expect E.local_part_valid("\"john doe\"") to be yes
    expect E.local_part_valid("\"john@doe\"") to be yes
    expect E.local_part_valid("\"john..doe\"") to be yes
    expect E.local_part_valid("") to be no
    expect E.local_part_valid(".") to be no
    expect E.local_part_valid(".user") to be no
    expect E.local_part_valid("user.") to be no
    expect E.local_part_valid("us..er") to be no
    expect E.local_part_valid("us er") to be no
    expect E.local_part_valid("us@er") to be no
    expect E.local_part_valid("\"") to be no
    expect E.local_part_valid("\"\"") to be yes
    expect E.local_part_valid("\"unclosed") to be no
    expect E.local_part_valid("üser") to be no
    expect E.local_part_valid(42) to be no
    expect E.local_part_valid(nothing) to be no
end

test "net_email_validate: domain_part_valid applies hostname label rules"
    import net_email_validate as E
    expect E.domain_part_valid("example.com") to be yes
    expect E.domain_part_valid("EXAMPLE.COM") to be yes
    expect E.domain_part_valid("localhost") to be yes
    expect E.domain_part_valid("a") to be yes
    expect E.domain_part_valid("a1-b2.example") to be yes
    expect E.domain_part_valid("xn--mnchen-3ya.de") to be yes
    expect E.domain_part_valid("") to be no
    expect E.domain_part_valid(".example.com") to be no
    expect E.domain_part_valid("example.com.") to be no
    expect E.domain_part_valid("example..com") to be no
    expect E.domain_part_valid("-example.com") to be no
    expect E.domain_part_valid("example-.com") to be no
    expect E.domain_part_valid("exa_mple.com") to be no
    expect E.domain_part_valid("münchen.de") to be no
    expect E.domain_part_valid(42) to be no
    expect E.domain_part_valid(nothing) to be no
end

test "net_email_validate: normalized addresses remain valid"
    import net_email_validate as E
    set addresses to ["User@Example.COM", "first.last@sub.example.co.uk", "user+tag@example.com", "\"john@doe\"@example.com", "a@localhost"]
    for each address in addresses
        set normalized to E.normalize_email(address)
        expect normalized is not nothing to be yes
        expect E.is_email(normalized) to be yes
    end
end
