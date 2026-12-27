/-
trit-formal / WSPChecksum.lean

`wsp2` 编码的**单射性**与 FNV-1a 校验和的**单字节敏感性**。

两条结论分开说清楚，避免把"弱性质"说成"抗碰撞"：

1. `encFile_injective`：`decFile` 是 `encFile` 的左逆，所以在 `ok` 的文件上编码是单射
   （两个不同的合法文件不可能编码出同一串字节）。
2. `fnv_ne_of_single_byte`：**同一前缀、同一后缀、只有一个字节不同**的两条消息，
   FNV-1a 校验和必不相同。这不是"抗碰撞"——它对多字节协同改动没有保证
   （FNV 本来就不是密码学哈希），只证工程断言"改一个字节会被查出来"。

证明骨架（三步，全部在 Nat 上）：

- `xor_right_cancel`：`a ⊕ b = a ⊕ c → b = c`（XOR 在任一参数上可消去）；
- `eq_of_dvd_sub_mul`：`P` 是奇数，`gcd(2^64, P) = 1`，所以 `2^64 ∣ (y-x)*P` 可约成
  `2^64 ∣ (y-x)`；再配 `y-x < 2^64` 得 `x = y`；
- `xor_mul_mod_inj` / `foldl_fnvStep_ne`：单步状态在该字节上可逆、且差异沿后缀传播。

所有定理零 `Classical.choice`。
-/

import Init.Data.Nat.Coprime
import TritFormal.WSPWire
import Init.RCases
import Init.Omega

set_option maxRecDepth 100000

-- 证明里保留与 Rust 侧签名一一对应的假设名，即便个别在构造项中被省略。
set_option linter.unusedVariables false

namespace TritFormal
namespace WSP
namespace Wire

/-! ## 1. 与 `fnv` 定义对齐的常量 -/

/-- FNV-1a 的模数 `2^64`。 -/
def fnvMod : Nat := 18446744073709551616

/-- FNV-1a 的乘数（奇数）。 -/
def fnvPrime : Nat := 1099511628211

/-- FNV-1a 的初值 `0xcbf29ce484222325`。 -/
def fnvInit : Nat := 14695981039346656037

theorem fnvMod_eq : fnvMod = 2 ^ 64 := by decide

theorem fnvPrime_coprime : Nat.Coprime fnvMod fnvPrime := by decide

theorem fnvInit_lt : fnvInit < fnvMod := by decide

theorem fnvStep_eq (h b : Nat) :
    fnvStep h b = ((h ^^^ b) * fnvPrime) % fnvMod := by
  simp [fnvStep, fnvMod, fnvPrime]

theorem fnv_eq (bs : List Nat) : fnv bs = bs.foldl fnvStep fnvInit := by
  simp [fnv, fnvInit]

/-! ## 2. XOR 可消去 -/

/-- XOR 在左参数上可消去。 -/
theorem xor_right_cancel (a b c : Nat) (h : a ^^^ b = a ^^^ c) : b = c := by
  have h2 : a ^^^ (a ^^^ b) = a ^^^ (a ^^^ c) := by rw [h]
  rw [← Nat.xor_assoc, ← Nat.xor_assoc] at h2
  simp only [Nat.xor_self, Nat.zero_xor] at h2
  exact h2

/-! ## 3. 乘奇数在模 2^64 下可消去 -/

/-- **乘数可消去**（整除版）：`x ≤ y < 2^64` 且 `2^64 ∣ y*P - x*P`，则 `x = y`。 -/
theorem eq_of_dvd_sub_mul {x y : Nat} (hx : x < fnvMod) (hy : y < fnvMod) (hxy : x ≤ y)
    (hdiv : fnvMod ∣ y * fnvPrime - x * fnvPrime) : x = y := by
  have h2 : (y - x) * fnvPrime = y * fnvPrime - x * fnvPrime := Nat.sub_mul y x fnvPrime
  have hdvd : fnvMod ∣ (y - x) * fnvPrime := by rwa [h2]
  have hdvd2 : fnvMod ∣ y - x :=
    Nat.Coprime.dvd_of_dvd_mul_right fnvPrime_coprime hdvd
  have hlt : y - x < fnvMod := by omega
  have hzero : y - x = 0 := Nat.eq_zero_of_dvd_of_lt hdvd2 hlt
  omega

/-- 由 `x*P ≡ y*P (mod 2^64)` 得到 `x = y`。

参数形状与调用处完全一致（`x`、`y` 都是 XOR 出来的状态），避免内核反复展开 `%`。 -/
theorem xor_mul_mod_inj (x y : Nat) (hx : x < fnvMod) (hy : y < fnvMod)
    (heq : (x * fnvPrime) % fnvMod = (y * fnvPrime) % fnvMod) : x = y := by
  rcases Nat.le_total x y with hle | hle
  · have hdiv : fnvMod ∣ y * fnvPrime - x * fnvPrime := by
      have h1d : fnvMod ∣ y * fnvPrime - (y * fnvPrime) % fnvMod :=
        Nat.dvd_sub_mod (n := fnvMod) (y * fnvPrime)
      have h2d : fnvMod ∣ x * fnvPrime - (x * fnvPrime) % fnvMod :=
        Nat.dvd_sub_mod (n := fnvMod) (x * fnvPrime)
      rw [heq] at h2d
      have h3d : fnvMod ∣ (y * fnvPrime - (y * fnvPrime) % fnvMod)
          - (x * fnvPrime - (y * fnvPrime) % fnvMod) := Nat.dvd_sub h1d h2d
      have hr : (y * fnvPrime) % fnvMod ≤ x * fnvPrime := by
        rw [← heq]
        exact Nat.mod_le (x * fnvPrime) fnvMod
      have heq2 : (y * fnvPrime - (y * fnvPrime) % fnvMod)
          - (x * fnvPrime - (y * fnvPrime) % fnvMod)
          = y * fnvPrime - x * fnvPrime := by omega
      rwa [heq2] at h3d
    exact eq_of_dvd_sub_mul (x := x) (y := y) hx hy hle hdiv
  · have hdiv : fnvMod ∣ x * fnvPrime - y * fnvPrime := by
      have h1d : fnvMod ∣ x * fnvPrime - (x * fnvPrime) % fnvMod :=
        Nat.dvd_sub_mod (n := fnvMod) (x * fnvPrime)
      have h2d : fnvMod ∣ y * fnvPrime - (y * fnvPrime) % fnvMod :=
        Nat.dvd_sub_mod (n := fnvMod) (y * fnvPrime)
      rw [← heq] at h2d
      have h3d : fnvMod ∣ (x * fnvPrime - (x * fnvPrime) % fnvMod)
          - (y * fnvPrime - (x * fnvPrime) % fnvMod) := Nat.dvd_sub h1d h2d
      have hr : (x * fnvPrime) % fnvMod ≤ y * fnvPrime := by
        rw [heq]
        exact Nat.mod_le (y * fnvPrime) fnvMod
      have heq2 : (x * fnvPrime - (x * fnvPrime) % fnvMod)
          - (y * fnvPrime - (x * fnvPrime) % fnvMod)
          = x * fnvPrime - y * fnvPrime := by omega
      rwa [heq2] at h3d
    exact (eq_of_dvd_sub_mul (x := y) (y := x) hy hx hle hdiv).symm

/-! ## 4. 单字节：状态与字节的相互唯一 -/

theorem lt_mod_of_lt_256 (b : Nat) (hb : b < 256) : b < fnvMod := by
  have h : b < 2 ^ 64 := by omega
  rwa [fnvMod_eq]

theorem xor_lt_mod (h b : Nat) (hh : h < fnvMod) (hb : b < fnvMod) : h ^^^ b < fnvMod := by
  have h1 : h < 2 ^ 64 := by simpa [fnvMod_eq] using hh
  have h2 : b < 2 ^ 64 := by simpa [fnvMod_eq] using hb
  have h3 : h ^^^ b < 2 ^ 64 := Nat.xor_lt_two_pow h1 h2
  rwa [fnvMod_eq]

/-- 同一状态吃两个不同字节（都 < 256），得到的下一状态必不同。 -/
theorem fnvStep_ne_byte (h b1 b2 : Nat) (hh : h < fnvMod)
    (hb1 : b1 < 256) (hb2 : b2 < 256) (hne : b1 ≠ b2) :
    fnvStep h b1 ≠ fnvStep h b2 := by
  intro heq
  simp only [fnvStep_eq] at heq
  have hx1 : h ^^^ b1 < fnvMod := xor_lt_mod h b1 hh (lt_mod_of_lt_256 b1 hb1)
  have hx2 : h ^^^ b2 < fnvMod := xor_lt_mod h b2 hh (lt_mod_of_lt_256 b2 hb2)
  have himg : h ^^^ b1 = h ^^^ b2 := xor_mul_mod_inj (h ^^^ b1) (h ^^^ b2) hx1 hx2 heq
  exact hne (xor_right_cancel h b1 b2 himg)

/-- 状态不同（都 `< 2^64`），吃同一个字节后仍不同。 -/
theorem fnvStep_ne_state (h1 h2 b : Nat) (hh1 : h1 < fnvMod) (hh2 : h2 < fnvMod)
    (hb : b < 256) (hne : h1 ≠ h2) : fnvStep h1 b ≠ fnvStep h2 b := by
  intro heq
  simp only [fnvStep_eq] at heq
  have hx1 : h1 ^^^ b < fnvMod := xor_lt_mod h1 b hh1 (lt_mod_of_lt_256 b hb)
  have hx2 : h2 ^^^ b < fnvMod := xor_lt_mod h2 b hh2 (lt_mod_of_lt_256 b hb)
  have himg : h1 ^^^ b = h2 ^^^ b := xor_mul_mod_inj (h1 ^^^ b) (h2 ^^^ b) hx1 hx2 heq
  have himg2 : b ^^^ h1 = b ^^^ h2 := by simpa [Nat.xor_comm] using himg
  exact hne (xor_right_cancel b h1 h2 himg2)

/-! ## 5. 后缀传播 -/

/-- 状态不同时，走完同一串"单字节"（都 < 256）后仍不同。 -/
theorem foldl_fnvStep_ne (bs : List Nat) (h1 h2 : Nat)
    (hall : ∀ b ∈ bs, b < 256) (hh1 : h1 < fnvMod) (hh2 : h2 < fnvMod)
    (hne : h1 ≠ h2) : bs.foldl fnvStep h1 ≠ bs.foldl fnvStep h2 := by
  induction bs generalizing h1 h2 with
  | nil => simpa using hne
  | cons b rest ih =>
      have hb : b < 256 := hall b (by simp)
      have hrest : ∀ x ∈ rest, x < 256 := by
        intro x hx
        exact hall x (by simp [hx])
      have hs1 : fnvStep h1 b < fnvMod := by
        have := fnvStep_lt h1 b
        rwa [fnvMod_eq]
      have hs2 : fnvStep h2 b < fnvMod := by
        have := fnvStep_lt h2 b
        rwa [fnvMod_eq]
      have hstep : fnvStep h1 b ≠ fnvStep h2 b := fnvStep_ne_state h1 h2 b hh1 hh2 hb hne
      simpa using ih (fnvStep h1 b) (fnvStep h2 b) hrest hs1 hs2 hstep

/-! ## 6. 单字节敏感性（消息级） -/

/-- 把 `fnv` 拆到"前缀状态 + 当前字节 + 后缀"。 -/
theorem fnv_append_cons (pre : List Nat) (b : Nat) (suf : List Nat) :
    fnv (pre ++ b :: suf) = suf.foldl fnvStep (fnvStep (pre.foldl fnvStep fnvInit) b) := by
  rw [fnv_eq, List.foldl_append]
  rfl

/-- **单字节敏感性**：前缀相同、后缀相同、只有一个字节不同（且所有字节 < 256），
FNV-1a 校验和必不相同。

这是"改一个字节会被查出来"的形式化版本；不是抗碰撞。 -/
theorem fnv_ne_of_single_byte (pre suf : List Nat) (b1 b2 : Nat)
    (hb1 : b1 < 256) (hb2 : b2 < 256) (hne : b1 ≠ b2)
    (hsuf : ∀ b ∈ suf, b < 256) :
    fnv (pre ++ b1 :: suf) ≠ fnv (pre ++ b2 :: suf) := by
  have hlt : pre.foldl fnvStep fnvInit < fnvMod := by
    have h := foldl_fnvStep_lt pre fnvInit (by
      have := fnvInit_lt
      rwa [← fnvMod_eq])
    rwa [fnvMod_eq]
  have hs1 : fnvStep (pre.foldl fnvStep fnvInit) b1 < fnvMod := by
    have := fnvStep_lt (pre.foldl fnvStep fnvInit) b1
    rwa [fnvMod_eq]
  have hs2 : fnvStep (pre.foldl fnvStep fnvInit) b2 < fnvMod := by
    have := fnvStep_lt (pre.foldl fnvStep fnvInit) b2
    rwa [fnvMod_eq]
  have hstep : fnvStep (pre.foldl fnvStep fnvInit) b1
      ≠ fnvStep (pre.foldl fnvStep fnvInit) b2 :=
    fnvStep_ne_byte _ b1 b2 hlt hb1 hb2 hne
  have htail := foldl_fnvStep_ne suf _ _ hsuf hs1 hs2 hstep
  rw [fnv_append_cons pre b1 suf, fnv_append_cons pre b2 suf]
  exact htail

/-! ## 7. 编码单射 -/

/-- **编码单射**：`decFile` 是 `encFile` 的左逆，两个合法文件不会编码出同一串字节。 -/
theorem encFile_injective (f g : WFile) (hf : f.ok) (hg : g.ok)
    (h : encFile f = encFile g) : f = g := by
  have h1 : decFile (encFile f) = some f := decFile_encFile f hf
  have h2 : decFile (encFile g) = some g := decFile_encFile g hg
  rw [h] at h1
  rw [h1] at h2
  exact Option.some.inj h2

/-! ## 8. 抗碰撞为假：整族碰撞 -/

/-- 状态 XOR 自己得 0，所以下一步哈希恒为 0。

（用 `unfold` + 逐条 `rw` 而不是 `simp`/`rfl`：本文件开了 `maxRecDepth 100000`，
在高上限下让 elaborator 去做 `fnvStep` 的 defeq 检查会退化成指数级。） -/
theorem fnvStep_self (h : Nat) : fnvStep h h = 0 := by
  unfold fnvStep
  rw [Nat.xor_self, Nat.zero_mul, Nat.zero_mod]

/-- **整族碰撞**：对**任意**首元素 `a`，消息 `[a, fnvStep fnvInit a]` 的 FNV-1a 校验和
都是 0。也就是说碰撞不是"也许存在"，而是随手就能写出一大片。

注意这里的元素不是字节（第二个分量到 `2^64` 量级）；**字节串**上的碰撞本文件没有构造，
`fnv_ne_of_single_byte` 说明单字节改动必被查出——这两条不矛盾：
单字节敏感性只约束"同前缀同后缀、改一个字节"，而这一族消息长度固定为 2、元素无界。 -/
theorem fnv_pair_zero (a : Nat) : fnv [a, fnvStep fnvInit a] = 0 := by
  -- 这里只能 `rw` 拆 foldl，不能 `simp`：`simp` 会去归一化
  -- `fnvStep fnvInit a`（`fnvInit` 是具体 64 位数），一路展开 `Nat.xor`/`Nat.mul`，
  -- 实测 60 秒不返回、内存涨到 GB 级。`rw` 只做语法重写，不归约。
  rw [fnv_eq, List.foldl_cons, List.foldl_cons, List.foldl_nil]
  exact fnvStep_self _

/-- **碰撞族**：任取两个首元素 `a b`，两条消息的校验和相同（都是 0）。

写成抽象形式而不是直接写 `0/1`：本文件开了 `maxRecDepth 100000`，一旦证明里有
"把 `fnv` 在具体 64 位数上归约掉"的 defeq 检查，内核会一路展开 `Nat.xor`/`Nat.mul`，
内存直接冲到 GB 级。抽象版本只做重写、不做归约。 -/
theorem fnv_collision_family (a b : Nat) :
    fnv [a, fnvStep fnvInit a] = fnv [b, fnvStep fnvInit b] := by
  rw [fnv_pair_zero a, fnv_pair_zero b]

/-- 具体的一对：`[0, …]` 与 `[1, …]` 撞到同一个值。 -/
theorem fnv_collision_two :
    fnv [0, fnvStep fnvInit 0] = fnv [1, fnvStep fnvInit 1] :=
  fnv_collision_family 0 1

theorem fnv_collision_two_ne :
    ([0, fnvStep fnvInit 0] : List Nat) ≠ [1, fnvStep fnvInit 1] := by
  intro he
  simp at he

/-- **FNV-1a 64 不是单射**：所以"抗碰撞"不是"尚未证明"，而是**假**。

这直接打到 `Net::state_hash()`（`crates/trit-wspace/src/net/state.rs`）：`repair.rs` 的
`visited` 曾按这个哈希判等，碰撞会让搜索跳过一条其实没走过的状态——所以它现在换成了
无损键 `Net::state_key()`（等键 ⟺ 状态逐位相同），哈希只留作审计读数。
本文件只证"哈希会撞"，不证"实际搜索里撞了"——那要看状态空间大小。 -/
theorem fnv_not_injective : ¬ Function.Injective fnv := by
  intro hinj
  exact fnv_collision_two_ne (hinj fnv_collision_two)

end Wire
end WSP
end TritFormal




-- @proof-triple positive: eq_of_dvd_sub_mul
-- @proof-triple negative: fnv_collision_two_ne
-- @proof-triple hardened: fnvMod_eq
