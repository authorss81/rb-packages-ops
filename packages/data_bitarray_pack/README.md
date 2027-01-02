# data_bitarray_pack

Fixed/variable-width bitset, packed bit-stream, and RLE/Roaring-lite operations in pure Redblue.

## Features

- **Bitset**: `create_bitset`, `from_bytes`, `to_bytes`, `from_bit_string`, `to_bit_string`, `get_bit`, `set_bit`, `clear_bit`, `flip_bit`, `set_range`.
- **Bitwise & Set Ops**: `bit_and`, `bit_or`, `bit_xor`, `bit_not`, `shift_left`, `shift_right`, `is_subset`, `intersects`.
- **Succinct Queries**: `popcount`, `popcount_range`, `rank1`, `rank0`, `select1`, `select0`, `first_set`, `next_set`, `to_indices`, `from_indices`.
- **Packed Bit-Stream**: `create_writer`, `write_bits`, `write_bool`, `flush_writer`, `create_reader`, `read_bits`, `read_signed_bits`, `align_byte`, `bits_remaining`.
- **RLE & Roaring-lite**: `rle_encode`, `rle_decode`, `roaring_lite_encode`, `roaring_lite_contains`, `roaring_lite_union`, `roaring_lite_stats`.
