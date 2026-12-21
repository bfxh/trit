/-
trit-formal / HybridTranscript.lean

**后量子混合握手的 transcript 结构（模型层）**：对应 `crates/trit-immune/src/tls/`
里的两条断言 —— `provider_offers_ml_kem_first`（`provider.rs` 的 `kx_groups` 把
`X25519MLKEM768` 排第一）与 `handshake_negotiates_hybrid_group`（真握手协商到
混合组），以及 TLS 1.3 混合密钥交换的组合结构（RFC 8446 §4.2.8 / draft-ietf-tls-
hybrid-design 的 `concat(X25519, ML-KEM-768)` 共享秘密与 transcript 覆盖的字段）。

模型
----
- `Group`：密钥交换组（`hybrid` = X25519MLKEM768、`classical`、`pq`）。
- `select offered enabled`：服务端按客户端的 `offered` 顺序取第一个自己启用的组。
- `Components = { classical, pq }`：两路共享秘密分量；`combine` 用带标签与长度
  前缀的 `frame` 把两路拼成 key schedule 的 IKM。
- `ClientHello` / `ServerHello` / `Transcript`：一轮简化握手里 transcript 记录的
  字段（客户端 `offered` 列表与两路 key share、服务端选中的组与两路回包）。

已证
----
- `frame_inj` / `append_inj_of_length`：带长度前缀的帧与等长前缀拼接都可拆；
- `combine_inj` / `combine_eq_iff`：`combine` 是单射 —— 两个分量任何一个改变，
  合并后的 IKM 都跟着变（模型的「不塌缩」性质）；
- `combine_ne_of_pq_ne` / `combine_ne_of_classical_ne`：任一分量不同则组合结果不同，
  即只看一路无法得到同一份合并秘密；
- `select_mem`：被选中的组一定在客户端列表里、且服务端启用；
- `hybrid_selected_when_offered_first`：**协商主定理** —— 混合组排第一且服务端启用
  时，`select` 必然选混合组（`provider_offers_ml_kem_first` 的语义）；
- `classical_first_chooses_classical`：反事实 —— 若把纯经典组排第一，同条件会选
  经典组，说明「排第一」不是注释而是实质条件；
- `hybrid_supported_fallback` / `fallback_skips_unsupported_classical`：服务端不启用
  混合组时按顺序回落（`provider.rs` 的回落承诺）；
- `conformant_not_downgrade`：混合组排第一且启用时，任何守规的 `select` 都不可能
  返回纯经典组；
- `respond_*`：`respond` 成功时 `selected` 必在客户端列表且启用；混合组排第一且
  启用时选定必是混合组；
- `transcript_inj` / `transcript_binds_offer` / `transcript_binds_selection` /
  `transcript_ne_of_server_diff`：transcript 对两端字段是单射的 —— 改客户端报
  列表或任一路 share、改服务端选中组或回包，transcript 都必须变；混合组排第一且
  启用时，transcript 里记录的 `ServerHello.selected` 只能是 `hybrid`。

边界：本文件只证**结构性质**（协商顺序、字段可拆、transcript 字段单射），
不建模 ML-KEM / X25519 本身、HKDF / SHA-256 的抗碰撞与保密性、证书签名与
Finished MAC 的密码学安全性；`rustls` 的真实实现不在模型内，这不是 Rust
精化证明；`select` 只按客户端顺序模拟了 rustls 的 `kx_groups` 首选语义。
-/
import Init.RCases
import Init.Data.List.Lemmas
import Init.Data.Nat.Lemmas
import Init.NotationExtra

namespace TritFormal
namespace HybridTranscript

/-- 密钥交换组：混合组（X25519MLKEM768）、纯经典组、纯后量子组。 -/
inductive Group where
  | hybrid
  | classical (id : Nat)
  | pq (id : Nat)
  deriving DecidableEq, Repr

/-- 服务端选择规则：按客户端给出的顺序，取第一个服务端也启用的组。 -/
def select : List Group → List Group → Option Group
  | [], _ => none
  | g :: gs, enabled => if g ∈ enabled then some g else select gs enabled

/-- 被选中的组一定在客户端列表里，且服务端启用了它。 -/
theorem select_mem {offered enabled : List Group} {g : Group}
    (h : select offered enabled = some g) : g ∈ offered ∧ g ∈ enabled := by
  induction offered with
  | nil => simp [select] at h
  | cons x xs ih =>
      simp [select] at h
      by_cases hx : x ∈ enabled
      · simp [hx] at h
        subst h
        exact ⟨by simp, hx⟩
      · simp [hx] at h
        have hrec := ih h
        exact ⟨List.mem_cons_of_mem x hrec.1, hrec.2⟩

/-- 首元素已启用时直接选中它。 -/
theorem select_head_eq {g : Group} {rest enabled : List Group}
    (h : g ∈ enabled) : select (g :: rest) enabled = some g := by
  simp [select, h]

/-- **协商主定理**：混合组排第一且服务端启用它 ⇒ 选中的必然是混合组。 -/
theorem hybrid_selected_when_offered_first (rest enabled : List Group)
    (h : Group.hybrid ∈ enabled) :
    select (Group.hybrid :: rest) enabled = some Group.hybrid :=
  select_head_eq h

/-- 首元素未启用时跳过它，继续看后面的列表。 -/
theorem select_skip_unsupported {g : Group} {rest enabled : List Group}
    (h : g ∉ enabled) : select (g :: rest) enabled = select rest enabled := by
  simp [select, h]

/-- 服务端不启用混合组时，把混合组放第一也只是跳过、按后面的顺序回落。 -/
theorem hybrid_supported_fallback (rest enabled : List Group)
    (h : Group.hybrid ∉ enabled) :
    select (Group.hybrid :: rest) enabled = select rest enabled :=
  select_skip_unsupported h

/-- 回落到经典组时，经典组一定在混合组之后的列表里且服务端启用它。 -/
theorem fallback_skips_unsupported_classical {c : Nat} {rest enabled : List Group}
    (_hh : Group.hybrid ∉ enabled) (h : select rest enabled = some (Group.classical c)) :
    Group.classical c ∈ rest ∧ Group.classical c ∈ enabled :=
  select_mem h

/-- 反事实：把纯经典组排第一且服务端启用它，选中的就是经典组 ——
    「混合组排第一」是协商到混合组的实质条件，不只是装饰。 -/
theorem classical_first_chooses_classical {c : Nat} (rest enabled : List Group)
    (h : Group.classical c ∈ enabled) :
    select (Group.classical c :: rest) enabled = some (Group.classical c) :=
  select_head_eq h

/-- 混合组排第一且服务端启用时，守规的 `select` 不可能返回纯经典组（防降级）。 -/
theorem conformant_not_downgrade (rest enabled : List Group)
    (h : Group.hybrid ∈ enabled) {c : Nat} :
    select (Group.hybrid :: rest) enabled ≠ some (Group.classical c) := by
  rw [hybrid_selected_when_offered_first rest enabled h]
  simp

/-! ## 混合共享秘密：两路分量的拼接结构 -/

/-- 定长帧 `tag :: len :: payload`：长度前缀让拼接后的两路能被唯一拆开。 -/
def frame (tag : Nat) (xs : List Nat) : List Nat := tag :: xs.length :: xs

/-- 带长度前缀的帧是单射：标签、长度、载荷逐项可还原。 -/
theorem frame_inj {t t' : Nat} {xs xs' : List Nat}
    (h : frame t xs = frame t' xs') : t = t' ∧ xs = xs' := by
  simp [frame] at h
  exact ⟨h.1, h.2.2⟩

/-- 等长前缀拼接可拆：`a ++ r = a' ++ r'` 且 `|a| = |a'|` ⇒ `a = a'` 且 `r = r'`。 -/
theorem append_inj_of_length {a a' r r' : List Nat}
    (h : a ++ r = a' ++ r') (hl : a.length = a'.length) :
    a = a' ∧ r = r' := by
  induction a generalizing a' with
  | nil =>
      cases a' with
      | nil => simp at h; exact ⟨rfl, h⟩
      | cons _ _ => simp at hl
  | cons x xs ih =>
      cases a' with
      | nil => simp at hl
      | cons y ys =>
          simp at h hl
          obtain ⟨rfl, hrest⟩ := h
          have hl' : xs.length = ys.length := by simpa using hl
          obtain ⟨rfl, rfl⟩ := ih hrest hl'
          exact ⟨rfl, rfl⟩

/-- 混合共享秘密的两个分量：经典 X25519 与后量子 ML-KEM。 -/
structure Components where
  classical : List Nat
  pq : List Nat
  deriving DecidableEq, Repr

/-- 拼成 TLS 1.3 key schedule 的 IKM：`frame 1 classical ++ frame 2 pq`。 -/
def combine (s : Components) : List Nat :=
  frame 1 s.classical ++ frame 2 s.pq

/-- **组合单射**：合并后的 IKM 相等 ⇒ 两路分量都相等。 -/
theorem combine_inj {s t : Components} (h : combine s = combine t) : s = t := by
  simp [combine, frame] at h
  obtain ⟨hlen, hrest⟩ := h
  obtain ⟨hcl, htail⟩ := append_inj_of_length hrest hlen
  simp at htail
  have hpq : s.pq = t.pq := htail.2
  clear hlen hrest htail
  cases s
  cases t
  simp only [Components.mk.injEq]
  exact ⟨hcl, hpq⟩

/-- 合并相等当且仅当两路分量相等。 -/
theorem combine_eq_iff (s t : Components) : combine s = combine t ↔ s = t :=
  ⟨combine_inj, fun h => by rw [h]⟩

/-- 后量子分量不同则合并结果不同：经典分量一致也盖不住 PQ 的变化。 -/
theorem combine_ne_of_pq_ne {s t : Components} (h : s.pq ≠ t.pq) :
    combine s ≠ combine t := by
  intro hc
  have hs := combine_inj hc
  rw [hs] at h
  exact h rfl

/-- 经典分量不同则合并结果不同：PQ 分量一致也盖不住经典分量的变化。 -/
theorem combine_ne_of_classical_ne {s t : Components} (h : s.classical ≠ t.classical) :
    combine s ≠ combine t := by
  intro hc
  have hs := combine_inj hc
  rw [hs] at h
  exact h rfl

/-! ## 握手 transcript：字段结构与单射 -/

/-- 客户端问候：按顺序给出的组列表 + 两路 key share。 -/
structure ClientHello where
  offered : List Group
  share : Components
  deriving DecidableEq, Repr

/-- 服务端问候：选中的组 + 两路回包。 -/
structure ServerHello where
  selected : Group
  share : Components
  deriving DecidableEq, Repr

/-- 线上握手消息（只建模本条性质需要的两种）。 -/
inductive HandshakeMsg where
  | clientHello (m : ClientHello)
  | serverHello (m : ServerHello)
  deriving DecidableEq, Repr

/-- 握手 transcript：按线上顺序记录的消息表（Finished MAC 覆盖的对象）。 -/
abbrev Transcript := List HandshakeMsg

/-- 服务端按 `select` 规则应答；没有共同组时失败。 -/
def respond (c : ClientHello) (enabled : List Group) (sShare : Components) :
    Option ServerHello :=
  match select c.offered enabled with
  | none => none
  | some g => some { selected := g, share := sShare }

/-- 一轮（简化）握手的 transcript：[ClientHello, ServerHello]。 -/
def buildTranscript (c : ClientHello) (s : ServerHello) : Transcript :=
  [.clientHello c, .serverHello s]

/-- transcript 对两端消息是单射：同一 transcript 必有同一份 ClientHello / ServerHello。 -/
theorem transcript_inj {c c' : ClientHello} {s s' : ServerHello}
    (h : buildTranscript c s = buildTranscript c' s') : c = c' ∧ s = s' := by
  simp [buildTranscript] at h
  exact h

/-- transcript 相等 ⇒ 客户端给出的组列表、两路 share 都一致。 -/
theorem transcript_binds_offer {c c' : ClientHello} {s s' : ServerHello}
    (h : buildTranscript c s = buildTranscript c' s') :
    c.offered = c'.offered ∧ c.share = c'.share ∧ s.selected = s'.selected ∧
      s.share = s'.share := by
  obtain ⟨hc, hs⟩ := transcript_inj h
  subst hc
  subst hs
  exact ⟨rfl, rfl, rfl, rfl⟩

/-- 服务端应答成功 ⇒ 选中的组在客户端列表且服务端启用。 -/
theorem respond_selected_mem {c : ClientHello} {enabled : List Group}
    {sShare : Components} {s : ServerHello}
    (h : respond c enabled sShare = some s) :
    s.selected ∈ c.offered ∧ s.selected ∈ enabled := by
  simp [respond] at h
  cases hsel : select c.offered enabled with
  | none => simp [hsel] at h
  | some g =>
      simp [hsel] at h
      subst h
      exact select_mem hsel

/-- 混合组排第一且服务端启用 ⇒ `respond` 必然应答且 `selected = hybrid`。 -/
theorem respond_hybrid_when_first (c : ClientHello) (enabled : List Group)
    (sShare : Components) {rest : List Group}
    (hfirst : c.offered = Group.hybrid :: rest) (h : Group.hybrid ∈ enabled) :
    ∃ s : ServerHello, respond c enabled sShare = some s ∧ s.selected = Group.hybrid := by
  refine ⟨{ selected := Group.hybrid, share := sShare }, ?_, rfl⟩
  simp [respond, hfirst, select_head_eq h]

/-- transcript 里记录的服务端选择：若客户端把混合组排第一且服务端启用，
    则守规握手出的 transcript 中 `ServerHello.selected` 只能是混合组。 -/
theorem transcript_binds_selection {c : ClientHello} {enabled : List Group}
    {sShare : Components} {s : ServerHello} {rest : List Group}
    (hfirst : c.offered = Group.hybrid :: rest) (h : Group.hybrid ∈ enabled)
    (hresp : respond c enabled sShare = some s) :
    s.selected = Group.hybrid := by
  simp [respond, hfirst, select_head_eq h] at hresp
  cases hresp
  rfl

/-- 服务端回包任一字段改变，整条 transcript 就不同（结构层的「篡改必改 transcript」）。 -/
theorem transcript_ne_of_server_diff {c : ClientHello} {s s' : ServerHello}
    (h : s ≠ s') : buildTranscript c s ≠ buildTranscript c s' := by
  intro ht
  exact h (transcript_inj ht).2

/-- 客户端任一 share 分量改变，整条 transcript 就不同。 -/
theorem transcript_ne_of_client_share_diff {c c' : ClientHello} {s : ServerHello}
    (h : c.share ≠ c'.share) : buildTranscript c s ≠ buildTranscript c' s := by
  intro ht
  have hc := (transcript_inj ht).1
  cases hc
  exact h rfl

end HybridTranscript
end TritFormal

-- @proof-triple positive: combine_eq_iff
-- @proof-triple negative: transcript_ne_of_server_diff
-- @proof-triple hardened: select_head_eq
