test "new_cache starts empty with the requested capacity"
    import data_lru_cache to C
    set cache to C.new_cache(3)
    expect C.size(cache) to be 0
    expect C.capacity(cache) to be 3
    expect C.keys(cache) to be []
end
test "put stores a value and get reads it back"
    import data_lru_cache to C
    set cache to C.new_cache(2)
    set cache to C.put(cache, "alpha", 10)
    expect C.size(cache) to be 1
    expect C.get(cache, "alpha") to be 10
end
test "put overwrites an existing key without growing the cache"
    import data_lru_cache to C
    set cache to C.new_cache(2)
    set cache to C.put(cache, "alpha", 10)
    set cache to C.put(cache, "alpha", 20)
    expect C.size(cache) to be 1
    expect C.get(cache, "alpha") to be 20
end
test "get of a missing key answers nothing and leaves the cache unchanged"
    import data_lru_cache to C
    set cache to C.new_cache(2)
    set cache to C.put(cache, "alpha", 10)
    expect C.get(cache, "missing") is nothing to be yes
    expect C.size(cache) to be 1
    expect C.get(cache, "alpha") to be 10
end
test "put beyond capacity evicts the least recently used key"
    import data_lru_cache to C
    set cache to C.new_cache(2)
    set cache to C.put(cache, "a", 1)
    set cache to C.put(cache, "b", 2)
    set cache to C.put(cache, "c", 3)
    expect C.size(cache) to be 2
    expect C.get(cache, "a") is nothing to be yes
    expect C.get(cache, "b") to be 2
    expect C.get(cache, "c") to be 3
end
test "get promotes the key it reads to the most recent position"
    import data_lru_cache to C
    set cache to C.new_cache(2)
    set cache to C.put(cache, "a", 1)
    set cache to C.put(cache, "b", 2)
    expect C.get(cache, "a") to be 1
    set cache to C.put(cache, "c", 3)
    expect C.get(cache, "a") to be 1
    expect C.get(cache, "b") is nothing to be yes
end
test "put of an existing key also promotes it"
    import data_lru_cache to C
    set cache to C.new_cache(2)
    set cache to C.put(cache, "a", 1)
    set cache to C.put(cache, "b", 2)
    set cache to C.put(cache, "a", 11)
    set cache to C.put(cache, "c", 3)
    expect C.get(cache, "a") to be 11
    expect C.get(cache, "b") is nothing to be yes
end
test "evict removes the least recently used entry and reports it"
    import data_lru_cache to C
    set cache to C.new_cache(3)
    set cache to C.put(cache, "a", 1)
    set cache to C.put(cache, "b", 2)
    set cache to C.evict(cache)
    expect C.size(cache) to be 1
    expect cache.last_evicted_key to be "a"
    expect cache.last_evicted_value to be 1
    expect C.get(cache, "a") is nothing to be yes
    expect C.get(cache, "b") to be 2
end
test "evict on an empty cache is a no-op"
    import data_lru_cache to C
    set cache to C.new_cache(2)
    set cache to C.evict(cache)
    expect C.size(cache) to be 0
    expect cache.has_eviction to be no
    expect cache.last_evicted_key is nothing to be yes
end
test "capacity one keeps only the newest key"
    import data_lru_cache to C
    set cache to C.new_cache(1)
    set cache to C.put(cache, "a", 1)
    set cache to C.put(cache, "b", 2)
    expect C.size(cache) to be 1
    expect C.get(cache, "a") is nothing to be yes
    expect C.get(cache, "b") to be 2
end
test "peek and contains_key do not change recency"
    import data_lru_cache to C
    set cache to C.new_cache(2)
    set cache to C.put(cache, "a", 1)
    set cache to C.put(cache, "b", 2)
    expect C.peek(cache, "a") to be 1
    expect C.contains_key(cache, "a") to be yes
    set cache to C.put(cache, "c", 3)
    expect C.get(cache, "a") is nothing to be yes
    expect C.get(cache, "b") to be 2
end
test "keys are listed from least to most recently used"
    import data_lru_cache to C
    set cache to C.new_cache(3)
    set cache to C.put(cache, "a", 1)
    set cache to C.put(cache, "b", 2)
    set cache to C.put(cache, "c", 3)
    expect C.keys(cache) to be ["a", "b", "c"]
    expect C.get(cache, "a") to be 1
    expect C.keys(cache) to be ["b", "c", "a"]
end
test "clear empties the cache without changing its capacity"
    import data_lru_cache to C
    set cache to C.new_cache(2)
    set cache to C.put(cache, "a", 1)
    set cache to C.put(cache, "b", 2)
    set cache to C.clear(cache)
    expect C.size(cache) to be 0
    expect C.capacity(cache) to be 2
    expect C.get(cache, "a") is nothing to be yes
end
test "two caches keep independent entries and recency"
    import data_lru_cache to C
    set first to C.new_cache(2)
    set second to C.new_cache(2)
    set first to C.put(first, "a", 1)
    set second to C.put(second, "b", 2)
    expect C.get(first, "a") to be 1
    expect C.get(second, "b") to be 2
    expect C.get(first, "b") is nothing to be yes
    expect C.get(second, "a") is nothing to be yes
end
test "mixed key kinds stay distinct"
    import data_lru_cache to C
    set cache to C.new_cache(4)
    set cache to C.put(cache, 1, "number")
    set cache to C.put(cache, "1", "text")
    set cache to C.put(cache, yes, "boolean")
    expect C.size(cache) to be 3
    expect C.get(cache, 1) to be "number"
    expect C.get(cache, "1") to be "text"
    expect C.get(cache, yes) to be "boolean"
end
test "a stored nothing value is present even though get answers nothing"
    import data_lru_cache to C
    set cache to C.new_cache(2)
    set cache to C.put(cache, "empty", nothing)
    expect C.contains_key(cache, "empty") to be yes
    expect C.get(cache, "empty") is nothing to be yes
    expect C.size(cache) to be 1
end
test "hits and misses are counted in the cache statistics"
    import data_lru_cache to C
    set cache to C.new_cache(2)
    set cache to C.put(cache, "a", 1)
    expect C.get(cache, "a") to be 1
    expect C.get(cache, "missing") is nothing to be yes
    set summary to C.stats(cache)
    expect summary.hits to be 1
    expect summary.misses to be 1
end
test "a long deterministic sequence evicts in least-recently-used order"
    import data_lru_cache to C
    set cache to C.new_cache(3)
    set cache to C.put(cache, "a", 1)
    set cache to C.put(cache, "b", 2)
    set cache to C.put(cache, "c", 3)
    set cache to C.put(cache, "d", 4)
    set cache to C.put(cache, "e", 5)
    expect C.get(cache, "c") to be 3
    set cache to C.put(cache, "f", 6)
    expect C.keys(cache) to be ["e", "c", "f"]
    expect C.get(cache, "d") is nothing to be yes
end
test "the eviction counter grows with each automatic eviction"
    import data_lru_cache to C
    set cache to C.new_cache(2)
    set cache to C.put(cache, "a", 1)
    set cache to C.put(cache, "b", 2)
    set cache to C.put(cache, "c", 3)
    set cache to C.put(cache, "d", 4)
    set summary to C.stats(cache)
    expect summary.evictions to be 2
    expect summary.last_evicted_key to be "b"
end
test "new_cache refuses a zero capacity"
    import data_lru_cache to C
    set caught to no
    try
        set cache to C.new_cache(0)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "new_cache refuses a negative capacity"
    import data_lru_cache to C
    set caught to no
    try
        set cache to C.new_cache(-4)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "new_cache refuses a fractional capacity"
    import data_lru_cache to C
    set caught to no
    try
        set cache to C.new_cache(2.5)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "new_cache refuses a capacity that is not a number"
    import data_lru_cache to C
    set caught to no
    try
        set cache to C.new_cache("many")
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set caught to yes
    end
    expect caught to be yes
end
test "a failed capacity check leaves no cache registered"
    import data_lru_cache to C
    set before to C.new_cache(1)
    set before_id to before.id
    set caught to no
    try
        set cache to C.new_cache(0)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set caught to yes
    end
    set good to C.new_cache(1)
    set good to C.put(good, "a", 1)
    expect caught to be yes
    expect good.id to be before_id + 1
    expect C.size(good) to be 1
    expect C.size(before) to be 0
end
test "nothing key stays distinct from text and stored values remain addressable"
    import data_lru_cache to C
    set cache to C.new_cache(4)
    set cache to C.put(cache, nothing, "nil-key")
    set cache to C.put(cache, "nothing", "text-key")
    set cache to C.put(cache, 0, "zero")
    set cache to C.put(cache, no, "false")
    expect C.size(cache) to be 4
    expect C.get(cache, nothing) to be "nil-key"
    expect C.get(cache, "nothing") to be "text-key"
    expect C.get(cache, 0) to be "zero"
    expect C.get(cache, no) to be "false"
end
test "separate caches keep separate statistics"
    import data_lru_cache to C
    set first to C.new_cache(1)
    set second to C.new_cache(2)
    set first to C.put(first, "a", 1)
    set first to C.put(first, "b", 2)
    expect C.get(second, "a") is nothing to be yes
    set first_stats to C.stats(first)
    set second_stats to C.stats(second)
    expect first_stats.evictions to be 1
    expect second_stats.evictions to be 0
    expect second_stats.misses to be 1
    expect second_stats.hits to be 0
end


test "empty, Unicode-normalization, and overlong keys are handled explicitly"
    import data_lru_cache to C
    set cache to C.new_cache(6)
    set composed to "\u00e9"
    set decomposed to "e\u0301"
    set cache to C.put(cache, "", "empty-key")
    set cache to C.put(cache, composed, "nfc")
    set cache to C.put(cache, decomposed, "nfd")
    expect C.size(cache) to be 3
    expect C.get(cache, "") to be "empty-key"
    expect C.get(cache, composed) to be "nfc"
    expect C.get(cache, decomposed) to be "nfd"
    expect C.contains_key(cache, "") to be yes
    set long_ok to ""
    repeat 1024 times
        set long_ok to long_ok + "a"
    end
    set cache to C.put(cache, long_ok, "long-ok")
    expect C.get(cache, long_ok) to be "long-ok"
    set long_bad to ""
    repeat 1025 times
        set long_bad to long_bad + "a"
    end
    set caught to no
    try
        set cache to C.put(cache, long_bad, "too-long")
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set caught to yes
    end
    expect caught to be yes
    expect C.size(cache) to be 4
    set contains_caught to no
    try
        set ignored to C.contains_key(cache, long_bad)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set contains_caught to yes
    end
    expect contains_caught to be yes
end

test "non-finite capacity construction fails closed and new_cache only sees constructed values"
    import data_lru_cache to C
    import math to M
    // Construction and new_cache rejection are measured separately so an
    // unrelated arithmetic failure can never be mistaken for validation. If
    // the host materializes a non-finite value, new_cache must reject it with
    // the package's capacity error; if the host refuses at the value boundary,
    // that host error is asserted explicitly rather than silently accepted.
    set construction_rejected to 0
    set new_cache_rejected to 0
    set attempts to [0, 1, 2, 3, 4]
    for each kind in attempts
        set candidate to nothing
        set constructed to no
        set construction_caught to no
        try
            if kind is 0 then
                set candidate to to_number("NaN")
            else if kind is 1 then
                set candidate to to_number("Infinity")
            else if kind is 2 then
                set candidate to 1.0 / 0.0
            else if kind is 3 then
                set candidate to M.sqrt(0 - 1)
            else
                set candidate to M.exp(1000)
            end
            set constructed to yes
        catch error of Runtime problem
            set construction_caught to yes
            set construction_message to to_text(problem.message)
            expect (contains(construction_message, "not a finite number") or contains(construction_message, "Division by zero") or contains(construction_message, "pow") or contains(construction_message, "sqrt") or contains(construction_message, "exp")) to be yes
        end
        if constructed then
            set cache_caught to no
            try
                set probe to C.new_cache(candidate)
                set probe to nothing
            catch error of Runtime problem
                set cache_caught to yes
                expect contains(to_text(problem.message), "data_lru_cache: capacity must be a whole number from 1 to 4096") to be yes
            end
            expect cache_caught to be yes
            if cache_caught then
                set new_cache_rejected to new_cache_rejected + 1
            end
        else
            expect construction_caught to be yes
            set construction_rejected to construction_rejected + 1
        end
    end
    expect construction_rejected + new_cache_rejected to be 5
    // At least one rejection path was exercised for every attempt, and giant
    // finite/in-fraction capacities always reach the package validator.
    set fraction_caught to no
    try
        set probe to C.new_cache(2.5)
    catch error of Runtime problem
        set fraction_caught to yes
        expect contains(to_text(problem.message), "data_lru_cache: capacity must be a whole number from 1 to 4096") to be yes
    end
    expect fraction_caught to be yes
    set giant_caught to no
    try
        set probe to C.new_cache(1e308)
    catch error of Runtime problem
        set giant_caught to yes
        expect contains(to_text(problem.message), "data_lru_cache: capacity must be a whole number from 1 to 4096") to be yes
    end
    expect giant_caught to be yes
    set negative_giant_caught to no
    try
        set probe to C.new_cache(0 - 1e308)
    catch error of Runtime problem
        set negative_giant_caught to yes
        expect contains(to_text(problem.message), "data_lru_cache: capacity must be a whole number from 1 to 4096") to be yes
    end
    expect negative_giant_caught to be yes
end

test "capacity above the hard bound is refused"
    import data_lru_cache to C
    set caught to no
    try
        set cache to C.new_cache(4097)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set largest to C.new_cache(4096)
    expect C.capacity(largest) to be 4096
    expect C.delete_cache(largest) to be yes
end

test "list and record keys are rejected without mutating the cache"
    import data_lru_cache to C
    set cache to C.new_cache(2)
    set cache to C.put(cache, "keep", 1)
    expect C.get(cache, "keep") to be 1
    set before to C.stats(cache)
    set bad_keys to [[1, 2], {a: 1}]
    for each bad in bad_keys
        set caught to no
        try
            set cache to C.put(cache, bad, 9)
        catch error of Runtime problem
            expect contains(to_text(problem.message), "data_lru_cache:") to be yes
            set caught to yes
        end
        expect caught to be yes
        set get_caught to no
        try
            set ignored to C.get(cache, bad)
        catch error of Runtime problem
            expect contains(to_text(problem.message), "data_lru_cache:") to be yes
            set get_caught to yes
        end
        expect get_caught to be yes
    end
    set nan_constructed to no
    set nan_key to nothing
    try
        set nan_key to to_number("NaN")
        set nan_constructed to yes
    catch error of Runtime problem
        expect contains(to_text(problem.message), "NaN is not a finite number") to be yes
    end
    if nan_constructed then
        set nonfinite_caught to no
        try
            set cache to C.put(cache, nan_key, 9)
        catch error of Runtime problem
            set nonfinite_caught to yes
            expect contains(to_text(problem.message), "data_lru_cache: key number must be finite") to be yes
        end
        expect nonfinite_caught to be yes
    end
    set after to C.stats(cache)
    expect after.size to be 1
    expect after.hits to be before.hits
    expect after.misses to be before.misses
    expect after.evictions to be before.evictions
    expect C.keys(cache) to be ["keep"]
    expect C.peek(cache, "keep") to be 1
end

test "values and keys are defensively copied"
    import data_lru_cache to C
    set cache to C.new_cache(2)
    set source_list to [1, 2]
    set source_record to {a: 1, items: [2]}
    set cache to C.put(cache, "list", source_list)
    set cache to C.put(cache, "record", source_record)
    append("source_list", 3)
    set source_record.a to 99
    expect C.peek(cache, "list") to be [1, 2]
    expect C.peek(cache, "record") to be {a: 1, items: [2]}
    set out to C.get(cache, "list")
    append("out", 4)
    expect C.peek(cache, "list") to be [1, 2]
    set out_record to C.peek(cache, "record")
    set out_record.a to 42
    expect C.peek(cache, "record").a to be 1
    set listed to C.keys(cache)
    append("listed", "extra")
    expect C.keys(cache) to be ["record", "list"]
    set evicted to C.evict(cache)
    expect evicted.last_evicted_key to be "record"
    expect evicted.last_evicted_value to be {a: 1, items: [2]}
    expect C.peek(evicted, "list") to be [1, 2]
    expect C.contains_key(evicted, "record") to be no
    set stale_caught to no
    try
        set ignored to C.size(cache)
    catch error of Runtime problem
        set stale_caught to yes
        expect contains(to_text(problem.message), "data_lru_cache: invalid or forged cache handle") to be yes
    end
    expect stale_caught to be yes
end

test "stats snapshot and handles do not expose or corrupt internal state"
    import data_lru_cache to C
    set cache to C.new_cache(2)
    set cache to C.put(cache, "a", 1)
    expect C.get(cache, "a") to be 1
    set summary to C.stats(cache)
    set summary.hits to 999
    set summary.misses to 999
    set summary.capacity to 99
    set fresh to C.stats(cache)
    expect fresh.hits to be 1
    expect fresh.misses to be 0
    expect fresh.capacity to be 2
    expect C.capacity(cache) to be 2
    expect contains(keys(summary), "token") to be no
    expect contains(keys(summary), "checksum") to be no
    expect contains(keys(summary), "entries") to be no
    expect contains(keys(cache), "token") to be no
    expect contains(keys(cache), "entries") to be no
end

test "forged or tampered cache handles are refused"
    import data_lru_cache to C
    set cache to C.new_cache(2)
    set cache to C.put(cache, "a", 1)
    set fake to {id: cache.id, capacity: 2, entries: [], hits: 0, misses: 0}
    set caught to no
    try
        set ignored to C.size(fake)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set tampered_capacity to cache
    set tampered_capacity.capacity to 99
    set caught to no
    try
        set ignored to C.size(tampered_capacity)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set tampered_id to cache
    set tampered_id.id to cache.id + 1
    set caught to no
    try
        set ignored to C.get(tampered_id, "a")
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set caught to yes
    end
    expect caught to be yes
    set tampered_checksum to cache
    set tampered_checksum.checksum to "not-the-checksum"
    set caught to no
    try
        set ignored to C.stats(tampered_checksum)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set caught to yes
    end
    expect caught to be yes
    expect C.get(cache, "a") to be 1
end

test "clear resets every statistic and observation field"
    import data_lru_cache to C
    set cache to C.new_cache(2)
    set cache to C.put(cache, "a", 1)
    set cache to C.put(cache, "b", 2)
    set cache to C.put(cache, "c", 3)
    expect C.get(cache, "b") to be 2
    expect C.get(cache, "missing") is nothing to be yes
    set cache to C.clear(cache)
    set summary to C.stats(cache)
    expect summary.size to be 0
    expect summary.capacity to be 2
    expect summary.hits to be 0
    expect summary.misses to be 0
    expect summary.evictions to be 0
    expect summary.has_eviction to be no
    expect summary.last_evicted_key is nothing to be yes
    expect summary.last_evicted_value is nothing to be yes
    expect summary.last_key is nothing to be yes
    expect summary.last_value is nothing to be yes
    expect summary.last_hit to be no
    expect cache.last_evicted_key is nothing to be yes
    expect cache.has_eviction to be no
end

test "an over-deep value is rejected atomically"
    import data_lru_cache to C
    set cache to C.new_cache(1)
    set cache to C.put(cache, "keep", 1)
    set deep to 0
    set depth to 0
    while depth < 130
        set deep to [deep]
        set depth to depth + 1
    end
    set caught to no
    try
        set cache to C.put(cache, "deep", deep)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set caught to yes
    end
    expect caught to be yes
    expect C.size(cache) to be 1
    expect C.contains_key(cache, "deep") to be no
    expect C.get(cache, "keep") to be 1
end

test "cache registry is bounded and delete_cache cleans up stale handles"
    import data_lru_cache to C
    set kept to []
    set caught to no
    set registry_error to ""
    set guard to 0
    while guard < 600 and caught is no
        try
            append("kept", C.new_cache(1))
        catch error of Runtime problem
            set caught to yes
            set registry_error to to_text(problem.message)
        end
        set guard to guard + 1
    end
    expect caught to be yes
    expect contains(registry_error, "data_lru_cache: cache registry is full; delete unused caches first") to be yes
    expect length(kept) to be 256
    set guard_limit_caught to no
    try
        set overflow to C.new_cache(1)
    catch error of Runtime problem
        set guard_limit_caught to yes
        expect contains(to_text(problem.message), "data_lru_cache: cache registry is full; delete unused caches first") to be yes
    end
    expect guard_limit_caught to be yes
    set victim to kept[0]
    set victim_id to victim.id
    expect C.delete_cache(victim) to be yes
    set stale_caught to no
    try
        set ignored to C.size(victim)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set stale_caught to yes
    end
    expect stale_caught to be yes
    set replacement to C.new_cache(1)
    expect replacement.id is not victim_id to be yes
    set replacement to C.put(replacement, "a", 1)
    expect C.get(replacement, "a") to be 1
    set index to 1
    while index < length(kept)
        C.delete_cache(kept[index])
        set index to index + 1
    end
    expect C.delete_cache(replacement) to be yes
    set stale_replacement_caught to no
    try
        set ignored to C.size(replacement)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set stale_replacement_caught to yes
    end
    expect stale_replacement_caught to be yes
    set redelete_caught to no
    try
        set ignored to C.delete_cache(victim)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set redelete_caught to yes
    end
    expect redelete_caught to be yes
    // Isolation check: the shared registry has free slots and a fresh cache
    // works independently after all test-owned caches were removed.
    set after_cleanup to C.new_cache(1)
    set after_cleanup to C.put(after_cleanup, "fresh", 7)
    expect C.get(after_cleanup, "fresh") to be 7
    expect C.delete_cache(after_cleanup) to be yes
end

test "evict on empty cache keeps the handle registered and usable"
    import data_lru_cache to C
    set cache to C.new_cache(2)
    set cache to C.evict(cache)
    expect C.stats(cache).evictions to be 0
    set cache to C.put(cache, "a", 1)
    expect C.get(cache, "a") to be 1
    expect C.stats(cache).hits to be 1
end

test "records are recursively cloned and list and record nesting obey the depth boundary"
    import data_lru_cache to C
    set cache to C.new_cache(2)
    set source to {a: 1, items: [{leaf: [2, 3]}]}
    set cache to C.put(cache, "nested", source)
    set source_items to source.items
    append("source_items", 99)
    expect C.peek(cache, "nested") to be {a: 1, items: [{leaf: [2, 3]}]}
    set out_record to C.peek(cache, "nested")
    set out_items to out_record.items
    append("out_items", 100)
    set out_first to out_items[0]
    set out_leaf to out_first.leaf
    append("out_leaf", 101)
    expect C.peek(cache, "nested") to be {a: 1, items: [{leaf: [2, 3]}]}
    expect C.get(cache, "nested") to be {a: 1, items: [{leaf: [2, 3]}]}

    // list -> record -> list value must also clone every layer.
    set cache to C.put(cache, "listrec", [1, {inner: [2]}])
    set out_list to C.get(cache, "listrec")
    set out_inner_record to out_list[1]
    set out_inner_list to out_inner_record.inner
    append("out_inner_list", 8)
    expect C.peek(cache, "listrec") to be [1, {inner: [2]}]

    // 128 nested lists are allowed; 129 are rejected atomically.
    set ok_list to 0
    set depth to 0
    while depth < 128
        set ok_list to [ok_list]
        set depth to depth + 1
    end
    set cache to C.put(cache, "list128", ok_list)
    expect C.contains_key(cache, "list128") to be yes
    set bad_list to 0
    set depth to 0
    while depth < 129
        set bad_list to [bad_list]
        set depth to depth + 1
    end
    set list_caught to no
    try
        set cache to C.put(cache, "list129", bad_list)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set list_caught to yes
    end
    expect list_caught to be yes
    expect C.contains_key(cache, "list129") to be no
    expect C.contains_key(cache, "list128") to be yes

    // Records are counted against the same depth cap: 128 allowed, 129 rejected.
    set ok_record to 0
    set depth to 0
    while depth < 128
        set ok_record to {child: ok_record}
        set depth to depth + 1
    end
    set cache to C.put(cache, "record128", ok_record)
    expect C.contains_key(cache, "record128") to be yes
    set bad_record to 0
    set depth to 0
    while depth < 129
        set bad_record to {child: bad_record}
        set depth to depth + 1
    end
    set record_caught to no
    try
        set cache to C.put(cache, "record129", bad_record)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set record_caught to yes
    end
    expect record_caught to be yes
    expect C.contains_key(cache, "record129") to be no
    expect C.contains_key(cache, "record128") to be yes
end

test "oversized values are rejected atomically by node and byte budgets"
    import data_lru_cache to C
    set cache to C.new_cache(2)
    set cache to C.put(cache, "keep", "original")
    set before to C.stats(cache)

    set huge_list to []
    set index to 0
    while index < 5000
        append("huge_list", index)
        set index to index + 1
    end
    set node_caught to no
    try
        set cache to C.put(cache, "too_many_nodes", huge_list)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set node_caught to yes
    end
    expect node_caught to be yes
    expect C.size(cache) to be 1
    expect C.contains_key(cache, "too_many_nodes") to be no
    expect C.peek(cache, "keep") to be "original"

    // A failed overwrite must leave both the old value and statistics intact.
    set overwrite_caught to no
    try
        set cache to C.put(cache, "keep", huge_list)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set overwrite_caught to yes
    end
    expect overwrite_caught to be yes
    expect C.peek(cache, "keep") to be "original"

    set huge_text to "a"
    while length(huge_text) < 70000
        set huge_text to huge_text + huge_text
    end
    set text_caught to no
    try
        set cache to C.put(cache, "too_much_text", huge_text)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set text_caught to yes
    end
    expect text_caught to be yes
    expect C.contains_key(cache, "too_much_text") to be no

    // Each text is under the 65536-byte single-value limit, but the total
    // across the list exceeds the cumulative byte budget.
    set part to "a"
    repeat 15 times
        set part to part + part
    end
    expect length(part) to be 32768
    set many_bytes to [part, part, part]
    set bytes_caught to no
    try
        set cache to C.put(cache, "too_many_bytes", many_bytes)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set bytes_caught to yes
    end
    expect bytes_caught to be yes
    expect C.contains_key(cache, "too_many_bytes") to be no

    set after to C.stats(cache)
    expect after.size to be before.size
    expect after.capacity to be before.capacity
    expect after.hits to be before.hits
    expect after.misses to be before.misses
    expect after.evictions to be before.evictions
    expect after.last_key to be before.last_key
    expect after.last_value to be before.last_value
    expect after.last_hit to be before.last_hit
end

test "Unicode key limits are byte accurate and numeric keys are safe and canonical"
    import data_lru_cache to C
    set cache to C.new_cache(10)
    set two_byte to ""
    repeat 512 times
        set two_byte to two_byte + "\u00e9"
    end
    set cache to C.put(cache, two_byte, "exact-1024")
    expect C.get(cache, two_byte) to be "exact-1024"
    set over_two_byte to two_byte + "\u00e9"
    set over_caught to no
    try
        set cache to C.put(cache, over_two_byte, "over")
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set over_caught to yes
    end
    expect over_caught to be yes
    set contains_over_caught to no
    try
        set ignored to C.contains_key(cache, over_two_byte)
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set contains_over_caught to yes
    end
    expect contains_over_caught to be yes

    set three_byte to ""
    repeat 341 times
        set three_byte to three_byte + "\u20ac"
    end
    set cache to C.put(cache, three_byte, "ok-1023")
    expect C.get(cache, three_byte) to be "ok-1023"
    set over_three_byte to three_byte + "\u20ac"
    set three_caught to no
    try
        set cache to C.put(cache, over_three_byte, "over")
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set three_caught to yes
    end
    expect three_caught to be yes

    set cache to C.put(cache, 1.5, "fractional")
    expect C.get(cache, 1.5) to be "fractional"
    set cache to C.put(cache, 9007199254740991, "safe-high")
    expect C.get(cache, 9007199254740991) to be "safe-high"
    set cache to C.put(cache, 0 - 9007199254740991, "safe-low")
    expect C.get(cache, 0 - 9007199254740991) to be "safe-low"
    set high_caught to no
    try
        set cache to C.put(cache, 9007199254740992, "unsafe-high")
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set high_caught to yes
    end
    expect high_caught to be yes
    set low_caught to no
    try
        set cache to C.put(cache, 0 - 9007199254740992, "unsafe-low")
    catch error of Runtime problem
        expect contains(to_text(problem.message), "data_lru_cache:") to be yes
        set low_caught to yes
    end
    expect low_caught to be yes

    set before_size to C.size(cache)
    set cache to C.put(cache, 0, "zero")
    set negative_zero to (0 - 1) * 0
    set cache to C.put(cache, negative_zero, "zero-again")
    expect C.size(cache) to be before_size + 1
    expect C.get(cache, 0) to be "zero-again"
    expect C.get(cache, negative_zero) to be "zero-again"
end

test "every exported handle operation rejects malformed or forged handle fields"
    import data_lru_cache to C
    set base to C.new_cache(3)
    set base to C.put(base, "a", 1)
    set bad_handles to []

    // Malformed advisory metadata fields still fail closed shape validation.
    set bad to base
    set bad.hits to "many"
    append("bad_handles", bad)
    set bad to base
    set bad.misses to 0 - 1
    append("bad_handles", bad)
    set bad to base
    set bad.evictions to 1.5
    append("bad_handles", bad)
    set bad to base
    set bad.has_eviction to "yes"
    append("bad_handles", bad)
    set bad to base
    set bad.last_evicted_key to [1]
    append("bad_handles", bad)
    set bad to base
    set bad.last_key to {a: 1}
    append("bad_handles", bad)
    set bad to base
    set bad.last_hit to "no"
    append("bad_handles", bad)
    // Identity and capability checksum tampering must always be refused.
    set bad to base
    set bad.checksum to "not-the-checksum"
    append("bad_handles", bad)
    set bad to base
    set bad.id to base.id + 1
    append("bad_handles", bad)
    set bad to base
    set bad.capacity to base.capacity + 1
    append("bad_handles", bad)
    // A syntactically valid-looking value field that blows the node budget
    // must also be rejected during handle validation.
    set oversized to []
    set index to 0
    while index < 5000
        append("oversized", index)
        set index to index + 1
    end
    set bad to base
    set bad.last_value to oversized
    append("bad_handles", bad)
    set bad to base
    set bad.last_evicted_value to oversized
    append("bad_handles", bad)
    // Extra and missing fields must be rejected just like tampered fields.
    set bad to base
    set bad.extra to "unexpected"
    append("bad_handles", bad)
    append("bad_handles", {id: base.id, checksum: base.checksum, capacity: base.capacity})

    for each bad_handle in bad_handles
        set operation to 0
        while operation < 11
            set caught to no
            try
                if operation is 0 then
                    set ignored to C.get(bad_handle, "a")
                else if operation is 1 then
                    set ignored to C.put(bad_handle, "b", 2)
                else if operation is 2 then
                    set ignored to C.evict(bad_handle)
                else if operation is 3 then
                    set ignored to C.size(bad_handle)
                else if operation is 4 then
                    set ignored to C.peek(bad_handle, "a")
                else if operation is 5 then
                    set ignored to C.contains_key(bad_handle, "a")
                else if operation is 6 then
                    set ignored to C.keys(bad_handle)
                else if operation is 7 then
                    set ignored to C.clear(bad_handle)
                else if operation is 8 then
                    set ignored to C.stats(bad_handle)
                else if operation is 9 then
                    set ignored to C.capacity(bad_handle)
                else
                    set ignored to C.delete_cache(bad_handle)
                end
            catch error of Runtime problem
                expect contains(to_text(problem.message), "data_lru_cache:") to be yes
                set caught to yes
            end
            expect caught to be yes
            set operation to operation + 1
        end
    end
    // The original valid handle remains unaffected by all forged attempts.
    expect C.size(base) to be 1
    expect C.get(base, "a") to be 1
    expect C.delete_cache(base) to be yes
end

test "advisory handle metadata is detached from authoritative state"
    import data_lru_cache to C
    set cache to C.new_cache(2)
    set cache to C.put(cache, "a", 1)
    set cache to C.put(cache, "b", 2)
    expect C.get(cache, "a") to be 1
    // Handle metadata is an issuance snapshot; stats() reads live state.
    expect cache.hits to be 0
    expect C.stats(cache).hits to be 1
    set observed to cache
    set observed.hits to 999
    set observed.misses to 777
    set observed.evictions to 888
    set observed.has_eviction to yes
    set observed.last_evicted_key to "fake"
    set observed.last_evicted_value to "fake"
    set observed.last_key to "fake"
    set observed.last_value to "fake"
    set observed.last_hit to yes
    expect C.size(observed) to be 2
    expect C.stats(observed).hits to be 1
    expect C.stats(observed).misses to be 0
    expect C.stats(observed).evictions to be 0
    expect C.stats(observed).has_eviction to be no
    expect C.stats(observed).last_key to be "a"
    expect C.stats(observed).last_value to be 1
    expect C.stats(observed).last_hit to be yes
    expect C.get(observed, "b") to be 2
    expect C.stats(observed).hits to be 2
    expect C.keys(observed) to be ["a", "b"]
    set next to C.put(observed, "c", 3)
    expect next.hits to be 2
    expect next.misses to be 0
    expect next.last_key to be "c"
    expect next.last_value to be 3
    expect next.last_hit to be yes
    expect C.delete_cache(next) to be yes
end

test "forged oversized metadata fails fast and cannot affect cache state"
    import data_lru_cache to C
    set base to C.new_cache(2)
    set base to C.put(base, "keep", [1, 2])
    set huge to []
    set index to 0
    while index < 5000
        append("huge", index)
        set index to index + 1
    end
    set forged to base
    set forged.checksum to hash_sha256("forged-checksum")
    set forged.last_value to huge
    set forged.last_evicted_value to huge
    set caught to no
    try
        set ignored to C.get(forged, "keep")
    catch error of Runtime problem
        set caught to yes
        expect contains(to_text(problem.message), "data_lru_cache: invalid or forged cache handle") to be yes
    end
    expect caught to be yes
    expect C.peek(base, "keep") to be [1, 2]
    expect C.delete_cache(base) to be yes
end

test "stale handles reject put evict clear while get keeps identity with advisory metadata"
    import data_lru_cache to C
    set first to C.new_cache(3)
    set first to C.put(first, "a", 1)
    set after_put to C.put(first, "b", 2)
    set stale_put_caught to no
    try
        set ignored to C.size(first)
    catch error of Runtime problem
        set stale_put_caught to yes
        expect contains(to_text(problem.message), "data_lru_cache: invalid or forged cache handle") to be yes
    end
    expect stale_put_caught to be yes
    // get mutates live statistics/recency without changing authenticated
    // identity; handle metadata remains an unauthenticated issuance snapshot.
    expect C.get(after_put, "a") to be 1
    expect C.get(after_put, "b") to be 2
    expect after_put.hits to be 0
    expect C.stats(after_put).hits to be 2
    expect C.size(after_put) to be 2
    set after_evict to C.evict(after_put)
    set stale_evict_caught to no
    try
        set ignored to C.peek(after_put, "a")
    catch error of Runtime problem
        set stale_evict_caught to yes
        expect contains(to_text(problem.message), "data_lru_cache: invalid or forged cache handle") to be yes
    end
    expect stale_evict_caught to be yes
    set after_clear to C.clear(after_evict)
    set stale_clear_caught to no
    try
        set ignored to C.keys(after_evict)
    catch error of Runtime problem
        set stale_clear_caught to yes
        expect contains(to_text(problem.message), "data_lru_cache: invalid or forged cache handle") to be yes
    end
    expect stale_clear_caught to be yes
    expect C.size(after_clear) to be 0
    expect C.keys(after_clear) to be []
    set restored to C.put(after_clear, "z", 9)
    expect C.get(restored, "z") to be 9
    expect C.delete_cache(restored) to be yes
    set stale_delete_caught to no
    try
        set ignored to C.size(restored)
    catch error of Runtime problem
        set stale_delete_caught to yes
        expect contains(to_text(problem.message), "data_lru_cache: invalid or forged cache handle") to be yes
    end
    expect stale_delete_caught to be yes
end

test "failed operations preserve handles statistics and write atomicity"
    import data_lru_cache to C
    set cache to C.new_cache(2)
    set cache to C.put(cache, "keep", {value: [1, 2]})
    expect C.get(cache, "keep") to be {value: [1, 2]}
    set before to C.stats(cache)
    set huge_list to []
    set index to 0
    while index < 5000
        append("huge_list", index)
        set index to index + 1
    end
    set caught to no
    try
        set cache to C.put(cache, "keep", huge_list)
    catch error of Runtime problem
        set caught to yes
        expect contains(to_text(problem.message), "data_lru_cache: value exceeds 4096 nodes") to be yes
    end
    expect caught to be yes
    // Failed put must not bump the state epoch or evict existing entries.
    set after to C.stats(cache)
    expect after.size to be before.size
    expect after.hits to be before.hits
    expect after.misses to be before.misses
    expect after.evictions to be before.evictions
    expect after.last_key to be before.last_key
    expect after.last_value to be before.last_value
    expect after.last_hit to be before.last_hit
    expect C.size(cache) to be 1
    expect C.get(cache, "keep") to be {value: [1, 2]}
    set cache to C.put(cache, "next", 3)
    expect C.size(cache) to be 2
    expect C.peek(cache, "keep") to be {value: [1, 2]}
end

test "empty and unusual record keys round-trip through cloning"
    import data_lru_cache to C
    import collections to collections
    set cache to C.new_cache(2)
    set empty_record to collections.namedtuple([], [])
    set cache to C.put(cache, "empty", empty_record)
    set got_empty to C.peek(cache, "empty")
    expect is_record(got_empty) to be yes
    expect keys(got_empty) to be []
    set nested_empty to {empty: empty_record}
    set cache to C.put(cache, "nested-empty", nested_empty)
    set nested_got to C.peek(cache, "nested-empty").empty
    expect is_record(nested_got) to be yes
    expect keys(nested_got) to be []

    set names to ["", "a b", "a-b.c", "__proto__", "__class__", "constructor", "keys", "id", "é", "世界😀"]
    set values to [1, "space", yes, nothing, {nested: [2]}, no, "k", 3.5, "\u20ac", [4, 5]]
    set weird to collections.namedtuple(names, values)
    set cache to C.put(cache, "weird", weird)
    set got to C.get(cache, "weird")
    expect is_record(got) to be yes
    expect keys(got) to be names
    expect collections.field(got, "") to be 1
    expect collections.field(got, "a b") to be "space"
    expect collections.field(got, "a-b.c") to be yes
    expect collections.field(got, "__proto__") is nothing to be yes
    expect collections.field(got, "constructor") to be no
    expect collections.field(got, "keys") to be "k"
    expect collections.field(got, "é") to be "\u20ac"
    expect collections.field(got, "世界😀") to be [4, 5]
    // Returned nested records/lists are detached from the cached value.
    set nested_out to collections.field(got, "__class__")
    set nested_list to nested_out.nested
    append("nested_list", 99)
    set inner_nested to collections.field(C.peek(cache, "weird"), "__class__")
    expect inner_nested.nested to be [2]
    set list_out to collections.field(got, "世界😀")
    append("list_out", 6)
    expect collections.field(C.peek(cache, "weird"), "世界😀") to be [4, 5]
end

test "invalid UTF-8 and surrogate text fail closed in keys and values"
    import data_lru_cache to C
    import json to J
    set cache to C.new_cache(2)
    set cache to C.put(cache, "ok", "fine")
    set invalid_sequences to [[237, 160, 128], [237, 191, 191], [192, 175], [244, 144, 128, 128]]
    set handled to 0
    for each seq in invalid_sequences
        set materialized to nothing
        set host_rejected to no
        try
            set materialized to bytes.text(seq)
        catch error of Runtime problem
            set host_rejected to yes
        end
        if host_rejected then
            set handled to handled + 1
        else
            expect is_text(materialized) to be yes
            set key_caught to no
            try
                set cache to C.put(cache, materialized, "v")
            catch error of Runtime problem
                set key_caught to yes
                expect contains(to_text(problem.message), "data_lru_cache:") to be yes
            end
            expect key_caught to be yes
            set value_caught to no
            try
                set cache to C.put(cache, "bad-value", materialized)
            catch error of Runtime problem
                set value_caught to yes
                expect contains(to_text(problem.message), "could not be encoded as UTF-8") to be yes
            end
            expect value_caught to be yes
            set handled to handled + 1
        end
    end
    expect handled to be 4
    set surrogate_materialized to no
    set surrogate_text to nothing
    try
        set surrogate_text to J.parse("\"\\ud800\"")
        set surrogate_materialized to yes
    catch error of Runtime problem
        expect contains(to_text(problem.message), "unpaired surrogate") to be yes
    end
    if surrogate_materialized then
        set surrogate_caught to no
        try
            set cache to C.put(cache, surrogate_text, "v")
        catch error of Runtime problem
            set surrogate_caught to yes
            expect contains(to_text(problem.message), "could not be encoded as UTF-8") to be yes
        end
        expect surrogate_caught to be yes
    end
    expect C.size(cache) to be 1
    expect C.get(cache, "ok") to be "fine"
end

test "numeric key equivalence and extreme finite values are preserved"
    import data_lru_cache to C
    set cache to C.new_cache(12)
    set cache to C.put(cache, 1, "one")
    expect C.get(cache, 1.0) to be "one"
    expect C.get(cache, 1) to be "one"
    set cache to C.put(cache, 1.0, "updated")
    expect C.size(cache) to be 1
    expect C.get(cache, 1) to be "updated"
    set cache to C.put(cache, 1.5, "fractional")
    expect C.size(cache) to be 2
    expect C.get(cache, 1.5) to be "fractional"
    set extreme_large to 1e308
    set extreme_small to 5e-324
    set cache to C.put(cache, 9007199254740991, [extreme_large, 0 - extreme_large, extreme_small, 0 - extreme_small])
    set extreme_out to C.get(cache, 9007199254740991)
    expect extreme_out to be [extreme_large, 0 - extreme_large, extreme_small, 0 - extreme_small]
    expect C.peek(cache, 9007199254740991)[0] to be extreme_large
    set cache to C.put(cache, 0 - 9007199254740991, "low")
    expect C.get(cache, 0 - 9007199254740991) to be "low"
end

test "global byte budget rejects exhaustion atomically and frees on delete"
    import data_lru_cache to C
    set cache to C.new_cache(64)
    set big to "a"
    repeat 16 times
        set big to big + big
    end
    expect length(big) to be 65536
    set index to 0
    set caught to no
    set message to ""
    while index < 64 and caught is no
        try
            set cache to C.put(cache, "k" + to_text(index), big)
        catch error of Runtime problem
            set caught to yes
            set message to to_text(problem.message)
        end
        set index to index + 1
    end
    expect caught to be yes
    expect contains(message, "data_lru_cache: global byte budget exceeded (max 2097152)") to be yes
    expect C.size(cache) to be 31
    expect C.stats(cache).size to be 31
    expect C.get(cache, "k0") to be big
    expect C.delete_cache(cache) to be yes
    // A rejected global-budget put leaves the handle and registry intact.
    set computed to C.new_cache(1)
    set computed to C.put(computed, "x", 1)
    expect C.delete_cache(computed) to be yes
end

test "global entry budget rejects exhaustion across caches and recovers"
    import data_lru_cache to C
    set first to C.new_cache(2048)
    set index to 0
    while index < 1024
        set first to C.put(first, index, 1)
        set index to index + 1
    end
    expect C.size(first) to be 1024
    set second to C.new_cache(1)
    set caught to no
    try
        set second to C.put(second, "overflow", 7)
    catch error of Runtime problem
        set caught to yes
        expect contains(to_text(problem.message), "data_lru_cache: global entry budget exceeded (max 1024)") to be yes
    end
    expect caught to be yes
    expect C.size(second) to be 0
    expect C.contains_key(second, "overflow") to be no
    expect C.delete_cache(first) to be yes
    set second to C.put(second, "overflow", 7)
    expect C.get(second, "overflow") to be 7
    expect C.delete_cache(second) to be yes
end

test "capability tokens are CSPRNG-derived per-cache secrets with keyed HMAC"
    import data_lru_cache to C
    set first to C.new_cache(2)
    set second to C.new_cache(2)
    expect is_text(first.checksum) to be yes
    expect length(first.checksum) to be 64
    expect length(second.checksum) to be 64
    expect first.id is not second.id to be yes
    expect first.checksum is not second.checksum to be yes
    // Per-cache capability material is never exposed through handles or stats.
    expect contains(keys(first), "token") to be no
    expect contains(keys(first), "secret") to be no
    expect contains(keys(C.stats(first)), "token") to be no
    expect contains(keys(C.stats(first)), "checksum") to be no
    expect contains(keys(C.stats(first)), "entries") to be no
    // Guesses derived from public fields (including the current v4 format and
    // the historical v2 format) must not authenticate.
    set forged_v2 to first
    set forged_v2.checksum to hash_sha256("lru-cache-v2|id=" + to_text(first.id) + "|capacity=" + to_text(first.capacity) + "|epoch=0")
    set caught to no
    try
        set ignored to C.size(forged_v2)
    catch error of Runtime problem
        set caught to yes
        expect contains(to_text(problem.message), "data_lru_cache: invalid or forged cache handle") to be yes
    end
    expect caught to be yes
    set forged_v4 to first
    set forged_v4.checksum to hash_sha256("lru-cache-v4|id=" + to_text(first.id) + "|capacity=" + to_text(first.capacity) + "|epoch=0")
    set caught to no
    try
        set ignored to C.size(forged_v4)
    catch error of Runtime problem
        set caught to yes
        expect contains(to_text(problem.message), "data_lru_cache: invalid or forged cache handle") to be yes
    end
    expect caught to be yes
    // A single-character tamper of an authentic v4 checksum is rejected.
    set first_char to text.slice(first.checksum, 0, 1)
    set replacement_char to "0"
    if first_char is "0" then
        set replacement_char to "1"
    end
    set tampered_v4 to first
    set tampered_v4.checksum to replacement_char + text.slice(first.checksum, 1, 63)
    expect tampered_v4.checksum is not first.checksum to be yes
    set caught to no
    try
        set ignored to C.size(tampered_v4)
    catch error of Runtime problem
        set caught to yes
        expect contains(to_text(problem.message), "data_lru_cache: invalid or forged cache handle") to be yes
    end
    expect caught to be yes
    // Tampering immutable capability identity is rejected as well.
    set tampered_capacity to first
    set tampered_capacity.capacity to first.capacity + 1
    set caught to no
    try
        set ignored to C.size(tampered_capacity)
    catch error of Runtime problem
        set caught to yes
        expect contains(to_text(problem.message), "data_lru_cache: invalid or forged cache handle") to be yes
    end
    expect caught to be yes
    // Delete and recreate does not reuse capability identity or checksums.
    set first_checksum to first.checksum
    expect C.delete_cache(first) to be yes
    set third to C.new_cache(2)
    expect third.id is not first.id to be yes
    expect third.checksum is not first_checksum to be yes
    expect C.delete_cache(second) to be yes
    expect C.delete_cache(third) to be yes
end

test "HMAC-SHA256 matches RFC 4231 vectors and normalizes long keys"
    import data_lru_cache to C
    set key_b to ""
    set index to 0
    while index < 20
        set key_b to key_b + bytes.text([11])
        set index to index + 1
    end
    expect C.hmac_sha256(key_b, "Hi There") to be "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7"
    expect C.hmac_sha256("Jefe", "what do ya want for nothing?") to be "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"
    set key_c to ""
    set index to 0
    while index < 20
        set key_c to key_c + bytes.text([12])
        set index to index + 1
    end
    expect C.hmac_sha256(key_c, "Test With Truncation") to be "a3b6167473100ee06e0c796c2955552bfa6f7c0a6a8aef8b93f860aab0cd20c5"
    set long_key to "a"
    repeat 7 times
        set long_key to long_key + long_key
    end
    expect length(long_key) to be 128
    set long_key to text.slice(long_key, 0, 131 - 3) + "aaa"
    expect length(long_key) to be 131
    expect C.hmac_sha256(long_key, "long-key-normalization") to be "592831810c6831d5a052544758c432ee4df457c542b691d1dcf46b9cb07bb454"
end

test "statistics counters advance monotonically and stale handles fail closed without state corruption"
    import data_lru_cache to C
    set cache to C.new_cache(2)
    set cache to C.put(cache, "a", 1)
    expect C.get(cache, "a") to be 1
    expect C.get(cache, "missing") is nothing to be yes
    set summary to C.stats(cache)
    expect summary.hits to be 1
    expect summary.misses to be 1
    expect summary.evictions to be 0
    expect summary.last_hit to be no
    set cache to C.put(cache, "b", 2)
    set cache to C.put(cache, "c", 3)
    set summary to C.stats(cache)
    expect summary.evictions to be 1
    expect summary.hits to be 1
    expect summary.misses to be 1
    expect summary.last_evicted_key to be "a"
    // A stale handle from before the mutating commits is rejected without
    // changing live statistics, entries, or the active handle.
    set stale to cache
    set live to C.put(cache, "d", 4)
    set before to C.stats(live)
    set caught to no
    try
        set ignored to C.put(stale, "bad", 99)
    catch error of Runtime problem
        set caught to yes
        expect contains(to_text(problem.message), "data_lru_cache: invalid or forged cache handle") to be yes
    end
    expect caught to be yes
    set after to C.stats(live)
    expect after.size to be before.size
    expect after.hits to be before.hits
    expect after.misses to be before.misses
    expect after.evictions to be before.evictions
    expect after.last_key to be before.last_key
    expect after.last_value to be before.last_value
    expect C.contains_key(live, "bad") to be no
    // Counter fields on untrusted handles larger than the safe counter bound
    // are rejected before they can influence state.
    set forged to live
    set forged.hits to 9007199254730001
    set caught to no
    try
        set ignored to C.size(forged)
    catch error of Runtime problem
        set caught to yes
        expect contains(to_text(problem.message), "data_lru_cache: invalid or forged cache handle") to be yes
    end
    expect caught to be yes
    set forged to live
    set forged.misses to 9007199254730001
    set caught to no
    try
        set ignored to C.size(forged)
    catch error of Runtime problem
        set caught to yes
        expect contains(to_text(problem.message), "data_lru_cache: invalid or forged cache handle") to be yes
    end
    expect caught to be yes
    set forged to live
    set forged.evictions to 9007199254730001
    set caught to no
    try
        set ignored to C.size(forged)
    catch error of Runtime problem
        set caught to yes
        expect contains(to_text(problem.message), "data_lru_cache: invalid or forged cache handle") to be yes
    end
    expect caught to be yes
    expect C.delete_cache(live) to be yes
end

test "structural memory amplification is charged against the global budget"
    import data_lru_cache to C
    set cache to C.new_cache(256)
    set wide to []
    set index to 0
    while index < 2000
        append("wide", index)
        set index to index + 1
    end
    set caught to no
    set message to ""
    set index to 0
    while index < 80 and caught is no
        try
            set cache to C.put(cache, "k" + to_text(index), wide)
        catch error of Runtime problem
            set caught to yes
            set message to to_text(problem.message)
        end
        set index to index + 1
    end
    expect caught to be yes
    expect contains(message, "data_lru_cache: global byte budget exceeded (max 2097152)") to be yes
    expect C.size(cache) > 0 to be yes
    expect C.size(cache) < 80 to be yes
    expect length(C.peek(cache, "k0")) to be 2000
    expect C.delete_cache(cache) to be yes
end

test "retained observation metadata is charged once near the global byte budget"
    import data_lru_cache to C
    set cache to C.new_cache(64)
    set big to "a"
    repeat 16 times
        set big to big + big
    end
    expect length(big) to be 65536
    set index to 0
    while index < 31
        set cache to C.put(cache, "k" + to_text(index), big)
        set index to index + 1
    end
    set long_key to "L"
    repeat 10 times
        set long_key to long_key + long_key
    end
    expect length(long_key) to be 1024
    set long_value to "v"
    repeat 15 times
        set long_value to long_value + long_value
    end
    expect length(long_value) to be 32768
    set cache to C.put(cache, long_key, long_value)
    set small_key to "q"
    set index to 0
    while index < 299
        set small_key to small_key + "q"
        set index to index + 1
    end
    expect length(small_key) to be 300
    set small_value to "z"
    repeat 14 times
        set small_value to small_value + small_value
    end
    set chunk to "y"
    repeat 13 times
        set chunk to chunk + chunk
    end
    set small_value to small_value + chunk
    set chunk to "x"
    repeat 12 times
        set chunk to chunk + chunk
    end
    set small_value to small_value + chunk
    set chunk to "w"
    repeat 8 times
        set chunk to chunk + chunk
    end
    set small_value to small_value + chunk
    set chunk to "u"
    repeat 6 times
        set chunk to chunk + chunk
    end
    set small_value to small_value + chunk
    set chunk to "t"
    repeat 4 times
        set chunk to chunk + chunk
    end
    set small_value to small_value + chunk
    set chunk to "r"
    repeat 3 times
        set chunk to chunk + chunk
    end
    set small_value to small_value + chunk
    expect length(small_value) to be 29016
    set cache to C.put(cache, small_key, small_value)
    // The cache is within 1027 bytes of the global cap. Hits and misses on
    // live entries must not bill their last_key/last_value metadata a second
    // time and spuriously fail.
    expect C.get(cache, long_key) to be long_value
    expect C.get(cache, "k0") to be big
    expect C.get(cache, "absent") is nothing to be yes
    expect C.get(cache, long_key) to be long_value
    expect C.delete_cache(cache) to be yes
end

test "record keys with quotes controls and escapes round-trip through cloning"
    import data_lru_cache to C
    import collections to collections
    set cache to C.new_cache(2)
    set names to ["", "a\"b", "a\\b", "line\nbreak", "tab\there", "é", "世界😀", "__proto__", "a-b.c"]
    set values to [1, "quote", "slash", "newline", nothing, yes, no, [2, 3], {nested: 4}]
    set weird to collections.namedtuple(names, values)
    set cache to C.put(cache, "weird", weird)
    set got to C.get(cache, "weird")
    expect is_record(got) to be yes
    expect keys(got) to be names
    expect collections.field(got, "a\"b") to be "quote"
    expect collections.field(got, "a\\b") to be "slash"
    expect collections.field(got, "line\nbreak") to be "newline"
    expect collections.field(got, "tab\there") is nothing to be yes
    expect collections.field(got, "世界😀") to be no
    expect C.delete_cache(cache) to be yes
end
