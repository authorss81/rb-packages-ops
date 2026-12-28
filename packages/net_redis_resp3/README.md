# net_redis_resp3

Pure-Redblue Redis RESP2 & RESP3 wire protocol encoder and streaming decoder:
- Full RESP2 support: Simple String (`+`), Error (`-`), Integer (`:`), Bulk String (`$`, `$-1`), Array (`*`, `*-1`)
- Full RESP3 support: Null (`_`), Boolean (`#t`/`#f`), Double (`,`), Big Number (`(`), Bulk Error (`!`), Verbatim String (`=`), Map (`%`), Set (`~`), Attribute (`|`), Push (`>`)
- Iterative stack-based decoder supporting arbitrary nesting depth and partial/streaming buffers (`decode_one`, `decode_all`)
- Inline command parser, pipeline encoder, and `HELLO 3` / `GET` / `SET` / `HSET` command helpers
