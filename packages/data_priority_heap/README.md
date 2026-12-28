# data_priority_heap

Pure Redblue implementation of:
- **Indexed d-ary Priority Heap** (min or max, configurable arity `d >= 2`) with `push`, `pop`, `peek`, `decrease_key`, `increase_key`, `update_priority`, `delete_by_id`, `contains_id`, `get_by_id`, Floyd O(n) `heapify`, `merge`, `to_sorted_list`, `top_k`, `k_way_merge`, and `validate`.
- **Double-Ended Min-Max Heap** supporting O(1) `minmax_peek_min` / `minmax_peek_max` and O(log n) `minmax_push` / `minmax_pop_min` / `minmax_pop_max`.
