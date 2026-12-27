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
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "new_cache refuses a negative capacity"
    import data_lru_cache to C
    set caught to no
    try
        set cache to C.new_cache(-4)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "new_cache refuses a fractional capacity"
    import data_lru_cache to C
    set caught to no
    try
        set cache to C.new_cache(2.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "new_cache refuses a capacity that is not a number"
    import data_lru_cache to C
    set caught to no
    try
        set cache to C.new_cache("many")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "a failed capacity check leaves no cache registered"
    import data_lru_cache to C
    set caught to no
    try
        set cache to C.new_cache(0)
    catch problem
        set caught to yes
    end
    set good to C.new_cache(1)
    set good to C.put(good, "a", 1)
    expect caught to be yes
    expect C.size(good) to be 1
end
