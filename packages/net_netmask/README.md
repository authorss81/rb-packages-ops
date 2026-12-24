# net_netmask

Pure Redblue IPv4 netmask, wildcard mask, and CIDR prefix conversion.

## Install

Import the package by name:

```redblue
import net_netmask to N
```

## API

| Function | Description |
| --- | --- |
| `netmask_to_cidr(mask)` | Convert a dotted netmask such as `"255.255.255.0"` to a prefix length. |
| `cidr_to_netmask(prefix)` | Convert a prefix length from 0 through 32 to a dotted netmask. |
| `wildcard_to_netmask(wildcard)` | Invert a contiguous wildcard mask such as `"0.0.0.255"`. |
| `netmask_to_wildcard(mask)` | Invert a contiguous netmask to a wildcard mask. |
| `is_valid_netmask(mask)` | Return `yes` only for a canonical, contiguous netmask. |
| `cidr_host_count(prefix)` | Count usable host addresses (`/31` = 2, `/32` = 1). |

## Examples

```redblue
import net_netmask to N

expect N.netmask_to_cidr("255.255.255.0") to be 24
expect N.cidr_to_netmask(24) to be "255.255.255.0"
expect N.cidr_to_netmask(0) to be "0.0.0.0"
expect N.cidr_to_netmask(32) to be "255.255.255.255"
expect N.wildcard_to_netmask("0.0.0.255") to be "255.255.255.0"
expect N.netmask_to_wildcard("255.255.255.0") to be "0.0.0.255"
expect N.is_valid_netmask("255.255.255.0") to be yes
expect N.cidr_host_count(24) to be 254
```

Masks must use canonical dotted decimal and form one contiguous run of one
bits followed by zero bits. Non-contiguous masks such as `"255.0.255.0"`,
out-of-range octets, signs, whitespace, leading zeros, and prefixes outside
0 through 32 raise descriptive runtime errors.
