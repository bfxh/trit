/-
trit-formal / WSPWire.lean

WSP2 **整文件**编解码往返（`crates/trit-wspace/src/wsp2.rs` + `wsp2/write.rs` +
`wsp2/bytes.rs`）。

WSPPack 证的是 2-bit 打包那一步；本文件往上一层，把线格式整体接上：

```text
"WSP2" | version u8 | nlayers u16
每层： rows u32 | cols u32 | [flags u8，仅 v2] | scales(4·rows)
       | [bias_f32(4·rows)] | trits 2bit(⌈rows·cols/4⌉) | bias 2bit(⌈rows/4⌉)
末尾： fnv1a(payload) u64

version = 1 或 2；v2 的 flags 只允许 bit0 = `bias_f32`，其它位一律拒绝。
`to_wsp2` 固定写 v2，flag 只由 `bias_f32` 是否为空决定；残差层没有对应位，直接拒绝。
```

证的是这些：

- `ofLeBytes_leBytes`：小端 `k` 字节解码是编码的左逆（`n < 256^k`）；
- `decLayer_encLayer` ★：**单层载荷往返**，且不吃掉后面的字节（`rest` 原样返回）——
  覆盖 `rows/cols/flags/scales/bias_f32/trits/bias` 全部字段与 v2 的 flags 字节；
- `decLayers_flatMap` / `decFile_encFile` ★：**整文件往返**——magic、版本 2、层数、
  逐层载荷、校验和、跨层形状全对得上；
- `encFile_xorFile` ★：**v2 字节级锚点**——`to_wsp2` 对 XOR 网写出的 49 字节，
  与 `encFile` 独立算出的字节逐个相同；`decFile_xorFile` 再解回同一台网；
- 负结果：`decFile_bad_checksum` / `decFile_bad_magic` / `decFile_bad_version` /
  `decFile_illShaped`，以及 `decFile_*` 的边界锚点（非法 flags / 非法 trit / 护栏）。

与 Rust 的对应边界（逐条登记在 lean/README §8）：

- 错误类型塌缩成 `Option`：只关心“接受/拒绝”，不区分 `Error::Wire` 的文案；
- `scale` / `bias_f32` 按**4 字节原样**建模（`List Nat`），合法性判定复用
  `F32Bits.checkScale` / `F32Bits.isFiniteb`；`f32` 算术不在本文件；
- `from_wsp2` 的版本检查在模型里先于校验和（Rust 先查 magic/版本再校验和）；
- 解码按 Rust 的字节预算镜像：`decLayers` 在“层载荷 + 8 字节校验和”上继续切，
  每层分配护栏用 `4*rows > 剩余载荷长度`（Rust 侧含 8 字节校验和，二者只在失败路径上差 8 字节，
  接受/拒绝等价），最后要求载荷恰好用尽（对应 `pos == payload_end`）；
- `rows * cols` 在 64-bit 上由两个 u32 相乘不会溢出，模型的 `Nat` 乘法对应其值；
- `to_wsp2` 的编码边界（u16 层数、u32 行/列、bias_f32 长度、拒绝残差层）由 `toWsp2` 建模，
  `WFile.ok` 覆盖 `from_wsp2` 接受的文件形状（层数 1..=4096、跨层 shape、每层字段）；
- v1 没有 flags 字节也没有 `bias_f32`；模型解码时 `readFlags` 对 v1 不消费字节。

零依赖：只用 Lean 核心库。
-/

import Init.Data.List.Nat.TakeDrop
import TritFormal.WSPPack
import TritFormal.WSPF32Bits
import Init.RCases
import Init.Omega

namespace TritFormal
namespace WSP

/-! ## 1. 小端字节 -/

/-- 小端 `k` 字节：最低位在前，与 `to_le_bytes` 同序。 -/
def leBytes : Nat → Nat → List Nat
  | _, 0 => []
  | n, k + 1 => n % 256 :: leBytes (n / 256) k

/-- 小端解码。 -/
def ofLeBytes : List Nat → Nat
  | [] => 0
  | b :: bs => b + 256 * ofLeBytes bs

theorem leBytes_length (n k : Nat) : (leBytes n k).length = k := by
  induction k generalizing n with
  | zero => rfl
  | succ k ih => simp [leBytes, ih]

/-- 每个字节都 < 256：写出去的永远是字节。 -/
theorem leBytes_lt (n k : Nat) : ∀ b ∈ leBytes n k, b < 256 := by
  induction k generalizing n with
  | zero => intro b hb; simp [leBytes] at hb
  | succ k ih =>
      intro b hb
      simp only [leBytes, List.mem_cons] at hb
      rcases hb with rfl | hb
      · exact Nat.mod_lt _ (by decide)
      · exact ih (n / 256) b hb

/-- 解码值受长度约束：`k` 个字节最多表示 `256^k - 1`。 -/
theorem ofLeBytes_lt (bs : List Nat) (h : ∀ b ∈ bs, b < 256) :
    ofLeBytes bs < 256 ^ bs.length := by
  induction bs with
  | nil => simp [ofLeBytes]
  | cons b bs ih =>
      have hb : b < 256 := h b (by simp)
      have hbs : ∀ x ∈ bs, x < 256 := fun x hx => h x (by simp [hx])
      have := ih hbs
      simp only [ofLeBytes, List.length_cons, Nat.pow_succ]
      omega

/-- **小端往返**：`k` 字节装得下，就解得回来。 -/
theorem ofLeBytes_leBytes (n k : Nat) (h : n < 256 ^ k) : ofLeBytes (leBytes n k) = n := by
  induction k generalizing n with
  | zero =>
      have : n = 0 := by
        have h1 : 256 ^ 0 = 1 := rfl
        omega
      subst this
      rfl
  | succ k ih =>
      have hpow : 256 ^ (k + 1) = 256 ^ k * 256 := Nat.pow_succ 256 k
      have hdiv : n / 256 < 256 ^ k := by
        rw [hpow] at h
        exact (Nat.div_lt_iff_lt_mul (by decide : 0 < 256)).mpr h
      simp only [leBytes, ofLeBytes, ih (n / 256) hdiv]
      exact Nat.mod_add_div n 256

/-! ## 2. FNV-1a -/

/-- 与 `fnv` 的 `hash ^= byte; hash *= 0x100000001b3` 一致，按 `u64` 回绕。 -/
def fnvStep (h b : Nat) : Nat :=
  ((h ^^^ b) * 1099511628211) % 18446744073709551616

/-- FNV-1a 初值 `0xcbf29ce484222325`。 -/
def fnv (bs : List Nat) : Nat :=
  bs.foldl fnvStep 14695981039346656037

theorem fnvStep_lt (h b : Nat) : fnvStep h b < 2 ^ 64 := by
  unfold fnvStep
  have : (18446744073709551616 : Nat) = 2 ^ 64 := by decide
  rw [this]
  exact Nat.mod_lt _ (by decide)

theorem foldl_fnvStep_lt (bs : List Nat) (init : Nat) (hinit : init < 2 ^ 64) :
    bs.foldl fnvStep init < 2 ^ 64 := by
  induction bs generalizing init with
  | nil => exact hinit
  | cons b t ih =>
      exact ih _ (fnvStep_lt _ _)

theorem fnv_lt (bs : List Nat) : fnv bs < 2 ^ 64 := by
  unfold fnv
  exact foldl_fnvStep_lt bs _ (by decide)

/-! ## 3. 取字节 -/

/-- 取前 `n` 个字节，返回 `(前缀, 剩余)`。 -/
def takeN : Nat → List Nat → Option (List Nat × List Nat)
  | 0, bs => some ([], bs)
  | _ + 1, [] => none
  | n + 1, b :: bs => (takeN n bs).map fun p => (b :: p.1, p.2)

/-- 取 `k` 字节并按小端解码。 -/
def takeLE (bs : List Nat) (k : Nat) : Option (Nat × List Nat) :=
  (takeN k bs).map fun p => (ofLeBytes p.1, p.2)

theorem takeN_eq (n : Nat) : ∀ (bs : List Nat), n ≤ bs.length →
    takeN n bs = some (bs.take n, bs.drop n)
  | [], h => by
      have : n = 0 := by simp at h; omega
      subst this
      rfl
  | b :: bs, h => by
      cases n with
      | zero => rfl
      | succ k =>
          simp only [takeN, List.take_succ_cons, List.drop_succ_cons, List.length_cons] at h ⊢
          rw [takeN_eq k bs (by omega)]
          rfl

/-- **取整段前缀**：`n = |xs|` 时，`xs ++ ys` 的前 `n` 个字节恰好是 `xs`。 -/
theorem takeN_append_self (n : Nat) (xs ys : List Nat) (h : n = xs.length) :
    takeN n (xs ++ ys) = some (xs, ys) := by
  subst h
  rw [takeN_eq xs.length (xs ++ ys) (by simp)]
  simp

/-- 取 `xs` 的前段：长度够就只动 `xs`，`ys` 整段留在剩余里。 -/
theorem takeN_append (n : Nat) (xs ys : List Nat) (h : n ≤ xs.length) :
    takeN n (xs ++ ys) = some (xs.take n, xs.drop n ++ ys) := by
  rw [takeN_eq n (xs ++ ys) (by simp; omega)]
  simp [List.take_append_of_le_length h, List.drop_append_of_le_length h]

/-! ## 4. f32 位段的合法性 -/

/-- 四个小端字节拼成一个 f32 位模式（按 `UInt32`，与 `F32Bits` 共用）。 -/
def u32Of4 (a b c d : Nat) : F32Bits.Bits :=
  UInt32.ofNat (a + 256 * b + 65536 * c + 16777216 * d)

/-- 把字节序列按每 4 字节切块并逐块判定；不足 4 字节的尾巴视为非法。 -/
def allChunks (p : F32Bits.Bits → Bool) : List Nat → Bool
  | [] => true
  | a :: b :: c :: d :: rest => p (u32Of4 a b c d) && allChunks p rest
  | _ => false

/-- 每行 scale 都必须 `is_finite() && > 0.0`（`Layer::with_scales`）。 -/
def scalesOk (bs : List Nat) : Bool := allChunks F32Bits.checkScale bs

/-- `bias_f32` 每项都必须有限（`Layer::with_bias_f32`）。 -/
def biasFOk (bs : List Nat) : Bool := allChunks F32Bits.isFiniteb bs

/-! ## 5. 单层载荷 -/

/-- 一层在线上要写的东西。`scales` / `biasF` 按 4 字节原样存（`f32` 的位）。 -/
structure WLayer where
  rows : Nat
  cols : Nat
  scales : List Nat
  biasF : List Nat
  trits : List Trit
  bias : List Trit
  resid : Bool
deriving DecidableEq

/-- 良构：尺寸装得进 `u32`、非空、各段长度自洽、scale / bias_f32 通过 Rust 同位判定，
且不是残差层（WSP2 无 resid 位，`to_wsp2` 拒绝）。 -/
def WLayer.ok (l : WLayer) : Prop :=
  l.rows < 2 ^ 32 ∧ l.cols < 2 ^ 32 ∧ 0 < l.rows ∧ 0 < l.cols ∧
  l.scales.length = 4 * l.rows ∧ scalesOk l.scales = true ∧
  (l.biasF = [] ∨ l.biasF.length = 4 * l.rows) ∧ biasFOk l.biasF = true ∧
  l.trits.length = l.rows * l.cols ∧ l.bias.length = l.rows ∧ l.resid = false

/-- `flags` bit0：是否有 f32 bias（`bias_f32` 非空）。 -/
def flagByte (l : WLayer) : Nat :=
  if l.biasF = [] then 0 else 1

/-- 每层写出的段序列（按 `to_wsp2` 的顺序），再摊平。
写成段列表是为了让证明能逐段剥，不用跟 `++` 的结合性缠斗。 -/
def encLayerParts (l : WLayer) : List (List Nat) :=
  [leBytes l.rows 4, leBytes l.cols 4, [flagByte l], l.scales,
    if l.biasF = [] then [] else l.biasF, packTrits l.trits, packTrits l.bias]

/-- 与 `to_wsp2` 的每层写出顺序逐段一致。 -/
def encLayer (l : WLayer) : List Nat :=
  (encLayerParts l).flatten

/-- 读版本相关的 flags 字节：v2 消费 1 字节且只允许 0/1；v1 不消费（flags=0）。 -/
def readFlags (version : Nat) (bs : List Nat) : Option (Bool × List Nat) :=
  if version = 2 then
    match takeN 1 bs with
    | none => none
    | some (fb, rest) =>
        let f := fb.headD 0
        if 1 < f then none else some (decide (f = 1), rest)
  else if version = 1 then some (false, bs)
  else none

/-- 与 `from_wsp2` 的每层读入顺序一致；`rest` 原样返回。 -/
def decLayer (version : Nat) (bs : List Nat) : Option (WLayer × List Nat) :=
  match takeN 4 bs with
  | none => none
  | some (rb, r1) =>
    match takeN 4 r1 with
    | none => none
    | some (cb, r2) =>
      let rows := ofLeBytes rb
      let cols := ofLeBytes cb
      if rows = 0 ∨ cols = 0 then none else
      if 4 * rows > r2.length then none else
      match readFlags version r2 with
      | none => none
      | some (hasBF, r3) =>
        match takeN (4 * rows) r3 with
        | none => none
        | some (scales, r4) =>
          if !scalesOk scales then none else
          match (if hasBF then takeN (4 * rows) r4 else some ([], r4)) with
          | none => none
          | some (biasF, r5) =>
            if !biasFOk biasF then none else
            match takeN ((rows * cols + 3) / 4) r5 with
            | none => none
            | some (tb, r6) =>
              match unpackTrits tb (rows * cols) with
              | none => none
              | some trits =>
                match takeN ((rows + 3) / 4) r6 with
                | none => none
                | some (bb, r7) =>
                  match unpackTrits bb rows with
                  | none => none
                  | some bias =>
                    some (⟨rows, cols, scales, biasF, trits, bias, false⟩, r7)

/-- 打包字节数恰好是 `⌈n/4⌉`（`packTrits_length_spec` 的除法形式）。 -/
theorem packTrits_length_eq (xs : List Trit) :
    (packTrits xs).length = (xs.length + 3) / 4 := by
  obtain ⟨h1, h2⟩ := packTrits_length_spec xs
  omega

/-- `flags` 字节永远只落在 `0/1`。 -/
theorem flagByte_le (l : WLayer) : flagByte l ≤ 1 := by
  by_cases hb : l.biasF = [] <;> simp [flagByte, hb]

/-- `flags` 的 bit0 判定：`flagByte = 1` 正好对应 `bias_f32` 非空。 -/
theorem decide_flagByte (l : WLayer) :
    decide (flagByte l = 1) = decide (l.biasF ≠ []) := by
  by_cases hb : l.biasF = [] <;> simp [flagByte, hb]

/-- **单层载荷往返**：把一层编码后接任意 `rest`，解码拿回同一层，`rest` 原样返回。

这一条覆盖 `rows / cols / flags / scales / bias_f32 / trits / bias` 全部字段，
是整文件往返的归纳步。 -/
theorem decLayer_encLayer (l : WLayer) (rest : List Nat) (h : l.ok) :
    decLayer 2 (encLayer l ++ rest) = some (l, rest) := by
  obtain ⟨hrows, hcols, hrowsPos, hcolsPos, hscales, hscalesOk,
    hbiasDisj, hbiasOk, htrits, hbias, hresid⟩ := h
  unfold decLayer encLayer
  simp only [encLayerParts, List.flatten_cons, List.flatten_nil, List.append_nil,
    List.append_assoc]
  rw [takeN_append_self 4 (leBytes l.rows 4) _ (by simp [leBytes_length])]
  try dsimp only []
  rw [takeN_append_self 4 (leBytes l.cols 4) _ (by simp [leBytes_length])]
  try dsimp only []
  simp only [ofLeBytes_leBytes l.rows 4 hrows, ofLeBytes_leBytes l.cols 4 hcols]
  have hpos : ¬ (l.rows = 0 ∨ l.cols = 0) := by omega
  rw [ite_eq_right hpos]
  have hguard : ¬ (4 * l.rows >
      ([flagByte l] ++ (l.scales ++ ((if l.biasF = [] then [] else l.biasF) ++
        (packTrits l.trits ++ (packTrits l.bias ++ rest))))).length) := by
    simp only [List.length_append, List.length_cons, List.length_nil, hscales]
    omega
  rw [ite_eq_right hguard]
  simp only [readFlags, ite_true]
  rw [takeN_append_self 1 [flagByte l] _ (by simp)]
  dsimp only []
  simp [List.headD_cons]
  have hf : ¬ (1 < flagByte l) := by
    have := flagByte_le l
    omega
  simp [ite_eq_right hf]
  cases hbf : l.biasF with
  | nil =>
      have hflag0 : flagByte l = 0 := by simp [flagByte, hbf]
      rw [hflag0]
      simp [hbf, hscalesOk, biasFOk, allChunks]
      rw [takeN_append_self (4 * l.rows) l.scales _ hscales.symm]
      dsimp only []
      simp [hscalesOk]
      rw [show (l.rows * l.cols + 3) / 4 = (packTrits l.trits).length by
        rw [packTrits_length_eq, htrits]]
      rw [takeN_append_self _ (packTrits l.trits) _
        (by rw [packTrits_length_eq, htrits])]
      dsimp only []
      rw [show l.rows * l.cols = l.trits.length from htrits.symm, unpackTrits_packTrits]
      dsimp only []
      rw [takeN_append_self ((l.rows + 3) / 4) (packTrits l.bias) _
        (by rw [packTrits_length_eq, hbias])]
      dsimp only []
      rw [show l.rows = l.bias.length from hbias.symm, unpackTrits_packTrits]
      dsimp only [htrits, hbias]
      cases l
      dsimp only at *
      simp only [hbias, hbf, hresid]
  | cons b bs =>
      have hbiasLen : (b :: bs).length = 4 * l.rows := by
        rcases hbiasDisj with hb | hb
        · simp [hbf] at hb
        · simpa [hbf] using hb
      have hflag1 : flagByte l = 1 := by simp [flagByte, hbf]
      rw [hflag1]
      simp [hbf, hscalesOk]
      rw [takeN_append_self (4 * l.rows) l.scales _ hscales.symm]
      dsimp only []
      simp [hscalesOk]
      rw [show b :: (bs ++ (packTrits l.trits ++ (packTrits l.bias ++ rest)))
          = (b :: bs) ++ (packTrits l.trits ++ (packTrits l.bias ++ rest)) from rfl]
      rw [takeN_append_self (4 * l.rows) (b :: bs) _ hbiasLen.symm]
      dsimp only []
      have hbiasOk' : biasFOk (b :: bs) = true := by simpa [hbf] using hbiasOk
      simp [hbiasOk']
      rw [takeN_append_self ((l.rows * l.cols + 3) / 4) (packTrits l.trits) _
        (by rw [packTrits_length_eq, htrits])]
      dsimp only []
      rw [show l.rows * l.cols = l.trits.length from htrits.symm, unpackTrits_packTrits]
      dsimp only []
      rw [takeN_append_self ((l.rows + 3) / 4) (packTrits l.bias) _
        (by rw [packTrits_length_eq, hbias])]
      dsimp only []
      rw [show l.rows = l.bias.length from hbias.symm, unpackTrits_packTrits]
      dsimp only [htrits, hbias]
      cases l
      dsimp only at *
      simp only [hbias, hbf, hresid]

/-! ## 6. 整文件 WSP2 往返 -/

/-- `WSP2` 的 magic 字节（ASCII `WSP2`）。 -/
def wspMagic : List Nat := [87, 83, 80, 50]

/-- 一个 WSP2 文件。只建模几何与载荷字节，跨层形状由 `WFile.ok` 约束。 -/
structure WFile where
  layers : List WLayer
deriving DecidableEq

/-- 跨层形状：上一层的输出宽度（`rows`）必须等于下一层的输入宽度（`cols`）。

对应 `Net::new` 里的 `layers.windows(2)` 检查（`pair[0].rows != pair[1].cols` 即拒绝）。 -/
def chainOK : List WLayer → Bool
  | [] => true
  | [_] => true
  | a :: b :: t => (a.rows == b.cols) && chainOK (b :: t)

/-- 良构：层数在 `1..=4096`（`from_wsp2` 的 `MAX_LAYERS`）、跨层形状接得上、每层良构。 -/
def WFile.ok (f : WFile) : Prop :=
  f.layers ≠ [] ∧ f.layers.length ≤ 4096 ∧ chainOK f.layers = true ∧
    ∀ l ∈ f.layers, l.ok

/-- 校验和之前的那段载荷。`to_wsp2` 固定写 v2。 -/
def encFileBody (f : WFile) : List Nat :=
  wspMagic ++ [2] ++ leBytes f.layers.length 2 ++ f.layers.flatMap encLayer

/-- 整文件编码：载荷 + FNV-1a（小端 u64）。与 `to_wsp2` 的写出顺序一致。 -/
def encFile (f : WFile) : List Nat :=
  encFileBody f ++ leBytes (fnv (encFileBody f)) 8

/-- 单层写出的 Rust 侧前置检查（`u32` 行/列、非空 bias_f32 长度等于 rows、非残差层）。 -/
def encLayerCheck (l : WLayer) : Bool :=
  decide (l.rows < 2 ^ 32 ∧ l.cols < 2 ^ 32) &&
    (l.biasF == [] || decide (l.biasF.length = 4 * l.rows)) &&
    (l.resid == false)

/-- `to_wsp2` 的编码模型：u16 层数、u32 行列、bias_f32 长度检查后写出 v2 字节。
`to_wsp2` 不检查跨层形状与 `MAX_LAYERS`（那是解码侧/`Net::new` 的职责）。 -/
def toWsp2 (f : WFile) : Option (List Nat) :=
  if 65536 ≤ f.layers.length then none
  else if f.layers.all encLayerCheck then some (encFile f)
  else none

/-- 逐层解码 `n` 层（带版本：v1/v2）。 -/
def decLayers (version : Nat) : Nat → List Nat → Option (List WLayer × List Nat)
  | 0, bs => some ([], bs)
  | n + 1, bs =>
    match decLayer version bs with
    | none => none
    | some (l, rest) =>
      match decLayers version n rest with
      | none => none
      | some (ls, rest') => some (l :: ls, rest')

/-- 整文件解码：长度下限 → 校验和 → magic → 版本 → 层数 → 各层 → 恰好剩校验和 →
跨层形状。校验和/magic/版本三者的检查先后不影响接受/拒绝，只影响错误分类。 -/
def decFile (bs : List Nat) : Option WFile :=
  if bs.length < 4 + 1 + 2 + 8 then none
  else
    match takeN (bs.length - 8) bs with
    | none => none
    | some (body, cksum) =>
      if ofLeBytes cksum ≠ fnv body then none
      else
        match takeN 4 body with
        | none => none
        | some (magic, r1) =>
          if magic ≠ wspMagic then none
          else
            match takeN 1 r1 with
            | none => none
            | some (vb, r2) =>
              let v := vb.headD 0
              if v ≠ 1 ∧ v ≠ 2 then none
              else
                match takeN 2 r2 with
                | none => none
                | some (nb, r3) =>
                  let n := ofLeBytes nb
                  if n = 0 ∨ 4096 < n then none
                  else
                    match decLayers v n r3 with
                    | none => none
                    | some (ls, rest) =>
                      if rest ≠ [] then none
                      else if chainOK ls then some ⟨ls⟩ else none

/-- 逐层解码对 `flatMap encLayer` 的往返（对层列表归纳）。 -/
theorem decLayers_flatMap (ls : List WLayer) (rest : List Nat)
    (h : ∀ l ∈ ls, l.ok) :
    decLayers 2 ls.length (ls.flatMap encLayer ++ rest) = some (ls, rest) := by
  induction ls generalizing rest with
  | nil => simp [decLayers]
  | cons a t ih =>
    simp only [List.flatMap_cons, List.length_cons, List.append_assoc]
    rw [show t.length + 1 = Nat.succ t.length from rfl]
    simp only [decLayers]
    rw [decLayer_encLayer a (t.flatMap encLayer ++ rest) (h a (by simp))]
    simp only []
    rw [ih rest (fun l hl => h l (by simp [hl]))]

/-- **整文件往返**：`decFile` 是 `encFile` 的左逆（`f.ok` 保证层数在 `1..=4096`）。 -/
theorem decFile_encFile (f : WFile) (h : f.ok) :
    decFile (encFile f) = some f := by
  obtain ⟨hne, hlen, hchain, hls⟩ := h
  have h0 : ¬ (f.layers.length = 0) := by
    cases hl : f.layers with
    | nil => exact absurd hl hne
    | cons a t => simp
  have h4096 : ¬ (4096 < f.layers.length) := by omega
  have h16 : f.layers.length < 2 ^ 16 := by omega
  unfold decFile encFile
  rw [ite_eq_right (by
    simp only [List.length_append, encFileBody, wspMagic, leBytes_length,
      List.length_cons, List.length_nil]
    omega)]
  rw [show (encFileBody f ++ leBytes (fnv (encFileBody f)) 8).length - 8
      = (encFileBody f).length from by
    simp only [List.length_append, leBytes_length]; omega]
  rw [takeN_append_self (encFileBody f).length (encFileBody f)
    (leBytes (fnv (encFileBody f)) 8) rfl]
  dsimp only []
  rw [ofLeBytes_leBytes (fnv (encFileBody f)) 8 (fnv_lt _)]
  simp only [ne_eq, not_true_eq_false, Bool.false_eq_true, ite_false]
  simp only [encFileBody, List.append_assoc]
  rw [takeN_append_self 4 wspMagic
    ([2] ++ (leBytes f.layers.length 2 ++ f.layers.flatMap encLayer))
    (by simp [wspMagic])]
  dsimp only []
  simp only [ne_eq, not_true_eq_false, ite_false]
  rw [takeN_append_self 1 [2] (leBytes f.layers.length 2 ++ f.layers.flatMap encLayer)
    (by simp)]
  dsimp only []
  simp only [List.headD_cons, Nat.reduceEqDiff, not_true_eq_false, Bool.false_eq_true,
    and_false, ite_false]
  rw [takeN_append_self 2 (leBytes f.layers.length 2) (f.layers.flatMap encLayer)
    (leBytes_length _ 2).symm]
  dsimp only []
  simp only [ofLeBytes_leBytes f.layers.length 2 h16]
  simp only [h0, h4096, false_or, ite_false]
  have hd := decLayers_flatMap f.layers [] hls
  simp only [List.append_nil] at hd
  rw [hd]
  dsimp only []
  simp [hchain]

/-- **负结果**：校验和不符的文件被拒绝（`ck` 必须是 8 字节）。 -/
theorem decFile_bad_checksum (body ck : List Nat) (hck : ck.length = 8)
    (h : ofLeBytes ck ≠ fnv body) (hlen : 15 ≤ (body ++ ck).length) :
    decFile (body ++ ck) = none := by
  unfold decFile
  rw [ite_eq_right (by omega)]
  rw [show (body ++ ck).length - 8 = body.length from by
    simp only [List.length_append, hck]; omega]
  rw [takeN_append_self body.length body ck rfl]
  dsimp only []
  rw [ite_eq_left h]

/-- **负结果**：magic 不符的文件被拒绝（即使校验和自洽）。 -/
theorem decFile_bad_magic (magic rest ck : List Nat) (hck : ck.length = 8)
    (hm : magic.length = 4) (hne : magic ≠ wspMagic)
    (hsum : ofLeBytes ck = fnv (magic ++ rest))
    (hlen : 15 ≤ (magic ++ rest ++ ck).length) :
    decFile (magic ++ rest ++ ck) = none := by
  have hlen' : ¬ ((magic ++ rest ++ ck).length < 15) := by omega
  unfold decFile
  rw [ite_eq_right hlen']
  rw [show (magic ++ rest ++ ck).length - 8 = (magic ++ rest).length from by
    simp only [List.length_append, hck]; omega]
  rw [takeN_append_self (magic ++ rest).length (magic ++ rest) ck rfl]
  dsimp only []
  rw [hsum]
  simp only [ne_eq, not_true_eq_false, Bool.false_eq_true, ite_false]
  rw [takeN_append_self 4 magic rest hm.symm]
  dsimp only []
  rw [ite_eq_left hne]

/-- **负结果**：版本不是 1/2 的文件直接拒绝（即使 magic 与校验和都正确）；
v3 不再被接受。 -/
theorem decFile_bad_version (version : Nat) (rest ck : List Nat) (hck : ck.length = 8)
    (hver : version ≠ 1 ∧ version ≠ 2)
    (hsum : ofLeBytes ck = fnv (wspMagic ++ [version] ++ rest))
    (hlen : 15 ≤ (wspMagic ++ [version] ++ rest ++ ck).length) :
    decFile (wspMagic ++ [version] ++ rest ++ ck) = none := by
  have hlen' : ¬ ((wspMagic ++ [version] ++ rest ++ ck).length < 15) := by omega
  unfold decFile
  rw [ite_eq_right hlen']
  rw [show (wspMagic ++ [version] ++ rest ++ ck).length - 8
      = (wspMagic ++ [version] ++ rest).length from by
    simp only [List.length_append, hck]; omega]
  rw [takeN_append_self (wspMagic ++ [version] ++ rest).length
    (wspMagic ++ [version] ++ rest) ck rfl]
  dsimp only []
  rw [hsum]
  simp only [ne_eq, not_true_eq_false, Bool.false_eq_true, ite_false]
  simp only [List.append_assoc]
  rw [takeN_append_self 4 wspMagic ([version] ++ rest) (by simp [wspMagic])]
  dsimp only []
  simp only [ne_eq, not_true_eq_false, ite_false]
  rw [takeN_append_self 1 [version] rest (by simp)]
  dsimp only []
  simp [List.headD_cons, hver.1, hver.2]

/-- 通用辅助：良构层满足 `to_wsp2` 写前检查。 -/
theorem encLayerCheck_ok (l : WLayer) (h : l.ok) : encLayerCheck l = true := by
  obtain ⟨hrows, hcols, _hrpos, _hcpos, _hsc, _hsok, hbdisj, _hbok, _ht, _hb, hres⟩ := h
  have hdim : decide (l.rows < 2 ^ 32 ∧ l.cols < 2 ^ 32) = true := by simp [hrows, hcols]
  simp [encLayerCheck, hdim, hres]
  exact hbdisj

/-- `to_wsp2` 在良构文件上成功并写出与 `encFile` 相同的字节。 -/
theorem toWsp2_encFile (f : WFile) (h : f.ok) :
    toWsp2 f = some (encFile f) := by
  obtain ⟨_hne, hlen, _hchain, hls⟩ := h
  unfold toWsp2
  have hlt : ¬ (65536 ≤ f.layers.length) := by omega
  rw [ite_eq_right hlt]
  have hall : f.layers.all encLayerCheck = true := by
    rw [List.all_eq_true]
    intro l hl
    exact encLayerCheck_ok l (hls l hl)
  simp [hall]

/-! ## 7. 字节级锚点：模型 vs 实现 -/

/-- XOR 网（scale 全 1.0，无 bias_f32），与 `examples/program_xor.rs` 同权重。

`to_wsp2` 写出的 49 字节见 `encFile_xorFile`；这是**实现**的字节，
不是本文件算出来的。 -/
def xorFile : WFile :=
  ⟨[⟨2, 2, [0, 0, 128, 63, 0, 0, 128, 63], [],
      [.False, .False, .False, .False], [.False, .True], false⟩,
    ⟨1, 2, [0, 0, 128, 63], [], [.False, .True], [.False], false⟩]⟩

theorem xorLayer0_ok :
    (⟨2, 2, [0, 0, 128, 63, 0, 0, 128, 63], [],
      ([.False, .False, .False, .False] : List Trit), [.False, .True], false⟩ : WLayer).ok := by
  refine ⟨by decide, by decide, by decide, by decide, by decide, by decide,
    Or.inl rfl, by decide, by decide, by decide, by decide⟩

theorem xorLayer1_ok :
    (⟨1, 2, [0, 0, 128, 63], [],
      ([.False, .True] : List Trit), [.False], false⟩ : WLayer).ok := by
  refine ⟨by decide, by decide, by decide, by decide, by decide, by decide,
    Or.inl rfl, by decide, by decide, by decide, by decide⟩

theorem xorFile_ok : xorFile.ok := by
  refine ⟨by simp [xorFile], by decide, by decide, ?_⟩
  intro l hl
  simp [xorFile] at hl
  rcases hl with rfl | rfl
  · exact xorLayer0_ok
  · exact xorLayer1_ok

set_option maxRecDepth 100000

/-- **字节级锚点**：Lean 模型算出的整文件字节，逐字节等于 Rust `to_wsp2` 的实测输出。

实测方法（`crates/trit-wspace`）：构造同权重的 `Net`，`to_wsp2(&net)` 打印
`bytes.iter()`，得到下面这 49 个数。模型这边 `encFile` 是独立算的（`by decide`
走内核），两边对不上就编译失败。 -/
theorem encFile_xorFile :
    encFile xorFile =
      [87, 83, 80, 50, 2, 2, 0, 2, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 128, 63,
        0, 8, 1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 63, 8, 0, 203, 41, 192, 7, 152, 97,
        130, 46] := by decide

/-- 实现写出的字节，模型解回来还是同一台网（由 `decFile_encFile` + 上一条直接得到）。 -/
theorem decFile_xorFile : decFile (encFile xorFile) = some xorFile :=
  decFile_encFile xorFile xorFile_ok

/-- 单层带 `bias_f32` 的 2×2 网：flags = bit0，v2 载荷。 -/
def biasFFile : WFile :=
  ⟨[⟨2, 2, [0, 0, 128, 63, 0, 0, 128, 63],
      [0, 0, 0, 63, 0, 0, 64, 64],
      [.True, .False, .Unknown, .True], [.True, .False], false⟩]⟩

theorem biasFFile_ok : biasFFile.ok := by
  refine ⟨by simp [biasFFile], by decide, by decide, ?_⟩
  intro l hl
  simp [biasFFile] at hl
  subst hl
  refine ⟨by decide, by decide, by decide, by decide, by decide, by decide,
    Or.inr (by decide), by decide, by decide, by decide, by decide⟩

theorem decFile_biasFFile : decFile (encFile biasFFile) = some biasFFile :=
  decFile_encFile biasFFile biasFFile_ok

theorem toWsp2_biasFFile : toWsp2 biasFFile = some (encFile biasFFile) :=
  toWsp2_encFile biasFFile biasFFile_ok

/-- 形状接不上的两层文件：`2→2` 之后接 `1→3`（`2 ≠ 3`）。

`to_wsp2` 写得出（写出侧不查跨层形状），`Net::new` 会在解码末尾拒绝——这就是
`from_wsp2` 里 `Net::new` 那条 `Error::Shape` 的模型对应物。 -/
def illShaped : WFile :=
  ⟨[⟨2, 2, [0, 0, 128, 63, 0, 0, 128, 63], [],
      [.False, .False, .False, .False], [.False, .True], false⟩,
    ⟨1, 3, [0, 0, 128, 63], [], [.False, .True, .False], [.False], false⟩]⟩

theorem illShaped_chain_false : chainOK illShaped.layers = false := by decide

/-- **负结果**：形状接不上的文件，magic 与校验和都对也照样拒绝。 -/
theorem decFile_illShaped : decFile (encFile illShaped) = none := by decide

/-- 残差层文件：WSP2 没有 resid 位，`to_wsp2` 必须拒绝。 -/
def residualFile : WFile :=
  ⟨[⟨2, 2, [0, 0, 128, 63, 0, 0, 128, 63], [],
      [.False, .False, .False, .False], [.False, .True], true⟩]⟩

theorem toWsp2_residualFile : toWsp2 residualFile = none := by decide

end WSP
-- @proof-triple positive: decFile_encFile
-- @proof-triple negative: decFile_bad_checksum
-- @proof-triple hardened: toWsp2_encFile

end TritFormal