module data_lru_cache
    set _lru_stores to []
    set _lru_next_id to 1
    to _lru_valid_capacity(capacity)
        if not is_number(capacity) then
            give back no
        end
        if capacity < 1 then
            give back no
        end
        if capacity % 1 is not 0 then
            give back no
        end
        give back yes
    end
    to _lru_find(cache)
        for each item in _lru_stores
            if item.id is cache.id then
                give back item
            end
        end
        give back cache
    end
    to _lru_save(cache)
        set replaced to no
        set kept to []
        for each item in _lru_stores
            if item.id is cache.id then
                set kept to push(kept, cache)
                set replaced to yes
            else
                set kept to push(kept, item)
            end
        end
        if replaced is no then
            set kept to push(kept, cache)
        end
        set _lru_stores to kept
        give back cache
    end
    to _lru_index(entries, key)
        set position to 0
        for each entry in entries
            if entry.key is key then
                give back position
            end
            set position to position + 1
        end
        give back -1
    end
    to _lru_without(entries, index)
        set kept to []
        set position to 0
        for each entry in entries
            if position is not index then
                set kept to push(kept, entry)
            end
            set position to position + 1
        end
        give back kept
    end
    to _lru_evict_one(cache)
        if length(cache.entries) is 0 then
            give back cache
        end
        set victim to cache.entries[0]
        set cache.entries to _lru_without(cache.entries, 0)
        set cache.evictions to cache.evictions + 1
        set cache.last_evicted_key to victim.key
        set cache.last_evicted_value to victim.value
        set cache.has_eviction to yes
        give back _lru_save(cache)
    end
    to new_cache(capacity)
        if not _lru_valid_capacity(capacity) then
            assert(no, yes)
        end
        set cache to {id: _lru_next_id, capacity: capacity, entries: [], hits: 0, misses: 0, evictions: 0, has_eviction: no, last_evicted_key: nothing, last_evicted_value: nothing, last_key: nothing, last_value: nothing, last_hit: no}
        set _lru_next_id to _lru_next_id + 1
        set _lru_stores to push(_lru_stores, cache)
        give back cache
    end
    to get(cache, key)
        set current to _lru_find(cache)
        set position to _lru_index(current.entries, key)
        if position is -1 then
            set current.misses to current.misses + 1
            set current.last_key to key
            set current.last_value to nothing
            set current.last_hit to no
            _lru_save(current)
            give back nothing
        end
        set entry to current.entries[position]
        set current.entries to _lru_without(current.entries, position)
        set current.entries to push(current.entries, entry)
        set current.hits to current.hits + 1
        set current.last_key to key
        set current.last_value to entry.value
        set current.last_hit to yes
        _lru_save(current)
        give back entry.value
    end
    to put(cache, key, value)
        set current to _lru_find(cache)
        set position to _lru_index(current.entries, key)
        if position is not -1 then
            set current.entries to _lru_without(current.entries, position)
        end
        set current.entries to push(current.entries, {key: key, value: value})
        set current.last_key to key
        set current.last_value to value
        while length(current.entries) > current.capacity
            set current to _lru_evict_one(current)
        end
        give back _lru_save(current)
    end
    to evict(cache)
        set current to _lru_find(cache)
        give back _lru_evict_one(current)
    end
    to size(cache)
        give back length(_lru_find(cache).entries)
    end
    to peek(cache, key)
        set current to _lru_find(cache)
        set position to _lru_index(current.entries, key)
        if position is -1 then
            give back nothing
        end
        give back current.entries[position].value
    end
    to contains_key(cache, key)
        give back _lru_index(_lru_find(cache).entries, key) is not -1
    end
    to keys(cache)
        set names to []
        for each entry in _lru_find(cache).entries
            set names to push(names, entry.key)
        end
        give back names
    end
    to clear(cache)
        set current to _lru_find(cache)
        set current.entries to []
        set current.has_eviction to no
        set current.last_evicted_key to nothing
        set current.last_evicted_value to nothing
        give back _lru_save(current)
    end
    to stats(cache)
        give back _lru_find(cache)
    end
    to capacity(cache)
        give back _lru_find(cache).capacity
    end
    export all
end
