# data_graph_topo

Pure Redblue directed & weighted graph library featuring:
- Kahn's topological sort (`toposort_kahn`)
- Iterative Tarjan's Strongly Connected Components (`tarjan_scc`) & `condensation_dag`
- Heap-accelerated Dijkstra shortest paths (`dijkstra`) & `reconstruct_path`
- Bellman-Ford shortest paths with negative-cycle extraction (`bellman_ford`)
- DAG longest path (`dag_longest_path`, `dag_longest_path_from`)
- Iterative `bfs`, `dfs_iterative`, `has_cycle`, `in_degrees`, `out_degrees`
