# math_quat_3d

3D Quaternion and Vec3 rotation library written in pure Redblue.

## Features

- `vec3` operations: `vec3`, `vec_add`, `vec_sub`, `vec_scale`, `vec_dot`, `vec_cross`, `vec_len`, `vec_norm`, `vec_lerp`
- `quat` operations: `quat`, `quat_identity`, `quat_norm`, `quat_conj`, `quat_inv`, `quat_mul`, `quat_dot`, `quat_angle_between`
- Interpolation: `slerp(q1, q2, t)` (with shortest-path hemisphere flip) and `nlerp(q1, q2, t)`
- Conversions: `from_axis_angle`, `to_axis_angle`, `from_euler` / `to_euler` (ZYX intrinsic), `to_mat3` / `from_mat3`
- Vector & matrix transforms: `rotate_vec3(q, v)`, `mat3_mul_vec3(m, v)`, `mat3_mul(a, b)`
