import UnmodCountAeneasSpec

open Aeneas Aeneas.Std Result ControlFlow Error
set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false

#print axioms UnmodCountSpec.sumUpTo_len
#print axioms UnmodCountSpec.sumUpTo_succ_of_lt
#print axioms UnmodCountSpec.sumUpTo_le_popSumList
#print axioms UnmodCountSpec.wpop_le64
#print axioms UnmodCountSpec.h64pow
#print axioms UnmodCountSpec.deref_val
#print axioms UnmodCountSpec.slice_len_val
#print axioms UnmodCountSpec.call_mut_spec
#print axioms UnmodCountSpec.uadd_spec
#print axioms UnmodCountSpec.map_next_lt
#print axioms UnmodCountSpec.map_next_ge
#print axioms UnmodCountSpec.sum_map_spec
#print axioms UnmodCountSpec.call_once_vec_spec
#print axioms UnmodCountSpec.count_unknowns_spec
#print axioms core.iter.traits.iterator.Iterator.sum.default
#print axioms core.iter.traits.iterator.Iterator.map.default
#print axioms core.iter.adapters.map.Map.Insts.CoreIterTraitsIteratorIterator.next
#print axioms Usize.Insts.CoreIterTraitsAccumSumUsize.sum
#print axioms core.num.U64.count_ones
#print axioms core.option.Option.as_ref
#print axioms core.option.Option.map_or
#print axioms trit_core.bulk.TriVec.count_unknowns
#print axioms trit_core.bulk.TriVec.count_unknowns.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64Usize.call_once
#print axioms trit_core.bulk.TriVec.count_unknowns.closure.closure.Insts.CoreOpsFunctionFnMutTupleShared2U64Usize.call_mut
