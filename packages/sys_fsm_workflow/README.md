# sys_fsm_workflow

Pure-Redblue hierarchical and guarded Finite State Machine (FSM) and workflow engine.

## Features

- Hierarchical superstates with automatic `initial_child` descent and Lowest Common Ancestor (LCA) exit/entry ordering
- Entry (`on_enter`) and exit (`on_exit`) lifecycle hooks recorded in deterministic execution order
- Declarative transition guards (`eq`, `neq`, `gt`, `gte`, `lt`, `lte`, `has_key`, `truthy`, `and`, `or`, `not`)
- Context mutation actions (`set_fields`, `inc_fields`, `append_log`) and event payload merging
- Full transition history log, snapshot/restore, structural validation, and Graphviz DOT export
