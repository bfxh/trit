/-
trit-formal / WSPWire.lean

WSP2 **整文件**编解码往返（`crates/trit-wspace/src/wsp2.rs` + `wsp2/write.rs` +
`wsp2/bytes.rs`）。

WSPPack 证的是 2-bit 打包那一步；本文件往上一层，把线格式整体接上：

```text
"WSP2" | version u8 | nlayers u16
每层： rows u32 | cols u32 | flags u8 | scales(4·rows) | [bias_f32(4·rows)]
       | trits 2bit(⌈rows·cols/4⌉) | bias 2bit(⌈rows/4⌉)
末尾： fnv1a(payload) u64

`flags`：bit0 = `bias_f32`，bit1 = `resid`（v3）；没有 bit1 的网络仍写 v2。
```

证的是五条：

- `ofLeBytes_leBytes`：小端 `k` 字节解码是编码的左逆（`n < 256^k`）；
- `decLayer_encLayer` ★：**单层载荷往返**，且不吃掉后面的字节（`rest` 原样返回）——
  这条覆盖 `rows/cols/flags/scales/biasf/trits/bias` 全部字段，`flags` 的 bit0/bit1 都还原；
- `decLayers_flatMap` / `decFile_encFile` ★：**整文件往返**——magic、版本、层数、
  逐层载荷、校验和全对得上；
- `encFile_xorFile` ★：**v2 字节级锚点**——`to_wsp2` 对 XOR 网写出的 49 字节，
  与 `encFile` 独立算出的字节逐个相同（`by decide` 走内核）；`decFile_xorFile`
  再把实现字节解回同一台网。`scripts/wsp_lean_align.py` 每次 CI 重跑这条比对；
- `encFile_residFile` ★：**v3 字节级锚点**——带残差跳连的网写版本 3、`flags = 2`，
  34 字节与 Rust `to_wsp2` 实测输出逐字节相同；`decFile_residFile` 解回同一台网。

负结果（与正结果同样是结论，本仓规矩）：

- `leBytes_lt` / `ofLeBytes_lt`：字节流每个字节都 < 256，解码值受 `256^k` 约束；
- `fnv_lt`：FNV-1a 结果恒 < 2^64（Rust 侧是 `u64` 回绕乘）；
- `decFile_bad_magic` / `decFile_bad_checksum`：magic 不符、校验和不符都拒绝；
- `decFile_illShaped`：跨层形状接不上（`2→2` 后接 `1→3`）也拒绝——对应 `Net::new`
  的 `Error::Shape`，且 `to_wsp2` 写得出这种文件（写出侧不查形状）；
- `decFile_v2_rejects_resid`：把带 `flags` bit1 的层强行塞进 v2，版本检查拒绝——
  v2 只允许 bit0，`resid` 必须升到 v3。

建模取舍（与 Rust 的差异，逐条登记在 lean/README §8）：

- 错误类型塌缩成 `Option`：本文件只关心"接受/拒绝"，不区分 `Error::Wire` 的文案；
- `scale` / `bias_f32` 按**4 字节原样**建模（`List Nat`），`f32` 与 `u32` 的位等价由
  Rust 标准库保证，不在核心里重证；
- 版本建模 v2/v3：v3 允许 `flags` bit0|bit1，v2 只允许 bit0；`from_wsp2` 还接受 v1
  （无 `flags` 字节），那条分支不在模型里；
- 解码先读完全部层、最后用 `versionOK` 按版本拒绝非法 `resid`——Rust 在读层前就看版本；
  两者对"接受/拒绝"等价，但错误发生的时机不建模；
- 分配护栏（`rows.saturating_mul(4) > 剩余字节`）只在解码路径**检查**，
  不证明它挡住了多少内存；层数上限 `1..=4096` 则进了 `WFile.ok`。

零依赖：只用 Lean 核心库。
-/

import TritFormal.WSPPack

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

theorem foldl_fnvStep_lt : ∀ (bs : List Nat) (acc : Nat), acc < 2 ^ 64 →
    bs.foldl fnvStep acc < 2 ^ 64
  | [], _, h => h
  | b :: bs, acc, _ => foldl_fnvStep_lt bs (fnvStep acc b) (fnvStep_lt acc b)

/-- 校验和恒 < 2^64（Rust 侧是 `u64`）。 -/
theorem fnv_lt (bs : List Nat) : fnv bs < 2 ^ 64 := by
  unfold fnv
  exact foldl_fnvStep_lt bs 14695981039346656037 (by decide)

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

/-! ## 4. 单层载荷 -/

/-- 一层在线上要写的东西。`scales` / `biasF` 按 4 字节原样存（`f32` 的位）。 -/
structure WLayer where
  rows : Nat
  cols : Nat
  hasBiasF : Bool
  resid : Bool
  scales : List Nat
  biasF : List Nat
  trits : List Trit
  bias : List Trit

/-- 良构：尺寸装得进 `u32`、非空、各段长度自洽。
Rust 的 `Layer::with_scales` / `to_wsp2` 在构造期拒绝的就是这些。 -/
def WLayer.ok (l : WLayer) : Prop :=
  l.rows < 2 ^ 32 ∧ l.cols < 2 ^ 32 ∧ 0 < l.rows ∧ 0 < l.cols ∧
  l.scales.length = 4 * l.rows ∧
  (l.hasBiasF = true → l.biasF.length = 4 * l.rows) ∧
  (l.hasBiasF = false → l.biasF = []) ∧
  l.trits.length = l.rows * l.cols ∧
  l.bias.length = l.rows

/-- `flags` bit0：是否有 f32 bias。 -/
def hasBiasFFlag (f : Nat) : Bool := decide (f % 2 = 1)

/-- `flags` bit1：是否残差跳连（WSP2 v3）。 -/
def hasResidFlag (f : Nat) : Bool := decide (2 ≤ f)

/-- `flags` 字节：bit0 = `bias_f32`，bit1 = `resid`（WSP2 v3）。 -/
def flagByte (l : WLayer) : Nat :=
  (if l.hasBiasF then 1 else 0) + (if l.resid then 2 else 0)

/-- 每层写出的段序列（按 `to_wsp2` 的顺序），再摊平。
写成段列表是为了让证明能逐段剥，不用跟 `++` 的结合性缠斗。 -/
def encLayerParts (l : WLayer) : List (List Nat) :=
  [leBytes l.rows 4, leBytes l.cols 4, [flagByte l], l.scales,
    if l.hasBiasF then l.biasF else [], packTrits l.trits, packTrits l.bias]

/-- 与 `to_wsp2` 的每层写出顺序逐段一致。 -/
def encLayer (l : WLayer) : List Nat :=
  (encLayerParts l).flatten

/-- 与 `from_wsp2` 的每层读入顺序一致；`rest` 原样返回。 -/
def decLayer (bs : List Nat) : Option (WLayer × List Nat) :=
  match takeN 4 bs with
  | none => none
  | some (rb, r1) =>
    match takeN 4 r1 with
    | none => none
    | some (cb, r2) =>
      match takeN 1 r2 with
      | none => none
      | some (fb, r3) =>
        let f := fb.headD 0
        if 3 < f then none else
        match takeN (4 * ofLeBytes rb) r3 with
        | none => none
        | some (scales, r4) =>
          match (if hasBiasFFlag f then takeN (4 * ofLeBytes rb) r4 else some ([], r4)) with
          | none => none
          | some (biasF, r5) =>
            match takeN ((ofLeBytes rb * ofLeBytes cb + 3) / 4) r5 with
            | none => none
            | some (tb, r6) =>
              match unpackTrits tb (ofLeBytes rb * ofLeBytes cb) with
              | none => none
              | some trits =>
                match takeN ((ofLeBytes rb + 3) / 4) r6 with
                | none => none
                | some (bb, r7) =>
                  match unpackTrits bb (ofLeBytes rb) with
                  | none => none
                  | some bias =>
                    some (⟨ofLeBytes rb, ofLeBytes cb, hasBiasFFlag f,
                      hasResidFlag f, scales, biasF, trits, bias⟩, r7)

/-- 打包字节数恰好是 `⌈n/4⌉`（`packTrits_length_spec` 的除法形式）。 -/
theorem packTrits_length_eq (xs : List Trit) :
    (packTrits xs).length = (xs.length + 3) / 4 := by
  obtain ⟨h1, h2⟩ := packTrits_length_spec xs
  omega

/-- 解码出的 `f = 1` 判定与原来的 `Bool` 一致（`flags` 位还原）。 -/
theorem decide_flag (b : Bool) : decide (((if b then 1 else 0) : Nat) = 1) = b := by
  cases b <;> rfl

/-- `flags` 字节永远落在 `0..=3`（v3 只允许 bit0|bit1）。 -/
theorem flagByte_lt (l : WLayer) : flagByte l ≤ 3 := by
  cases hb : l.hasBiasF <;> cases hr : l.resid <;> simp [flagByte, hb, hr]

/-- `flags` 的 bit0 解码回 `hasBiasF`。 -/
theorem hasBiasFFlag_flagByte (l : WLayer) :
    hasBiasFFlag (flagByte l) = l.hasBiasF := by
  cases hb : l.hasBiasF <;> cases hr : l.resid <;> simp [hasBiasFFlag, flagByte, hb, hr]

/-- `flags` 的 bit1 解码回 `resid`。 -/
theorem hasResidFlag_flagByte (l : WLayer) :
    hasResidFlag (flagByte l) = l.resid := by
  cases hb : l.hasBiasF <;> cases hr : l.resid <;> simp [hasResidFlag, flagByte, hb, hr]

/-- **单层载荷往返**：把一层编码后接任意 `rest`，解码拿回同一层，`rest` 原样返回。

这一条覆盖 `rows / cols / flags / scales / bias_f32 / trits / bias` 全部字段，
是整文件往返的归纳步。 -/
theorem decLayer_encLayer (l : WLayer) (rest : List Nat) (h : l.ok) :
    decLayer (encLayer l ++ rest) = some (l, rest) := by
  obtain ⟨hrows, hcols, hrowsPos, hcolsPos, hscales, hbiasF, hbiasF0, htrits, hbias⟩ := h
  unfold decLayer encLayer
  simp only [encLayerParts, List.flatten_cons, List.flatten_nil, List.append_nil,
    List.append_assoc]
  rw [takeN_append_self 4 (leBytes l.rows 4) _ (by simp [leBytes_length])]
  try dsimp only []
  rw [takeN_append_self 4 (leBytes l.cols 4) _ (by simp [leBytes_length])]
  try dsimp only []
  rw [takeN_append_self 1 [flagByte l] _ (by simp)]
  try dsimp only []
  simp only [ofLeBytes_leBytes l.rows 4 hrows, ofLeBytes_leBytes l.cols 4 hcols,
    List.headD_cons, hasBiasFFlag_flagByte, hasResidFlag_flagByte]
  have hf : ¬ (3 < flagByte l) := by
    have := flagByte_lt l
    omega
  rw [ite_eq_right hf]
  cases hb : l.hasBiasF
  · simp only [Bool.false_eq_true, ite_false, List.nil_append]
    try dsimp only []
    rw [takeN_append_self (4 * l.rows) l.scales _ hscales.symm]
    try dsimp only []
    rw [takeN_append_self ((l.rows * l.cols + 3) / 4) (packTrits l.trits) _ (by
      rw [packTrits_length_eq, htrits])]
    try dsimp only []
    rw [show l.rows * l.cols = l.trits.length from htrits.symm, unpackTrits_packTrits]
    try dsimp only []
    rw [takeN_append_self ((l.rows + 3) / 4) (packTrits l.bias) _ (by
      rw [packTrits_length_eq, hbias])]
    try dsimp only []
    rw [show l.rows = l.bias.length from hbias.symm, unpackTrits_packTrits]
    dsimp only [htrits, hbias]
    cases l; simp_all
  · simp only [ite_true]
    try dsimp only []
    rw [takeN_append_self (4 * l.rows) l.scales _ hscales.symm]
    try dsimp only []
    rw [takeN_append_self (4 * l.rows) l.biasF _ (by rw [hbiasF hb])]
    try dsimp only []
    rw [takeN_append_self ((l.rows * l.cols + 3) / 4) (packTrits l.trits) _ (by
      rw [packTrits_length_eq, htrits])]
    try dsimp only []
    rw [show l.rows * l.cols = l.trits.length from htrits.symm, unpackTrits_packTrits]
    try dsimp only []
    rw [takeN_append_self ((l.rows + 3) / 4) (packTrits l.bias) _ (by
      rw [packTrits_length_eq, hbias])]
    try dsimp only []
    rw [show l.rows = l.bias.length from hbias.symm, unpackTrits_packTrits]
    dsimp only [htrits, hbias]
    cases l; simp_all

/-! ## 4. 整文件 WSP2 往返 -/

/-- `WSP2` 的 magic 字节（ASCII `WSP2`）。 -/
def wspMagic : List Nat := [87, 83, 80, 50]

/-- 一个 WSP2 文件。只建模几何与载荷字节，不建模 `Net` 的跨层形状约束。 -/
structure WFile where
  layers : List WLayer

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

/-- 任一层带残差跳连：决定整文件写 v2 还是 v3。 -/
def anyResid : List WLayer → Bool
  | [] => false
  | l :: t => l.resid || anyResid t

/-- 写出侧选版本：有跳连写 3，否则写 2（与 `wsp2::flag::file_version` 一致）。 -/
def versionOf (f : WFile) : Nat :=
  if anyResid f.layers then 3 else 2

/-- 解码侧版本检查：v2 不允许 resid 位，v3 允许；其它版本拒绝。 -/
def versionOK (v : Nat) (ls : List WLayer) : Bool :=
  if v = 2 then !(anyResid ls) else v = 3

/-- 校验和之前的那段载荷（指定版本；`encFileBody` 用 `versionOf` 选版本）。 -/
def encFileBodyAt (version : Nat) (f : WFile) : List Nat :=
  wspMagic ++ [version] ++ leBytes f.layers.length 2 ++ f.layers.flatMap encLayer

/-- 校验和之前的那段载荷。 -/
def encFileBody (f : WFile) : List Nat :=
  encFileBodyAt (versionOf f) f

/-- 整文件编码：载荷 + FNV-1a（小端 u64）。与 `to_wsp2` 的写出顺序一致。 -/
def encFileAt (version : Nat) (f : WFile) : List Nat :=
  encFileBodyAt version f ++ leBytes (fnv (encFileBodyAt version f)) 8

/-- 整文件编码：自动选 v2/v3。 -/
def encFile (f : WFile) : List Nat :=
  encFileAt (versionOf f) f

/-- 逐层解码 `n` 层。 -/
def decLayers : Nat → List Nat → Option (List WLayer × List Nat)
  | 0, bs => some ([], bs)
  | n + 1, bs =>
    match decLayer bs with
    | none => none
    | some (l, rest) =>
      match decLayers n rest with
      | none => none
      | some (ls, rest') => some (l :: ls, rest')

/-- 整文件解码：长度下限 → 校验和 → magic → 版本 → 层数 → 各层 → 尾部恰好用尽。 -/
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
              match takeN 2 r2 with
              | none => none
              | some (nb, r3) =>
                if ofLeBytes nb = 0 ∨ 4096 < ofLeBytes nb then none
                else
                  match decLayers (ofLeBytes nb) r3 with
                  | none => none
                  | some (ls, rest) =>
                    if versionOK v ls then
                      if rest ≠ [] then none else if chainOK ls then some ⟨ls⟩ else none
                    else none

/-- 逐层解码对 `flatMap encLayer` 的往返（对层列表归纳）。 -/
theorem decLayers_flatMap (ls : List WLayer) (rest : List Nat)
    (h : ∀ l ∈ ls, l.ok) :
    decLayers ls.length (ls.flatMap encLayer ++ rest) = some (ls, rest) := by
  induction ls generalizing rest with
  | nil => simp [decLayers]
  | cons a t ih =>
    simp only [List.flatMap_cons, List.length_cons, List.append_assoc]
    rw [show t.length + 1 = Nat.succ t.length from rfl]
    simp only [decLayers]
    rw [decLayer_encLayer a (t.flatMap encLayer ++ rest) (h a (by simp))]
    simp only []
    rw [ih rest (fun l hl => h l (by simp [hl]))]

/-- 自动选出的版本一定通过解码侧版本检查。 -/
theorem versionOK_versionOf (f : WFile) :
    versionOK (versionOf f) f.layers = true := by
  unfold versionOf versionOK
  split <;> simp_all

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
    simp only [encFileAt, encFileBodyAt, wspMagic, List.length_append, leBytes_length,
      List.length_cons, List.length_nil]
    omega)]
  rw [show (encFileAt (versionOf f) f).length - 8
      = (encFileBodyAt (versionOf f) f).length from by
    simp only [encFileAt, List.length_append, leBytes_length]; omega]
  simp only [encFileAt]
  rw [takeN_append_self (encFileBodyAt (versionOf f) f).length
    (encFileBodyAt (versionOf f) f) (leBytes (fnv (encFileBodyAt (versionOf f) f)) 8)
    (by simp)]
  simp only []
  rw [ofLeBytes_leBytes (fnv (encFileBodyAt (versionOf f) f)) 8 (fnv_lt _)]
  simp only [ne_eq, not_true_eq_false, ite_false, encFileBodyAt, List.append_assoc]
  rw [takeN_append_self 4 wspMagic _ (by simp [wspMagic])]
  simp only []
  simp only [not_true_eq_false, ite_false]
  rw [takeN_append_self 1 [versionOf f] _ (by simp)]
  simp only [List.headD_cons]
  rw [takeN_append_self 2 (leBytes f.layers.length 2) _ (leBytes_length _ 2).symm]
  simp only [ofLeBytes_leBytes f.layers.length 2 h16]
  simp only [h0, h4096, false_or, ite_false]
  rw [← List.append_nil (f.layers.flatMap encLayer)]
  rw [decLayers_flatMap f.layers [] hls]
  simp only []
  rw [versionOK_versionOf f]
  simp only [not_true_eq_false, ite_false]
  rw [hchain]
  simp

/-- **负结果**：校验和不符的文件被拒绝（`ck` 必须是 8 字节）。 -/
theorem decFile_bad_checksum (body ck : List Nat) (hck : ck.length = 8)
    (h : ofLeBytes ck ≠ fnv body) (hlen : 15 ≤ (body ++ ck).length) :
    decFile (body ++ ck) = none := by
  unfold decFile
  rw [ite_eq_right (by omega)]
  rw [show (body ++ ck).length - 8 = body.length from by
    simp only [List.length_append, hck]; omega]
  rw [takeN_append_self body.length body ck rfl]
  simp only []
  rw [ite_eq_left h]

/-- **负结果**：magic 不符的文件被拒绝（即使校验和自洽）。 -/
theorem decFile_bad_magic (magic rest ck : List Nat) (hck : ck.length = 8)
    (hm : magic.length = 4) (hne : magic ≠ wspMagic)
    (hsum : ofLeBytes ck = fnv (magic ++ rest))
    (hlen : 15 ≤ (magic ++ rest ++ ck).length) :
    decFile (magic ++ rest ++ ck) = none := by
  unfold decFile
  rw [ite_eq_right (by omega)]
  rw [show (magic ++ rest ++ ck).length - 8 = (magic ++ rest).length from by
    simp only [List.length_append, hck]; omega]
  rw [takeN_append_self (magic ++ rest).length (magic ++ rest) ck rfl]
  simp only []
  rw [hsum]
  simp only [ne_eq, not_true_eq_false, ite_false]
  rw [takeN_append_self 4 magic rest hm.symm]
  simp only []
  rw [ite_eq_left hne]

/-! ## 5. 字节级锚点：模型 vs 实现 -/

/-- `examples/program_xor.rs` 里那台 XOR 网（scale 全 1.0，无 bias_f32）。

`to_wsp2` 写出来的 49 字节见 `encFile_xorFile`；这是**实现**的字节，
不是本文件算出来的。 -/
def xorFile : WFile :=
  ⟨[⟨2, 2, false, false, [0, 0, 128, 63, 0, 0, 128, 63], [],
      [.False, .False, .False, .False], [.False, .True]⟩,
    ⟨1, 2, false, false, [0, 0, 128, 63], [], [.False, .True], [.False]⟩]⟩

theorem xorFile_ok : xorFile.ok := by simp [WFile.ok, WLayer.ok, chainOK, xorFile]

set_option maxRecDepth 100000

/-- **字节级锚点**：Lean 模型算出的整文件字节，逐字节等于 Rust `to_wsp2` 的实测输出。

实测方法（`crates/trit-wspace`，探针用后即删）：构造同权重的 `Net`，
`to_wsp2(&net)` 打印 `bytes.iter()`，得到下面这 49 个数。
模型这边 `encFile` 是独立算的（`by decide` 走内核），两边对不上就编译失败。 -/
theorem encFile_xorFile :
    encFile xorFile =
      [87, 83, 80, 50, 2, 2, 0, 2, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 128, 63,
        0, 8, 1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 63, 8, 0, 203, 41, 192, 7, 152, 97,
        130, 46] := by decide

/-- 实现写出的字节，模型解回来还是同一台网（由 `decFile_encFile` + 上一条直接得到）。 -/
theorem decFile_xorFile : decFile (encFile xorFile) = some xorFile :=
  decFile_encFile xorFile xorFile_ok

/-- 单层 2×2 残差跳连网，与 `WSPSkip.lean` 的夹具同权重；走 WSP2 **v3**（flags bit1）。 -/
def residFile : WFile :=
  ⟨[⟨2, 2, false, true, [0, 0, 128, 63, 0, 0, 128, 63], [],
      [.True, .True, .Unknown, .False], [.False, .True]⟩]⟩

theorem residFile_ok : residFile.ok := by
  simp [WFile.ok, WLayer.ok, chainOK, residFile]

/-- **v3 字节级锚点**：模型算出的字节逐字节等于 Rust `to_wsp2` 的实测输出
（版本字节 3、flags 2、末尾 FNV 均一致）。 -/
theorem encFile_residFile :
    encFile residFile =
      [87, 83, 80, 50, 3, 1, 0, 2, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 128, 63, 0, 0, 128, 63,
        26, 8, 185, 248, 226, 118, 65, 78, 107, 215] := by decide

/-- v3 解回来还是同一台残差网。 -/
theorem decFile_residFile : decFile (encFile residFile) = some residFile :=
  decFile_encFile residFile residFile_ok

/-- **负结果**：把带 resid 位的层强行塞进 v2 文件，版本检查必须拒绝
（`flags = 2` 在 v2 里非法）。 -/
theorem decFile_v2_rejects_resid :
    decFile (encFileAt 2 residFile) = none := by decide

/-- 形状接不上的两层文件：`2→2` 之后接 `1→3`（`2 ≠ 3`）。

`to_wsp2` 能写出来（写出侧不查跨层形状），`Net::new` 会在解码末尾拒绝——这就是
`from_wsp2` 里 `Net::new` 那条 `Error::Shape` 的模型对应物。 -/
def illShaped : WFile :=
  ⟨[⟨2, 2, false, false, [0, 0, 128, 63, 0, 0, 128, 63], [],
      [.False, .False, .False, .False], [.False, .True]⟩,
    ⟨1, 3, false, false, [0, 0, 128, 63], [], [.False, .True, .False], [.False]⟩]⟩

theorem illShaped_chain_false : chainOK illShaped.layers = false := by decide

/-- **负结果**：形状接不上的文件，magic 与校验和都对也照样拒绝。 -/
theorem decFile_illShaped : decFile (encFile illShaped) = none := by decide

end WSP
end TritFormal