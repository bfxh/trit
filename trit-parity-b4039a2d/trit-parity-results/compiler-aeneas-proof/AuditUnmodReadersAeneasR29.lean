import UnmodReadersAeneasSpec

open Aeneas Aeneas.Std Result ControlFlow Error
set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false

#print axioms UnmodReadersSpec.h64pow
#print axioms UnmodReadersSpec.u64_numBits_val
#print axioms UnmodReadersSpec.usize64_bv_toNat
#print axioms UnmodReadersSpec.u64_bv64_nonzero
#print axioms UnmodReadersSpec.u64zero_val
#print axioms UnmodReadersSpec.u64one_val
#print axioms UnmodReadersSpec.u64_eq_zero_iff
#print axioms UnmodReadersSpec.u64_eq_one_iff
#print axioms UnmodReadersSpec.usize_eq_zero_iff
#print axioms UnmodReadersSpec.len_eq
#print axioms UnmodReadersSpec.is_empty_eq
#print axioms UnmodReadersSpec.words_eq
#print axioms UnmodReadersSpec.try_get_oob
#print axioms UnmodReadersSpec.usize_div64_ok
#print axioms UnmodReadersSpec.usize_rem64_ok
#print axioms UnmodReadersSpec.u64_shr_ok
#print axioms UnmodReadersSpec.vec_index_u64_ok
#print axioms UnmodReadersSpec.as_ref_eq
#print axioms UnmodReadersSpec.try_get_unk_closure_ok
#print axioms UnmodReadersSpec.spec_ternary_match_eq
#print axioms UnmodReadersSpec.try_get_inbounds
#print axioms core.option.Option.as_ref
#print axioms core.option.Option.map_or
