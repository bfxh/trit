import TritFormal.NativeMachine
import Init.Omega

/-!
TritFormal / NativeCodec.lean

**NTVM-1 规范 tryte 编解码精化模型**（对应 Rust `native::asm::{encode, decode}`）：
- 常规指令：`code = opcode + 27 * arg`，`low = code % 243`，`high = code / 243`；
- `BR3`：四字节 `[11, neg, zero, pos]`；
- 解码器拒绝 `>= 243` 的非规范 tryte、越界 opcode/操作数、截断和非规范字段；
- `decode_encode`：在 `List.length ≤ 243` 下，规范编码再解码返回原程序。
-/

namespace TritFormal.NativeCodec

open TritFormal.NativeMachine

/-- `SPLAT` 的紧凑三值编码：`N=0, Z=1, P=2`（与 Rust `Trit::code` 一致）。 -/
def tritCode : Trit → Fin 3
  | .neg => ⟨0, by decide⟩
  | .zero => ⟨1, by decide⟩
  | .pos => ⟨2, by decide⟩

def tritOfCode : Nat → Option Trit
  | 0 => some .neg
  | 1 => some .zero
  | 2 => some .pos
  | _ => none

theorem tritOfCode_tritCode (t : Trit) : tritOfCode (tritCode t).val = some t := by
  cases t <;> rfl

/-- 常规指令的 `(opcode, arg)` 分解。 -/
def opData : Instr → Nat × Nat
  | .load dst addr => (0, dst.val + 9 * addr.val)
  | .store src addr => (1, src.val + 9 * addr.val)
  | .splat dst value => (2, dst.val + 9 * (tritCode value).val)
  | .neg dst src => (3, dst.val + 9 * src.val)
  | .band dst a b => (4, dst.val + 9 * a.val + 81 * b.val)
  | .bor dst a b => (5, dst.val + 9 * a.val + 81 * b.val)
  | .bxor dst a b => (6, dst.val + 9 * a.val + 81 * b.val)
  | .add3 dst a b => (7, dst.val + 9 * a.val + 81 * b.val)
  | .mul3 dst a b => (8, dst.val + 9 * a.val + 81 * b.val)
  | .dot3 dst a b => (9, dst.val + 9 * a.val + 81 * b.val)
  | .sum3 dst src => (10, dst.val + 9 * src.val)
  | .br3 _ _ _ => (11, 0)
  | .jmp target => (12, target.val)
  | .halt => (13, 0)

/-- 单条指令的规范 tryte 序列。 -/
def encodeOp : Instr → List Nat
  | .br3 neg zero pos => [11, neg.val, zero.val, pos.val]
  | ins =>
      let p := opData ins
      let code := p.1 + 27 * p.2
      [code % 243, code / 243]

def encodeProg : List Instr → List Nat
  | [] => []
  | ins :: rest => encodeOp ins ++ encodeProg rest

theorem encode_low (op arg : Nat) (hop : op < 27) :
    ((op + 27 * arg) % 243) / 27 = arg % 9 := by omega

theorem encode_high (op arg : Nat) (hop : op < 27) :
    (op + 27 * arg) / 243 = arg / 9 := by omega

theorem encode_mod (op arg : Nat) (hop : op < 27) :
    (op + 27 * arg) % 243 = op + 27 * (arg % 9) := by omega

theorem encodeOp_trytes_lt (ins : Instr) : ∀ b ∈ encodeOp ins, b < 243 := by
  cases ins <;> simp [encodeOp, opData, tritCode] <;> omega

theorem opData_op_lt_27 (ins : Instr) : (opData ins).1 < 27 := by
  cases ins <;> simp [opData] <;> omega

theorem opData_arg_lt_2187 (ins : Instr) : (opData ins).2 < 2187 := by
  cases ins <;> simp [opData, tritCode] <;> omega

theorem opData_op_lt_14_of_not_br3 (ins : Instr) (hbr : ∀ a b c, ins ≠ .br3 a b c) :
    (opData ins).1 < 14 := by
  cases ins <;> simp [opData] at * <;> omega

theorem opData_op_ne_11_of_not_br3 (ins : Instr) (hbr : ∀ a b c, ins ≠ .br3 a b c) :
    (opData ins).1 ≠ 11 := by
  cases ins with
  | br3 a b c => exact (hbr a b c rfl).elim
  | load dst addr => simp [opData]
  | store src addr => simp [opData]
  | splat dst value => simp [opData]
  | neg dst src => simp [opData]
  | band dst a b => simp [opData]
  | bor dst a b => simp [opData]
  | bxor dst a b => simp [opData]
  | add3 dst a b => simp [opData]
  | mul3 dst a b => simp [opData]
  | dot3 dst a b => simp [opData]
  | sum3 dst src => simp [opData]
  | jmp target => simp [opData]
  | halt => simp [opData]

/-- 常规指令解码（不含 `BR3`）。 -/
def decodeRegular (opcode arg : Nat) : Option Instr :=
  let dst := arg % 9
  match opcode with
  | 0 =>
      if h : arg / 9 < 243 then
        some (.load ⟨dst, Nat.mod_lt _ (by decide)⟩ ⟨arg / 9, h⟩)
      else none
  | 1 =>
      if h : arg / 9 < 243 then
        some (.store ⟨dst, Nat.mod_lt _ (by decide)⟩ ⟨arg / 9, h⟩)
      else none
  | 2 =>
      match tritOfCode (arg / 9) with
      | some value => some (.splat ⟨dst, Nat.mod_lt _ (by decide)⟩ value)
      | none => none
  | 3 =>
      if h : arg / 9 < 9 then
        some (.neg ⟨dst, Nat.mod_lt _ (by decide)⟩ ⟨arg / 9, h⟩)
      else none
  | 4 =>
      if h : arg / 9 < 81 then
        some (.band ⟨dst, Nat.mod_lt _ (by decide)⟩
          ⟨(arg / 9) % 9, Nat.mod_lt _ (by decide)⟩
          ⟨(arg / 9) / 9, by omega⟩)
      else none
  | 5 =>
      if h : arg / 9 < 81 then
        some (.bor ⟨dst, Nat.mod_lt _ (by decide)⟩
          ⟨(arg / 9) % 9, Nat.mod_lt _ (by decide)⟩
          ⟨(arg / 9) / 9, by omega⟩)
      else none
  | 6 =>
      if h : arg / 9 < 81 then
        some (.bxor ⟨dst, Nat.mod_lt _ (by decide)⟩
          ⟨(arg / 9) % 9, Nat.mod_lt _ (by decide)⟩
          ⟨(arg / 9) / 9, by omega⟩)
      else none
  | 7 =>
      if h : arg / 9 < 81 then
        some (.add3 ⟨dst, Nat.mod_lt _ (by decide)⟩
          ⟨(arg / 9) % 9, Nat.mod_lt _ (by decide)⟩
          ⟨(arg / 9) / 9, by omega⟩)
      else none
  | 8 =>
      if h : arg / 9 < 81 then
        some (.mul3 ⟨dst, Nat.mod_lt _ (by decide)⟩
          ⟨(arg / 9) % 9, Nat.mod_lt _ (by decide)⟩
          ⟨(arg / 9) / 9, by omega⟩)
      else none
  | 9 =>
      if h : arg / 9 < 81 then
        some (.dot3 ⟨dst, Nat.mod_lt _ (by decide)⟩
          ⟨(arg / 9) % 9, Nat.mod_lt _ (by decide)⟩
          ⟨(arg / 9) / 9, by omega⟩)
      else none
  | 10 =>
      if h : arg / 9 < 9 then
        some (.sum3 ⟨dst, Nat.mod_lt _ (by decide)⟩ ⟨arg / 9, h⟩)
      else none
  | 12 =>
      if h : arg < 243 then some (.jmp ⟨arg, h⟩) else none
  | 13 => if arg = 0 then some .halt else none
  | _ => none

/-- 完整规范字节流解码；与 Rust `decode` 一样做全部范围/非规范字段检查。 -/
def decode : List Nat → Option (List Instr)
  | [] => some []
  | first :: rest =>
      if first < 243 then
        if first % 27 = 11 then
          if first / 27 ≠ 0 then none
          else
            match rest with
            | neg :: zero :: pos :: tail =>
                if hneg : neg < 243 then
                  if hzero : zero < 243 then
                    if hpos : pos < 243 then
                      match decode tail with
                      | some prog =>
                          if hlen : prog.length < 243 then
                            some (.br3 ⟨neg, hneg⟩ ⟨zero, hzero⟩ ⟨pos, hpos⟩ :: prog)
                          else none
                      | none => none
                    else none
                  else none
                else none
            | _ => none
        else if first % 27 < 14 then
          match rest with
          | second :: tail =>
              if hsecond : second < 243 then
                match decodeRegular (first % 27) (first / 27 + 9 * second) with
                | some ins =>
                    match decode tail with
                    | some prog =>
                        if hlen : prog.length < 243 then some (ins :: prog) else none
                    | none => none
                | none => none
              else none
          | [] => none
        else none
      else none

theorem fin9_mod_self (d : Fin 9) :
    (⟨d.val % 9, Nat.mod_lt _ (by decide)⟩ : Fin 9) = d := by
  apply Fin.eq_of_val_eq; dsimp only; omega

theorem fin9_mod_add9 (d : Fin 9) (a : Fin 243) :
    (⟨(d.val + 9 * a.val) % 9, Nat.mod_lt _ (by decide)⟩ : Fin 9) = d := by
  apply Fin.eq_of_val_eq; dsimp only; omega

theorem fin9_div_add9 (d a : Fin 9) :
    (⟨(d.val + 9 * a.val) / 9, by omega⟩ : Fin 9) = a := by
  apply Fin.eq_of_val_eq; dsimp only; omega

theorem fin243_div_add9 (d : Fin 9) (a : Fin 243) :
    (⟨(d.val + 9 * a.val) / 9, by omega⟩ : Fin 243) = a := by
  apply Fin.eq_of_val_eq; dsimp only; omega

theorem fin9_mod_bin (d a b : Fin 9) :
    (⟨(d.val + 9 * a.val + 81 * b.val) % 9, Nat.mod_lt _ (by decide)⟩ : Fin 9) = d := by
  apply Fin.eq_of_val_eq; dsimp only; omega

theorem fin9_a_bin (d a b : Fin 9) :
    (⟨(d.val + 9 * a.val + 81 * b.val) / 9 % 9, Nat.mod_lt _ (by decide)⟩ : Fin 9) = a := by
  apply Fin.eq_of_val_eq; dsimp only; omega

theorem fin9_b_bin (d a b : Fin 9) :
    (⟨(d.val + 9 * a.val + 81 * b.val) / 9 / 9, by omega⟩ : Fin 9) = b := by
  apply Fin.eq_of_val_eq; dsimp only; omega

theorem fin9_mod_splat (d : Fin 9) (t : Trit) :
    (⟨(d.val + 9 * (tritCode t).val) % 9, Nat.mod_lt _ (by decide)⟩ : Fin 9) = d := by
  apply Fin.eq_of_val_eq; dsimp only; omega

theorem fin243_div_splat (d : Fin 9) (t : Trit) :
    (d.val + 9 * (tritCode t).val) / 9 = (tritCode t).val := by omega

/-- 常规指令编码后，解码器按同一 `(opcode, arg)` 还原出原指令。 -/
theorem decodeRegular_opData (ins : Instr) (hbr : ∀ a b c, ins ≠ .br3 a b c) :
    decodeRegular (opData ins).1 (opData ins).2 = some ins := by
  cases ins with
  | br3 a b c => exact (hbr a b c rfl).elim
  | load dst addr =>
      simp only [opData]
      simp only [decodeRegular]
      rw [dite_eq_left (by omega : (dst.val + 9 * addr.val) / 9 < 243)]
      simp [fin9_mod_self, fin243_div_add9]
  | store src addr =>
      simp only [opData]
      simp only [decodeRegular]
      rw [dite_eq_left (by omega : (src.val + 9 * addr.val) / 9 < 243)]
      simp [fin9_mod_self, fin243_div_add9]
  | splat dst value =>
      simp only [opData]
      simp only [decodeRegular]
      rw [fin243_div_splat]
      simp [tritOfCode_tritCode, fin9_mod_splat, fin9_mod_self]
  | neg dst src =>
      simp only [opData]
      simp only [decodeRegular]
      rw [dite_eq_left (by omega : (dst.val + 9 * src.val) / 9 < 9)]
      simp [fin9_mod_self, fin9_div_add9]
  | band dst a b =>
      simp only [opData]
      simp only [decodeRegular]
      rw [dite_eq_left (by omega : (dst.val + 9 * a.val + 81 * b.val) / 9 < 81)]
      simp [fin9_mod_bin, fin9_a_bin, fin9_b_bin]
  | bor dst a b =>
      simp only [opData]
      simp only [decodeRegular]
      rw [dite_eq_left (by omega : (dst.val + 9 * a.val + 81 * b.val) / 9 < 81)]
      simp [fin9_mod_bin, fin9_a_bin, fin9_b_bin]
  | bxor dst a b =>
      simp only [opData]
      simp only [decodeRegular]
      rw [dite_eq_left (by omega : (dst.val + 9 * a.val + 81 * b.val) / 9 < 81)]
      simp [fin9_mod_bin, fin9_a_bin, fin9_b_bin]
  | add3 dst a b =>
      simp only [opData]
      simp only [decodeRegular]
      rw [dite_eq_left (by omega : (dst.val + 9 * a.val + 81 * b.val) / 9 < 81)]
      simp [fin9_mod_bin, fin9_a_bin, fin9_b_bin]
  | mul3 dst a b =>
      simp only [opData]
      simp only [decodeRegular]
      rw [dite_eq_left (by omega : (dst.val + 9 * a.val + 81 * b.val) / 9 < 81)]
      simp [fin9_mod_bin, fin9_a_bin, fin9_b_bin]
  | dot3 dst a b =>
      simp only [opData]
      simp only [decodeRegular]
      rw [dite_eq_left (by omega : (dst.val + 9 * a.val + 81 * b.val) / 9 < 81)]
      simp [fin9_mod_bin, fin9_a_bin, fin9_b_bin]
  | sum3 dst src =>
      simp only [opData]
      simp only [decodeRegular]
      rw [dite_eq_left (by omega : (dst.val + 9 * src.val) / 9 < 9)]
      simp [fin9_mod_self, fin9_div_add9]
  | jmp target =>
      simp only [opData]
      simp only [decodeRegular]
      rw [dite_eq_left target.isLt]
  | halt =>
      simp [decodeRegular, opData]

theorem opData_code_first_lt (ins : Instr) :
    ((opData ins).1 + 27 * (opData ins).2) % 243 < 243 := by
  exact Nat.mod_lt _ (by decide)

theorem opData_code_second_lt (ins : Instr) :
    ((opData ins).1 + 27 * (opData ins).2) / 243 < 243 := by
  have hop : (opData ins).1 < 27 := opData_op_lt_27 ins
  have harg : (opData ins).2 < 2187 := opData_arg_lt_2187 ins
  rw [Nat.div_lt_iff_lt_mul (by decide : 0 < 243)]
  omega

theorem opData_code_mod27 (ins : Instr) :
    (((opData ins).1 + 27 * (opData ins).2) % 243) % 27 = (opData ins).1 := by
  have hop := opData_op_lt_27 ins
  have hm := encode_mod (opData ins).1 (opData ins).2 hop
  omega

theorem opData_code_low (ins : Instr) :
    (((opData ins).1 + 27 * (opData ins).2) % 243) / 27 = (opData ins).2 % 9 := by
  exact encode_low _ _ (opData_op_lt_27 ins)

theorem opData_code_high (ins : Instr) :
    ((opData ins).1 + 27 * (opData ins).2) / 243 = (opData ins).2 / 9 := by
  exact encode_high _ _ (opData_op_lt_27 ins)

theorem opData_arg_reconstruct (ins : Instr) :
    (((opData ins).1 + 27 * (opData ins).2) % 243) / 27 +
      9 * (((opData ins).1 + 27 * (opData ins).2) / 243) = (opData ins).2 := by
  rw [opData_code_low, opData_code_high]
  omega

/-- 常规指令与任意已解码后缀拼接后的规范解码。 -/
theorem decode_encode_regular_cons (ins : Instr) (tail : List Instr)
    (hbr : ∀ a b c, ins ≠ .br3 a b c)
    (hrest : decode (encodeProg tail) = some tail) (htlen : tail.length < 243) :
    decode (encodeOp ins ++ encodeProg tail) = some (ins :: tail) := by
  have hoplt27 := opData_op_lt_27 ins
  have hoplt14 := opData_op_lt_14_of_not_br3 ins hbr
  have hopne := opData_op_ne_11_of_not_br3 ins hbr
  have hlt1 := opData_code_first_lt ins
  have hlt2 := opData_code_second_lt ins
  have hmod27 := opData_code_mod27 ins
  have harg := opData_arg_reconstruct ins
  have hreg := decodeRegular_opData ins hbr
  have hnot11 : (((opData ins).1 + 27 * (opData ins).2) % 243) % 27 ≠ 11 := by
    rw [hmod27]
    exact hopne
  have hlt14 : (((opData ins).1 + 27 * (opData ins).2) % 243) % 27 < 14 := by
    rw [hmod27]
    exact hoplt14
  have hfstmod : (opData ins).1 % 27 = (opData ins).1 := Nat.mod_eq_of_lt hoplt27
  simp only [encodeOp, encodeProg]
  unfold decode
  simp [hlt1, hfstmod, hopne, hoplt14, harg, hreg, hrest, htlen]
  exact hlt2

/-- BR3 四字节编码与任意已解码后缀拼接后的规范解码。 -/
theorem decode_encode_br3_cons (neg zero pos : Fin 243) (tail : List Instr)
    (hrest : decode (encodeProg tail) = some tail) (htlen : tail.length < 243) :
    decode (encodeOp (.br3 neg zero pos) ++ encodeProg tail) =
      some (.br3 neg zero pos :: tail) := by
  have hn := neg.isLt
  have hz := zero.isLt
  have hp := pos.isLt
  simp [encodeOp, encodeProg, decode, hn, hz, hp, hrest, htlen]

theorem decode_encode (prog : List Instr) (hlen : prog.length ≤ 243) :
    decode (encodeProg prog) = some prog := by
  induction prog with
  | nil => simp [encodeProg, decode]
  | cons ins rest ih =>
      have hrestlen : rest.length < 243 := by simp at hlen ⊢; omega
      have hih := ih (by omega)
      have hpre : encodeProg (ins :: rest) = encodeOp ins ++ encodeProg rest := rfl
      rw [hpre]
      cases ins with
      | br3 neg zero pos =>
          exact decode_encode_br3_cons neg zero pos rest hih hrestlen
      | load dst addr =>
          exact decode_encode_regular_cons (.load dst addr) rest (by intro a b c h; cases h) hih hrestlen
      | store src addr =>
          exact decode_encode_regular_cons (.store src addr) rest (by intro a b c h; cases h) hih hrestlen
      | splat dst value =>
          exact decode_encode_regular_cons (.splat dst value) rest (by intro a b c h; cases h) hih hrestlen
      | neg dst src =>
          exact decode_encode_regular_cons (.neg dst src) rest (by intro a b c h; cases h) hih hrestlen
      | band dst a b =>
          exact decode_encode_regular_cons (.band dst a b) rest (by intro x y z h; cases h) hih hrestlen
      | bor dst a b =>
          exact decode_encode_regular_cons (.bor dst a b) rest (by intro x y z h; cases h) hih hrestlen
      | bxor dst a b =>
          exact decode_encode_regular_cons (.bxor dst a b) rest (by intro x y z h; cases h) hih hrestlen
      | add3 dst a b =>
          exact decode_encode_regular_cons (.add3 dst a b) rest (by intro x y z h; cases h) hih hrestlen
      | mul3 dst a b =>
          exact decode_encode_regular_cons (.mul3 dst a b) rest (by intro x y z h; cases h) hih hrestlen
      | dot3 dst a b =>
          exact decode_encode_regular_cons (.dot3 dst a b) rest (by intro x y z h; cases h) hih hrestlen
      | sum3 dst src =>
          exact decode_encode_regular_cons (.sum3 dst src) rest (by intro x y z h; cases h) hih hrestlen
      | jmp target =>
          exact decode_encode_regular_cons (.jmp target) rest (by intro x y z h; cases h) hih hrestlen
      | halt =>
          exact decode_encode_regular_cons .halt rest (by intro x y z h; cases h) hih hrestlen

/-- 非规范 tryte（≥ 243）必须被解码器拒绝。 -/
theorem decode_rejects_invalid_tryte :
    ¬ ∃ prog, decode [0, 243] = some prog := by
  simp [decode]

/-- 规范编码全链路：每个 tryte < 243，长度受限时往返成功。 -/
theorem decode_encode_and_valid (prog : List Instr) (hlen : prog.length ≤ 243) :
    (∀ b ∈ encodeProg prog, b < 243) ∧ decode (encodeProg prog) = some prog := by
  constructor
  · intro b hb
    induction prog with
    | nil => simp [encodeProg] at hb
    | cons ins rest ih =>
        simp [encodeProg] at hb
        rcases hb with hb | hb
        · exact encodeOp_trytes_lt ins b hb
        · exact ih (by simp at hlen ⊢; omega) hb
  · exact decode_encode prog hlen

end TritFormal.NativeCodec

-- @proof-triple positive: decode_encode
-- @proof-triple negative: decode_rejects_invalid_tryte
-- @proof-triple hardened: decode_encode_and_valid
