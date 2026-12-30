### Formal（Lean 锚点：trit-immune PSK 轮换窗口状态机）

- 新增 `lean/TritFormal/KeyRotation.lean`（零 Mathlib，`TritFormal.lean` 引入，
  lean 证明域内自动触发 lean job）：把 `crates/trit-immune/src/sync/keys.rs` 的
  `KeyRing`（主钥签、退役钥只验不签）与 `tests/rotation_tcp.rs` 的三段轮换做成
  模型层状态机——`Ring = { sign, accept }`、`Verify r k := k ∈ r.accept`、
  `Talks a b` 是双向互通；四阶段 `s0 a = new(a)` → `s1 a b = new(a).retire(b)`
  → `s2 a b = new(b).retire(a)` → `s3 b = new(b)`。
- 语义与真值表：`verify_s0..s3` 给出四阶段各自认哪些钥，`closed_rejects_old`
  关窗后旧钥必被拒；`talks_s0_s1` / `talks_s1_s2` / `talks_s2_s3` 证相邻阶段
  （含轮换中段一端旧钥签、一端新钥签）互通；`not_talks_s0_s2` /
  `not_talks_s1_s3` / `not_talks_s0_s3` 给出跳步必断的反例；
  `talks_stage_iff` 合并成「阶段差 ≤ 1 ⇔ 互通」。
- 状态机安全：`Step` 只许每端一次进一格、且进前对端阶段 ≥ 自己（栅栏）。
  `reach_invariant` 证任意交错维持阶段差 ≤ 1，`reach_talks` 是窗口安全主定理
  （任意时刻两端互通）；`reach_progress` 证不死锁，`reach_final` 给 `(0,0)` 到
  `(3,3)` 的完整走法。
- 边界：模型层证明；MAC / HMAC 与 `key_id` 哈希性质、多把退役钥、并发多轮轮换、
  环文件解析与无 KEYID 老帧试钥不建模；不声称为 Rust 实现级 refinement。
