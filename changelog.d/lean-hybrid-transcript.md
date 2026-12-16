### Formal（Lean 锚点：后量子混合握手 transcript 结构）

- 新增 `lean/TritFormal/HybridTranscript.lean`（零 Mathlib，`TritFormal.lean` 引入）：
  对 `crates/trit-immune/src/tls/provider.rs` 的 `X25519MLKEM768` 首选组与
  `tls/tests.rs` 的 `handshake_negotiates_hybrid_group` 做模型层结构证明。
- 协商：`select offered enabled` 按客户端顺序取第一个服务端启用的组；
  `hybrid_selected_when_offered_first` 证混合组排第一且启用时必选它，
  `classical_first_chooses_classical` 证顺序反了就会选经典组，
  `conformant_not_downgrade` 证守规选择不会降级到纯经典组，
  `hybrid_supported_fallback` 证不支持混合组时按顺序回落。
- 组合秘密：`frame` 带标签与长度前缀，`combine_inj` / `combine_eq_iff` 证合并 IKM
  是单射，`combine_ne_of_pq_ne` / `combine_ne_of_classical_ne` 证任一分量变化都会
  改变合并结果。
- transcript：`transcript_inj` / `transcript_binds_offer` 证两端字段可还原，
  `respond_hybrid_when_first` / `transcript_binds_selection` 证守规应答的
  `ServerHello.selected` 只能是混合组，`transcript_ne_of_server_diff` /
  `transcript_ne_of_client_share_diff` 证字段被改则 transcript 必不同。
- 边界：模型层结构性质；不建模 ML-KEM / X25519 算法、HKDF / SHA-256 的抗碰撞与
  保密性、证书签名与 Finished MAC；`rustls` 实现不在模型内，不是 Rust 精化证明。
