# data_rabin_karp

Pure Redblue dual-hash rolling Rabin-Karp engine featuring:
- Single & multi-pattern Rabin-Karp exact matching (`search_single`, `search_multi`, `contains_any`, `count_multi`)
- Content-Defined Chunking (CDC) Rabin fingerprinter (`cdc_chunk`, `cdc_dedup_stats`)
- K-gram fingerprinting, Moss Winnowing (`winnow_fingerprints`), Jaccard & containment similarity (`jaccard_similarity`), and `overlap_spans`
