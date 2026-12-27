# net_cidr_ops

Concept: `net_net_cidr_ops`

Pure-Redblue IPv4/IPv6 CIDR operations. The unified facade reuses the existing
pure-Redblue `net_ipv4_cidr` and `net_ipv6_cidr` parsers and adds combined
normalization, containment, overlap detection, strict host-bit rejection, and
overflow-safe host counts.

No missing compiler or standard-library features were encountered. No
`[BLOCKED_BY_CORE]` items.
