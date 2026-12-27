#!/usr/bin/env bash
# CI drift guard for crypto_aes_gcm: one canonical source artifact, all
# package and root load paths are symlinks to it, and all resolve identically.
set -euo pipefail

repo_root="${1:-.}"
canonical_rel="packages/crypto_aes_gcm/src/crypto_aes_gcm.rbl"
canonical="$repo_root/$canonical_rel"

[ -f "$canonical" ] || { echo "missing canonical artifact: $canonical" >&2; exit 1; }
[ ! -L "$canonical" ] || { echo "canonical artifact must be a regular file: $canonical" >&2; exit 1; }

canonical_real="$(readlink -f "$canonical")"
aliases=(
    "packages/crypto_aes_gcm/src/crypto_aes_gcm.rb"
    "packages/crypto_aes_gcm/modules/crypto_aes_gcm.rb"
    "packages/crypto_aes_gcm/modules/crypto_aes_gcm.rbl"
    "modules/crypto_aes_gcm.rb"
)

for alias_rel in "${aliases[@]}"; do
    alias_path="$repo_root/$alias_rel"
    [ -L "$alias_path" ] || { echo "alias is not a symlink: $alias_rel" >&2; exit 1; }
    alias_real="$(readlink -f "$alias_path")"
    [ "$alias_real" = "$canonical_real" ] || {
        echo "symlink target drift: $alias_rel -> $alias_real (expected $canonical_real)" >&2
        exit 1
    }
    cmp -s "$canonical" "$alias_path" || {
        echo "content drift: $alias_rel differs from $canonical_rel" >&2
        exit 1
    }
done

# Also reject accidentally reintroduced regular-file copies under the package.
while IFS= read -r found; do
    rel="${found#"$repo_root"/}"
    [ "$rel" = "$canonical_rel" ] && continue
    if [ ! -L "$found" ]; then
        echo "duplicate regular source artifact: $rel" >&2
        exit 1
    fi
done < <(find "$repo_root/packages/crypto_aes_gcm" -maxdepth 2 -type f -o -type l | grep -E 'crypto_aes_gcm\.(rb|rbl)$' | sort)

# Keep file encoding discipline: no UTF-8 BOM and no CRLF in the canonical file.
if head -c 3 "$canonical" | od -An -tx1 | tr -d ' \n' | grep -qi '^efbbbf'; then
    echo "UTF-8 BOM detected in $canonical_rel" >&2
    exit 1
fi
if grep -q $'\r' "$canonical"; then
    echo "CRLF line ending detected in $canonical_rel" >&2
    exit 1
fi

echo "crypto_aes_gcm artifact drift check passed"
