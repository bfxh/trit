/-
trit-formal / WSPAudit.lean

`audit.rs` 的编辑日志哈希链（JSONL + `prev` / `chain`）的语义模型。

对应实现（`crates/trit-wspace/src/audit.rs`）：

- `chain_of(entry) = fnv(canonical(entry, false) 的 JSON 文本字节)`；
- `verify_chain()` 逐条检查 `seq == index`、`prev == 上一条 chain`、`chain == 重算值`；
- `record()` 追加时把 `prev` 设成 `head()`、`chain` 设成重算值；
- `recompute_chain()` 在合并 / 手工修订后把整条链重封（**不验证已有内容**，且是 `pub`）。

模型把"规范化字节"当作 `Entry.bytes` **输入**：`digest e = fnv e.bytes`，与实现的
`chain_of` 是同一个 FNV，只是不重建这些字节。真实字节由 serde canonical JSON 产出，
JSON 序列化（字段顺序、转义、数字格式）不在模型里——这是最上面的一条模型-实现差异，
也是为什么 `WSPAuditVectors.lean`（生成物）要用主库产出的**真实字节**做数值锚点。

证了什么：

1. `verify_append_singleton_iff`（★）：已验过的链**追加**一条后仍然验得过，
   **当且仅当**三个字段都对（`seq = 长度`、`prev = 链头`、`chain = 重算值`）。
   这就是 `record()` 的追加不变量，也说明 `verify_chain` 在"追加"这一步
   没有多余的判定。
2. `byte_tamper_rejected`（★）：**不重算 `chain`** 的单字节改动必被拒——
   直接调 `WSPChecksum.fnv_ne_of_single_byte`。
3. 两条反证（如实记录，链不是"内容没被改"的证明）：
   - `reseal_any`：任何一串字节都能被 `resealFrom` 重封成验得过的链
     （对应 `AuditLog::recompute_chain` 是 `pub` 的事实）——有写权限的攻击者
     改完内容重算一遍，链照样过；
   - `substitution_undetected`：存在**内容不同、`chain` 相同**的两条记录
     （`fnvStep h h = 0` 的整族碰撞），所以链不是内容指纹。注意这条钉的是**哈希层**：
     模型里的 `bytes` 是 2 字节消息，**不声称**真实 canonical JSON 能编码出这对字节——
     那是 JSON 层的问题，本文件没证。
   与 `docs/security/WSP-SEC-LOOP.md` 的口径一致：审计链给**完整性**
   （"没重算就改不动"），不给**真实性**（无签名锚点）。

所有定理零 `Classical.choice`（只用 `rfl` / 构造 / `omega`）。
-/

import TritFormal.WSPChecksum
import Init.RCases
import Init.Omega
import Init.NotationExtra

set_option maxRecDepth 100000

-- 与 Rust 侧签名一一对应的假设名，个别在构造项中被省略。
set_option linter.unusedVariables false

namespace TritFormal
namespace WSP
namespace Audit

/-! ## 1. 记录与链值 -/

/-- 创世链值（对应 `audit.rs::GENESIS`）。 -/
def GENESIS : Nat := 0

/-- 一条审计记录（模型）。

`seq` / `prev` / `chain` 与 Rust `LogEntry` 同名同义；`bytes` 是
`canonical(entry, false)` 的 JSON 字节（`to_string()` 之后的 UTF-8）。
模型把它当输入，不重建它。 -/
structure Entry where
  /-- 序号（实现里必须等于下标）。 -/
  seq : Nat
  /-- 规范化字节（`canonical(entry, false).to_string()` 的 UTF-8）。 -/
  bytes : List Nat
  /-- 上一条的 `chain`（第一条是 [`GENESIS`]）。 -/
  prev : Nat
  /-- 本条链值。 -/
  chain : Nat
  deriving DecidableEq, Repr

/-- 一条记录的摘要：`fnv bytes`。实现是 `fnv(canonical JSON)`，逐字节同源。 -/
def digest (e : Entry) : Nat := fnv e.bytes

/-! ## 2. 验链 -/

/-- 从下标 `i`、上一条链值 `prev` 开始验剩下的记录。 -/
def VerifyFrom (i prev : Nat) : List Entry → Prop
  | [] => True
  | e :: es => e.seq = i ∧ e.prev = prev ∧ e.chain = digest e ∧ VerifyFrom (i + 1) e.chain es

/-- 整条链的验链谓词（对应 `AuditLog::verify_chain` 的三项检查）。 -/
def Verify (es : List Entry) : Prop := VerifyFrom 0 GENESIS es

/-- 走到末尾时的链值（空表返回传入的 `prev`）。 -/
def lastChain (prev : Nat) : List Entry → Nat
  | [] => prev
  | e :: es => lastChain e.chain es

/-- 链头（对应 `AuditLog::head()`；空日志是 [`GENESIS`]）。 -/
def headOf (es : List Entry) : Nat := lastChain GENESIS es

theorem lastChain_append (p : Nat) (as bs : List Entry) :
    lastChain p (as ++ bs) = lastChain (lastChain p as) bs := by
  induction as generalizing p with
  | nil => rfl
  | cons a as ih =>
      show lastChain a.chain (as ++ bs) = lastChain (lastChain a.chain as) bs
      exact ih a.chain

theorem headOf_append_singleton (es : List Entry) (e : Entry) :
    headOf (es ++ [e]) = e.chain := by
  show lastChain GENESIS (es ++ [e]) = e.chain
  rw [lastChain_append]
  rfl

/-! ## 3. 单条判定与追加 -/

theorem verifyFrom_singleton (i prev : Nat) (e : Entry) :
    VerifyFrom i prev [e] ↔ e.seq = i ∧ e.prev = prev ∧ e.chain = digest e := by
  simp [VerifyFrom]

/-- 拆左侧：整条验得过 ⇒ 前缀验得过。 -/
theorem verifyFrom_append_left (i prev : Nat) (as bs : List Entry)
    (h : VerifyFrom i prev (as ++ bs)) : VerifyFrom i prev as := by
  induction as generalizing i prev with
  | nil => trivial
  | cons a as ih =>
      obtain ⟨hseq, hprev, hchain, htail⟩ := h
      exact ⟨hseq, hprev, hchain, ih (i + 1) a.chain htail⟩

/-- 拆右侧：整条验得过 ⇒ 后缀在正确的下标与链头下验得过。 -/
theorem verifyFrom_append_right (i prev : Nat) (as bs : List Entry)
    (h : VerifyFrom i prev (as ++ bs)) :
    VerifyFrom (i + as.length) (lastChain prev as) bs := by
  induction as generalizing i prev with
  | nil =>
      show VerifyFrom (i + 0) (lastChain prev []) bs
      simpa [lastChain] using h
  | cons a as ih =>
      obtain ⟨hseq, hprev, hchain, htail⟩ := h
      have hrec : VerifyFrom (i + 1 + as.length) (lastChain a.chain as) bs :=
        ih (i + 1) a.chain htail
      have hidx : i + (a :: as).length = i + 1 + as.length := by
        show i + (as.length + 1) = i + 1 + as.length
        omega
      have hlast : lastChain prev (a :: as) = lastChain a.chain as := rfl
      rw [hidx, hlast]
      exact hrec

/-- 拼装：两段各自验得过 ⇒ 接起来验得过。 -/
theorem verifyFrom_append (i prev : Nat) (as bs : List Entry)
    (h1 : VerifyFrom i prev as)
    (h2 : VerifyFrom (i + as.length) (lastChain prev as) bs) :
    VerifyFrom i prev (as ++ bs) := by
  induction as generalizing i prev with
  | nil =>
      show VerifyFrom i prev bs
      simpa [lastChain] using h2
  | cons a as ih =>
      obtain ⟨hseq, hprev, hchain, htail⟩ := h1
      have h2' : VerifyFrom (i + 1 + as.length) (lastChain a.chain as) bs := by
        have hidx : i + (a :: as).length = i + 1 + as.length := by
          show i + (as.length + 1) = i + 1 + as.length
          omega
        have hlast : lastChain prev (a :: as) = lastChain a.chain as := rfl
        rw [hidx, hlast] at h2
        exact h2
      exact ⟨hseq, hprev, hchain, ih (i + 1) a.chain htail h2'⟩

/-- 拼接判定：整条验得过 ⟺ 两段各自验得过（后缀用对的下标与链头）。 -/
theorem verifyFrom_append_iff (i prev : Nat) (as bs : List Entry) :
    VerifyFrom i prev (as ++ bs) ↔
      VerifyFrom i prev as ∧ VerifyFrom (i + as.length) (lastChain prev as) bs :=
  ⟨fun h => ⟨verifyFrom_append_left i prev as bs h,
    verifyFrom_append_right i prev as bs h⟩,
   fun h => verifyFrom_append i prev as bs h.1 h.2⟩

/-- **追加不变量**（★）：已验过的链追加一条后仍验得过。 -/
theorem verify_append_singleton (es : List Entry) (e : Entry) (hv : Verify es)
    (hseq : e.seq = es.length) (hprev : e.prev = headOf es) (hchain : e.chain = digest e) :
    Verify (es ++ [e]) := by
  have h2 : VerifyFrom (0 + es.length) (lastChain GENESIS es) [e] :=
    ⟨by omega, hprev, hchain, trivial⟩
  exact verifyFrom_append 0 GENESIS es [e] hv h2

/-- **追加判定**（★）：追加后验得过，当且仅当三个字段都对。

这就是 `record()` 的语义：它不额外要求别的条件，也不允许字段不对却被放行。 -/
theorem verify_append_singleton_iff (es : List Entry) (e : Entry) (hv : Verify es) :
    Verify (es ++ [e]) ↔
      e.seq = es.length ∧ e.prev = headOf es ∧ e.chain = digest e := by
  constructor
  · intro h
    have h2 : VerifyFrom (0 + es.length) (lastChain GENESIS es) [e] :=
      verifyFrom_append_right 0 GENESIS es [e] h
    have h3 := (verifyFrom_singleton (0 + es.length) (lastChain GENESIS es) e).mp h2
    exact ⟨by omega, h3.2.1, h3.2.2⟩
  · intro h
    exact verify_append_singleton es e hv h.1 h.2.1 h.2.2

/-! ## 4. 单字节篡改（不重算链）必被拒 -/

/-- 摘要对单字节改动敏感：`bytes` 只差一个字节 ⇒ 摘要必不同。 -/
theorem digest_ne_of_single_byte (e e' : Entry) (pre suf : List Nat) (b1 b2 : Nat)
    (hpost : e.bytes = pre ++ b1 :: suf) (hpre : e'.bytes = pre ++ b2 :: suf)
    (hb1 : b1 < 256) (hb2 : b2 < 256) (hne : b1 ≠ b2)
    (hsuf : ∀ b ∈ suf, b < 256) : digest e' ≠ digest e := by
  intro he
  have h1 : digest e' = fnv (pre ++ b2 :: suf) := by
    rw [digest, hpre]
  have h2 : digest e = fnv (pre ++ b1 :: suf) := by
    rw [digest, hpost]
  rw [h1, h2] at he
  exact Wire.fnv_ne_of_single_byte pre suf b1 b2 hb1 hb2 hne hsuf he.symm

/-- **不重算链的单字节篡改必被拒**（★）：把一条记录换成 `bytes` 只差一个字节、
`chain` 字段照抄的版本，整条链就验不过了。 -/
theorem byte_tamper_rejected (es : List Entry) (e e' : Entry) (pre suf : List Nat)
    (b1 b2 : Nat) (hv : Verify (es ++ [e])) (hchain : e'.chain = e.chain)
    (hpost : e.bytes = pre ++ b1 :: suf) (hpre : e'.bytes = pre ++ b2 :: suf)
    (hb1 : b1 < 256) (hb2 : b2 < 256) (hne : b1 ≠ b2)
    (hsuf : ∀ b ∈ suf, b < 256) : ¬ Verify (es ++ [e']) := by
  intro hbad
  have hv_es : Verify es := verifyFrom_append_left 0 GENESIS es [e] hv
  have hgood := (verify_append_singleton_iff es e hv_es).mp hv
  have hbad' := (verify_append_singleton_iff es e' hv_es).mp hbad
  have heq : digest e' = digest e := by
    rw [← hbad'.2.2, hchain, hgood.2.2]
  exact digest_ne_of_single_byte e e' pre suf b1 b2 hpost hpre hb1 hb2 hne hsuf heq

/-! ## 5. 反证一：有写权限者可重封整链 -/

/-- 按 `(i, prev)` 重封一条记录：`chain` 用 `fnv bytes` 重算，`seq` 按位置写。 -/
def fresh (i prev : Nat) (bytes : List Nat) : Entry :=
  { seq := i, bytes := bytes, prev := prev, chain := fnv bytes }

/-- 把整串字节重封成一条验得过的链（对应 `recompute_chain`）。 -/
def resealFrom (i prev : Nat) : List Entry → List Entry
  | [] => []
  | e :: es => fresh i prev e.bytes :: resealFrom (i + 1) (fnv e.bytes) es

/-- 重封出来的链一定验得过——**任何内容**都行。 -/
theorem verify_resealFrom (i prev : Nat) (es : List Entry) :
    VerifyFrom i prev (resealFrom i prev es) := by
  induction es generalizing i prev with
  | nil => trivial
  | cons e es ih =>
      show VerifyFrom i prev
        (fresh i prev e.bytes :: resealFrom (i + 1) (fnv e.bytes) es)
      exact ⟨rfl, rfl, rfl, ih (i + 1) (fnv e.bytes)⟩

/-- **重封任意日志都验得过**（★ 反证）：所以"验链通过"不证明内容没被改过，
只证明"没重算过就改不动"。 -/
theorem reseal_any (es : List Entry) : Verify (resealFrom 0 GENESIS es) :=
  verify_resealFrom 0 GENESIS es

/-- 重封只改链字段，不动字节。 -/
theorem resealFrom_bytes (i prev : Nat) (es : List Entry) :
    (resealFrom i prev es).map Entry.bytes = es.map Entry.bytes := by
  induction es generalizing i prev with
  | nil => rfl
  | cons e es ih =>
      show (fresh i prev e.bytes).bytes
          :: (resealFrom (i + 1) (fnv e.bytes) es).map Entry.bytes
        = e.bytes :: es.map Entry.bytes
      rw [show (fresh i prev e.bytes).bytes = e.bytes from rfl]
      rw [ih (i + 1) (fnv e.bytes)]

/-! ## 6. 反证二：哈希层有"内容不同、链值相同"的记录 -/

/-- 一条 `seq = 0`、链值 = 0 的伪造记录；字节取 `[a, fnvStep fnvInit a]`，
摘要恒为 0（`fnv_pair_zero`）。

注意：这对字节是**哈希层**的消息，不是真实 canonical JSON——"真实日志能被构造成
这样"需要 JSON 序列化配合，本文件不声称。 -/
def collEntry (a : Nat) : Entry :=
  { seq := 0, bytes := [a, fnvStep Wire.fnvInit a], prev := 0, chain := 0 }

theorem collEntry_digest (a : Nat) : digest (collEntry a) = 0 := by
  show fnv [a, fnvStep Wire.fnvInit a] = 0
  exact Wire.fnv_pair_zero a

theorem collEntry_verify (a : Nat) : Verify [collEntry a] := by
  show VerifyFrom 0 GENESIS [collEntry a]
  exact ⟨rfl, rfl, (collEntry_digest a).symm, trivial⟩

theorem collEntry_ne : collEntry 0 ≠ collEntry 1 := by
  decide

/-- **替换不可检出**（★ 反证）：存在两条内容不同、链值相同的记录，各自单独成链
都验得过——也就是说"重算链"这一道并不构成内容指纹。 -/
theorem substitution_undetected :
    ∃ e₁ e₂ : Entry, e₁ ≠ e₂ ∧ Verify [e₁] ∧ Verify [e₂] ∧ digest e₁ = digest e₂ := by
  refine ⟨collEntry 0, collEntry 1, collEntry_ne, collEntry_verify 0, collEntry_verify 1, ?_⟩
  rw [collEntry_digest 0, collEntry_digest 1]

/-! ## 7. 两条正向定理的实例 -/

/-- 一条两记录的日志，用追加定理（而不是 `decide`）验出来。 -/
def demoLog : List Entry :=
  [fresh 0 0 [1], fresh 1 (fnv [1]) [2]]

theorem demoLog_verify : Verify demoLog := by
  show Verify (([fresh 0 0 [1]] : List Entry) ++ [fresh 1 (fnv [1]) [2]])
  exact verify_append_singleton [fresh 0 0 [1]] (fresh 1 (fnv [1]) [2])
    (verify_resealFrom 0 0 [fresh 0 0 [1]]) rfl rfl rfl

end Audit
end WSP
end TritFormal

-- @proof-triple positive: verifyFrom_append_iff
-- @proof-triple negative: byte_tamper_rejected
-- @proof-triple hardened: verify_append_singleton_iff
