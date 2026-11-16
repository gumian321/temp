Combat math kernels / Godot 4.6.3, Windows x86_64, standard precision

Rebuild with the cached toolchain:
  python tools/build_combat_math.py

The bridge checks the exact engine version, architecture and Vector2 precision.
Unsupported builds retain the complete GDScript path. The native binary lives
beside the executable under native_runtime/combat_math, independent of cwd.
The existing Godot API JSON/header and Zig caches are reused; no downloads.

compute(operation, input) returns [] to request the original implementation.
1: exact 7-segment trail centres/normals/colors, including time/length clipping.
2: the same 15-point spring/constraint substep, float32 vectors/float64 scalars.
3: complete bone palette upload; experimental, disabled in production defaults.
4: exact flight RGBAF payload updates in one Image copy-on-write transaction.
5: exact stamp vertices/UVs/tints in one Image copy-on-write transaction.
6: complete 15-bone body pose, including impact/push/pull/death; optional direct
   Node2D setters preserve float32 rounding between original += assignments.
7: live target filtering/ranking. Stable source-index ties, shield preference,
   original wall-query order and original RNG policy remain in combat.gd.
8: exact contact surface projection using the engine's Geometry2D methods.

No clock, spawn rate, entity cap, bullet/effect budget or animation frequency is
reduced. No RNG is consumed here. Strict FP is required, FMA contraction is off.
Image input is validated and staged before committing, so malformed payloads
cannot partially update the texture before the GDScript fallback executes.

Relevant checks:
  combat_math_equivalence, native_body_pose, native_target_rank,
  rig_construction_cache, native_rig_lifecycle, direct_rig_palette,
  performance_frame_parity (requires its two frozen native screenshot pairs).
Formal evidence: docs/test-evidence/performance-20261107/.
