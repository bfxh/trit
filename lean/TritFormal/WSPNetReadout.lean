/-
trit-formal / WSPNetReadout.lean

`crates/trit-wspace/src/net.rs` 的 f32 读数语义模型（精确有理数版）。

Rust 的 `Layer::raw` / `Layer::raw_trit` / `Net::readout` 在 f32 上计算
`scale[r] * (bias[r] + Σ_c w[r,c]·x[c])`；本文件把 f32 值抽象为可计算的精确有理数
`Q`（`num / den`），逐字保留分支：单层网络直接取 `raw(f32)`，多层网络的隐藏层
只取符号（等价于 `activate`，正 scale 不改变符号），最后一层用 `raw_trit` 读三值输入。
IEEE-754 舍入不在本模型内（由 `WSPF32Bits` 与 Rust 向量对拍覆盖）。

三件套：
- positive: `readout_two`（两层读数 = 第一层 raw → sign → 第二层 rawTrit）；
- negative: `signQ_neg_scale_flips`（取负会翻转符号，因此不能把 scale 当行为无关）；
- hardened: `checkedReadout_two`（加上正 scale guard 后，读数与受检结果一致）。
-/
import Init.Data.Int.Repr
import TritFormal.WSP
import Init.NotationExtra
import TritFormal.WSPNetLayers

namespace TritFormal
namespace WSP
namespace NetReadout
open TritFormal.WSP

/-- 可计算精确有理数（不做约分，比较时交叉相乘）。 -/
structure Q where
  num : Int
  den : Nat
  deriving DecidableEq, Repr

def Q.ofInt (n : Int) : Q := { num := n, den := 1 }

def Q.mul (a b : Q) : Q := { num := a.num * b.num, den := a.den * b.den }

def Q.add (a b : Q) : Q :=
  { num := a.num * (b.den : Int) + b.num * (a.den : Int), den := a.den * b.den }

def Q.neg (a : Q) : Q := { num := -a.num, den := a.den }

def Q.sum (xs : List Q) : Q := xs.foldl Q.add { num := 0, den := 1 }

/-- Lean 核心 `Rat`（权重层 scale 的类型）转可计算有理数。 -/
def ratToQ (q : Rat) : Q := { num := q.num, den := q.den }

/-- 三值读数转有理数（`-1 / 0 / +1`）。 -/
def tritQ : Trit → Q
  | .False => { num := -1, den := 1 }
  | .Unknown => { num := 0, den := 1 }
  | .True => { num := 1, den := 1 }

/-- 有理数符号，按分子判定（对应 Rust `Trit::sign_of`）。 -/
def signQ (q : Q) : Trit :=
  if q.num < 0 then .False else if q.num > 0 then .True else .Unknown

/-- 单行原始读数：`scale * (bias + Σ w·x)`（`scale` 的缺省为 1）。 -/
def rawRow (l : Layer) (x : List Q) (r : Nat) : Q :=
  let row := l.w.getD r []
  let bias := (l.b.getD r .Unknown).toInt
  let scale := ratToQ (l.s.getD r 1)
  Q.mul scale (Q.add (Q.ofInt bias)
    (Q.sum (List.zipWith (fun w x => Q.mul (tritQ w) x) row x)))

/-- 单层原始读数（对应 Rust `Layer::raw(f32)`）。 -/
def raw (l : Layer) (x : List Q) : List Q :=
  (List.range l.rows).map (rawRow l x)

/-- 三值输入版本的原始读数（对应 Rust `Layer::raw_trit`）。 -/
def rawTrit (l : Layer) (x : List Trit) : List Q :=
  raw l (x.map tritQ)

/-- 隐藏层只用三值激活（对应 Rust `Layer::activate`）。 -/
def runHidden : List Layer → List Trit → Option (List Trit)
  | [], x => some x
  | l :: ls, x =>
      if x.length = l.cols then runHidden ls (l.act x) else none

/-- 网络读数，对应 Rust `Net::readout` 的分支：
空/形状不符返回 `none`；单层取 `raw`；多层第一层取 `raw` 后取符号，中间层
`activate`，最后一层取 `raw_trit`。 -/
def readout : List Layer → List Q → Option (List Q)
  | [], _ => none
  | l :: ls, x =>
      if x.length = l.cols then
        let rawv := raw l x
        match ls with
        | [] => some rawv
        | _ =>
            let first := rawv.map signQ
            match runHidden ls.dropLast first, ls.getLast? with
            | some cur, some last =>
                if cur.length = last.cols then some (rawTrit last cur) else none
            | _, _ => none
      else none

/-- 正 scale 守卫：每层 `s` 中所有分量都 `> 0`。 -/
def allPositive (s : List Rat) : Bool :=
  s.all (fun q => decide (0 < q))

/-- 带守卫的读数：只有全部 scale 为正才按原语义读数，否则拒绝。 -/
def checkedReadout (ls : List Layer) (x : List Q) : Option (List Q) :=
  if ls.all (fun l => allPositive l.s) then readout ls x else none

theorem raw_length (l : Layer) (x : List Q) : (raw l x).length = l.rows := by
  simp [raw]

theorem rawTrit_length (l : Layer) (x : List Trit) : (rawTrit l x).length = l.rows := by
  simp [rawTrit, raw]

theorem readout_single (l : Layer) (x : List Q) (hx : x.length = l.cols) :
    readout [l] x = some (raw l x) := by
  simp [readout, hx]

theorem readout_two (l0 l1 : Layer) (x : List Q)
    (hx : x.length = l0.cols) (hlen : (raw l0 x).length = l1.cols) :
    readout [l0, l1] x = some (rawTrit l1 ((raw l0 x).map signQ)) := by
  simp [readout, hx, hlen, runHidden, rawTrit]

theorem readout_two_length (l0 l1 : Layer) (x : List Q)
    (hx : x.length = l0.cols) (hlen : (raw l0 x).length = l1.cols) :
    (readout [l0, l1] x).map List.length = some l1.rows := by
  simp [readout_two l0 l1 x hx hlen, rawTrit_length]

/-- 取负反例：`+1` 取负后符号从 `True` 翻成 `False`。 -/
theorem signQ_neg_scale_flips :
    ∃ a : Q, signQ (Q.neg a) ≠ signQ a := by
  refine ⟨{ num := 1, den := 1 }, ?_⟩
  decide

/-- 加上正 scale guard 后，读数与未加 guard 且条件成立时一致。 -/
theorem checkedReadout_of_guard (ls : List Layer) (x : List Q)
    (h : ls.all (fun l => allPositive l.s) = true) :
    checkedReadout ls x = readout ls x := by
  simp [checkedReadout, h]

/-- 加固后的两层读数：守卫通过时与正向分支逐字相等。 -/
theorem checkedReadout_two (l0 l1 : Layer) (x : List Q)
    (hx : x.length = l0.cols) (hlen : (raw l0 x).length = l1.cols)
    (hguard : ([l0, l1] : List Layer).all (fun l => allPositive l.s) = true) :
    checkedReadout [l0, l1] x =
      some (rawTrit l1 ((raw l0 x).map signQ)) := by
  rw [checkedReadout_of_guard _ _ hguard]
  exact readout_two l0 l1 x hx hlen

-- @proof-triple positive: readout_two
-- @proof-triple negative: signQ_neg_scale_flips
-- @proof-triple hardened: checkedReadout_two

end NetReadout
end WSP
end TritFormal