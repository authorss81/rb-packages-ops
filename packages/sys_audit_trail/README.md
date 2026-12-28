# sys_audit_trail

Pure-Redblue tamper-evident hash-chained audit log.

## Features

- SHA-256 hash chaining from a genesis hash (`prev_hash` + canonical entry payload)
- Full chain integrity verification (`verify_chain`) pinpointing the first tampered sequence number
- Binary SHA-256 Merkle tree root (`merkle_root`), inclusion proof generation (`merkle_proof`), and verification
- Multi-criteria query (`actor`, `action`, `resource`, `since_ms`, `until_ms`)
- Non-destructive metadata redaction (`redact_export`) and JSONL serialization (`export_jsonl`)
