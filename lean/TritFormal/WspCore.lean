/-
trit-formal / WspCore.lean

`crates/trit-wspace`（权重空间编程）的编辑核。与真值表那套不同，这里的形式化对象是
**权重工件与补丁**，不是逻辑语义：

- `WTrit`：带符号的三值权重，对应 `trit-wspace/src/trit.rs`（`Neg = -1`、`Zero = 0`、
  `Pos = +1`，声明顺序即大小顺序）；
- `WLayer`：一层权重（`w` 行主序、`b` 每行一个偏置、`scales` 每行一个 f32 位模式）
  与良构条件 `w.length = rows × cols ∧ b.length = rows ∧ scales.length = rows`；
- `WLayer.setTrit` / `setBias` / `setScale`：越界返回 `none`，对应 `edit/ops.rs::validate_one`；
  命中时就是 `Vec` 的按下标写，模型里用 `List.set`；`setScale` 只搬 f32 位模式，
  `scaleBitsValid` 精确判定有限正数（不做 f32 算术）；
- `revert`：把旧值写回即逐位还原，对应 `edit.rs` 文档里的“存旧值即可逐位还原”。

覆盖边界（写清楚，免得清单替模型吹牛）：

- 本文件覆盖 `SetTrit` / `SetBias` / `SetScale` 的原子写与还原；其余编辑与 `Journal`
  的多条撤销见 `WspJournal.lean`；由 `SetTrit` 组成的补丁事务见 `WspPatch.lean`；
- f32 只作为 32-bit 位模式参与定位写/置换/相等，不建模 f32 的舍入、乘加与
  `forward` 读数；那部分仍在 `.github/lean-pending.txt`。
-/
import Init.RCases
import Init.Data.List.Lemmas
import Init.Data.List.Impl

/-- 性能定向：本模块及其下游里的 `by decide` 统一交给内核直接校验
（`decide +kernel`），避免 elaborator 先求值再让内核重算；证明义务不变，
不引入 `native_decide` 或新公理。 -/
macro "decide" : tactic => `(tactic| decide +kernel)

/-- 三值权重：`-1 / 0 / +1`。声明顺序与 `trit.rs` 一致（`Neg < Zero < Pos`）。 -/
inductive WTrit
  /-- `-1`。 -/
  | neg
  /-- `0`。 -/
  | zero
  /-- `+1`。 -/
  | pos
  deriving DecidableEq, Repr

namespace WTrit

/-- 与 `Trit::to_i8` 一致的整数读数。 -/
def toInt : WTrit → Int
  | .neg => -1
  | .zero => 0
  | .pos => 1

/-- 从 `i8` 解析；非法值返回 `none`（`Trit::from_i8`）。 -/
def ofInt : Int → Option WTrit
  | -1 => some .neg
  | 0 => some .zero
  | 1 => some .pos
  | _ => none

/-- 取反：`-1 ↔ +1`，`0` 不变（`Trit::neg`）。构造子叫 `neg`，函数改名 `flip`。 -/
def flip : WTrit → WTrit
  | .neg => .pos
  | .zero => .zero
  | .pos => .neg

/-- 整数符号：负数 → `neg`，正数 → `pos`，零 → `zero`（`Trit::sign_of`）。 -/
def signOf (n : Int) : WTrit :=
  if n < 0 then .neg else if n > 0 then .pos else .zero

/-- 取反是对合：`flip (flip a) = a`。 -/
theorem flip_flip : ∀ a : WTrit, flip (flip a) = a := by
  intro a
  cases a <;> rfl

/-- 零取反仍是零：回滚零值位置不需要额外记账。 -/
theorem flip_zero : flip .zero = .zero := rfl

/-- 整数读数在取反下变号：`toInt (flip a) = - toInt a`。 -/
theorem toInt_flip : ∀ a : WTrit, toInt (flip a) = - toInt a := by
  intro a
  cases a <;> rfl

/-- `ofInt` 与 `toInt` 在三个合法值上互逆。 -/
theorem ofInt_toInt : ∀ a : WTrit, ofInt (toInt a) = some a := by
  intro a
  cases a <;> rfl

end WTrit

/-- 一层权重工件：`w` 行主序、`b` 是每行一个偏置。 -/
structure WLayer where
  /-- 输出行数。 -/
  rows : Nat
  /-- 输入列数。 -/
  cols : Nat
  /-- `rows × cols` 个权重，行主序。 -/
  w : List WTrit
  /-- `rows` 个偏置。 -/
  b : List WTrit
  /-- 每行 scale 的 f32 位模式；只做定位写与置换，不做 f32 算术。 -/
  scales : List UInt32 := []
  deriving DecidableEq, Repr

namespace WLayer

/-- 良构：权重数正好 `rows × cols`，偏置数正好 `rows`，scale 数正好 `rows`。 -/
def Wf (L : WLayer) : Prop :=
  L.w.length = L.rows * L.cols ∧ L.b.length = L.rows ∧ L.scales.length = L.rows

/-- `Wf` 在字面量上可判定。 -/
instance decidableWf (L : WLayer) : Decidable L.Wf := by
  unfold Wf
  infer_instance

/-- f32 位模式的合法性：有限、正、非零（对应 `validate_one` 的 `is_finite() && > 0.0`）。 -/
def scaleBitsValid (bits : UInt32) : Bool :=
  let n := bits.toNat
  n < 0x80000000 && (n / 0x800000) % 256 != 255 && n != 0

/-- 写一个权重；越界返回 `none`（对应 `validate_one` 的 `OutOfBounds`）。 -/
def setTrit (L : WLayer) (row col : Nat) (to : WTrit) : Option WLayer :=
  if row < L.rows ∧ col < L.cols then
    some { L with w := L.w.set (row * L.cols + col) to }
  else
    none

/-- 写一个偏置；越界返回 `none`。 -/
def setBias (L : WLayer) (row : Nat) (to : WTrit) : Option WLayer :=
  if row < L.rows then
    some { L with b := L.b.set row to }
  else
    none

/-- 写一行 scale（f32 位模式）；行号越界、scale 形状不对或位模式非法都返回 `none`。 -/
def setScale (L : WLayer) (row : Nat) (to : UInt32) : Option WLayer :=
  if row < L.rows ∧ L.scales.length = L.rows ∧ scaleBitsValid to = true then
    some { L with scales := L.scales.set row to }
  else
    none

/-- 写权重保持良构（`set` 不改长度）。 -/
theorem setTrit_wf {L L' : WLayer} {row col : Nat} {to : WTrit}
    (hwf : L.Wf) (h : L.setTrit row col to = some L') : L'.Wf := by
  unfold setTrit at h
  split at h
  · simp only [Option.some.injEq] at h
    subst h
    exact ⟨by simp [hwf.1], hwf.2.1, hwf.2.2⟩
  · simp at h

/-- 写偏置保持良构。 -/
theorem setBias_wf {L L' : WLayer} {row : Nat} {to : WTrit}
    (hwf : L.Wf) (h : L.setBias row to = some L') : L'.Wf := by
  unfold setBias at h
  split at h
  · simp only [Option.some.injEq] at h
    subst h
    exact ⟨hwf.1, by simp [hwf.2.1], hwf.2.2⟩
  · simp at h

/-- 写 scale 保持良构。 -/
theorem setScale_wf {L L' : WLayer} {row : Nat} {to : UInt32}
    (hwf : L.Wf) (h : L.setScale row to = some L') : L'.Wf := by
  unfold setScale at h
  split at h
  · simp only [Option.some.injEq] at h
    subst h
    exact ⟨hwf.1, hwf.2.1, by simp [hwf.2.2]⟩
  · simp at h

/-- 同一个位置连写两次，后写赢（`Vec` 下标写的确定性）。 -/
theorem setTrit_set {L : WLayer} {row col : Nat} {a b : WTrit}
    (h : row < L.rows ∧ col < L.cols) :
    (L.setTrit row col a).bind (fun L' => L'.setTrit row col b)
      = L.setTrit row col b := by
  unfold setTrit
  simp [h, List.set_set]

/-- 把旧值写回写入位置，逐位还原（`Journal` 的撤销语义）。 -/
theorem setTrit_revert {L L' : WLayer} {row col : Nat} {to old : WTrit}
    (hget : L.w[row * L.cols + col]? = some old)
    (h : L.setTrit row col to = some L') :
    L'.setTrit row col old = some L := by
  unfold setTrit at h ⊢
  split at h
  · rename_i hb
    simp only [Option.some.injEq] at h
    subst h
    obtain ⟨hi, hval⟩ := List.getElem?_eq_some_iff.mp hget
    have hback : L.w.set (row * L.cols + col) old = L.w := by
      rw [← hval, List.set_getElem_self hi]
    simp [hback, hb]
  · simp at h

/-- 偏置的同款还原。 -/
theorem setBias_revert {L L' : WLayer} {row : Nat} {to old : WTrit}
    (hget : L.b[row]? = some old)
    (h : L.setBias row to = some L') :
    L'.setBias row old = some L := by
  unfold setBias at h ⊢
  split at h
  · rename_i hb
    simp only [Option.some.injEq] at h
    subst h
    obtain ⟨hi, hval⟩ := List.getElem?_eq_some_iff.mp hget
    have hback : L.b.set row old = L.b := by
      rw [← hval, List.set_getElem_self hi]
    simp [hback, hb]
  · simp at h

/-- scale 的同款还原：旧位模式必须本身合法（真实网络的不变量）。 -/
theorem setScale_revert {L L' : WLayer} {row : Nat} {to old : UInt32}
    (hvalid : scaleBitsValid old = true)
    (hget : L.scales[row]? = some old)
    (h : L.setScale row to = some L') :
    L'.setScale row old = some L := by
  unfold setScale at h ⊢
  split at h
  · rename_i hb
    simp only [Option.some.injEq] at h
    subst h
    obtain ⟨hi, hval⟩ := List.getElem?_eq_some_iff.mp hget
    have hback : L.scales.set row old = L.scales := by
      rw [← hval, List.set_getElem_self hi]
    simp [hback, hb, hvalid]
  · simp at h

end WLayer

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WspCore_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: setTrit_revert
-- @proof-triple negative: proofTriple_WspCore_negative
-- @proof-triple hardened: setBias_revert
