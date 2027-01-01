# ai_edit_rerank

Hybrid RAG reranker written in pure Redblue.

## Features

- Reciprocal Rank Fusion (`rrf_fuse`) across arbitrary numbers of ranked retrieval lists
- Score normalization (`normalize_minmax`, `normalize_zscore`, `normalize_softmax`) and weighted linear fusion (`linear_fuse`)
- Maximal Marginal Relevance (`mmr_rerank`) for relevance-vs-diversity trade-off using embedding cosine similarity or text Jaccard similarity
- Exact and near-duplicate document deduplication (`dedup_candidates`)
- End-to-end `hybrid_rerank` pipeline and retrieval evaluation (`mrr`, `ndcg_at_k`)
