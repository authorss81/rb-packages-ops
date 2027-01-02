# crypto_x25519 core blocker ledger

Status: [BLOCKED_BY_CORE]
Package: crypto_x25519
Phase: pkg-fix-339

## Blocked capability

`audited_platform_native_constant_time_x25519_backend_with_secret_zeroization`

This package cannot ship a production-ready X25519 implementation in pure Redblue.

## Why blocked by core/runtime

- constant_time_integer_and_bit_operations_without_interpreter_timing: Redblue interpreter arithmetic/control flow has no verified constant-time execution contract.
- native_audited_platform_x25519_backend: no audited platform-native constant-time X25519 backend is bound/available to this pure-VM package.
- mutable_or_locked_secret_buffers_for_zeroization: pure Redblue values are immutable and cannot be reliably wiped/zeroized in place.

## Production gate disposition

- Production entry points (`x25519_production_*`) are a permanent fail-closed stub.
- `_x_is_valid_constant_time_capability()` always returns `no` in this build because no native constant-time backend is bound.
- The production gate validates/accepts no capability and ignores scalar/seed/peer inputs entirely before failing closed.
- There is zero end-to-end production behavior to test; only fail-closed gate rejection is testable.
- Unprefixed legacy `x25519_*` names remain callable only as non-production reference/diagnostic compatibility aliases and are explicitly blocked production paths.

## Required to unblock

Provide an audited platform-native constant-time X25519 backend with secret zeroization and a verifiable capability attestation path, then replace the permanent fail-closed stub with a real gated implementation.
