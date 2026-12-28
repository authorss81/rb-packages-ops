# data_kmp_search

Pure Redblue exact string-matching suite featuring:
- **Knuth-Morris-Pratt (KMP)**: `kmp_prefix_table`, `kmp_automaton`, `kmp_search`, `kmp_search_non_overlapping`, `kmp_first`, `kmp_count`, `kmp_replace`, `kmp_period`
- **Z-Algorithm**: `z_array`, `z_search`, `z_longest_palindromic_prefix`
- **Boyer-Moore-Horspool (BMH)**: `bmh_bad_char_table`, `bmh_search`, `bmh_search_non_overlapping`, `bmh_first`
- **Streaming KMP Matcher**: `stream_create`, `stream_feed`, `stream_reset`, `stream_stats`
