import MirAllocDualCallsA
import MirAllocDualStmtsB2
import MirAllocStdBridgeTopA
import MirAllocStdSRelA

#print axioms MirAlloc.growOneCall_eq_g
#print axioms MirAlloc.deallocAcc_inv_of_free
#print axioms MirAlloc.scOpt_eq_freeBlock
#print axioms MirAlloc.afterAllocAcc_inv
#print axioms MirAlloc.afterAlloc_to_callState_mbEq
#print axioms MirAlloc.growOneAccG_inv
#print axioms MirAlloc.evalNonFnCall_ctRustAlloc_eq_g
#print axioms MirAlloc.evalNonFnCall_ctGrowOne_eq_g
#print axioms MirAlloc.evalNonFnCall_eq_g
#print axioms MirAlloc.rustAllocAccG_inv
#print axioms MirAlloc.other_evalNonFnCall_mBookEq
#print axioms MirAlloc.nonFnCallAccG_inv
#print axioms MirAlloc.dualEvalNonFnCall_sr
#print axioms MirAlloc.dualEvalNonFnCall_inv
#print axioms MirAlloc.dualEvalStmts_sr
#print axioms MirAlloc.dualEvalStmts_inv_eval
#print axioms MirAlloc.dualEvalStmts_inv
#print axioms MirAlloc.evalFnDual_spec
#print axioms MirAlloc.ss0Of_accInv
#print axioms MirAlloc.stdDual_config_uses_stdOsFFI2
#print axioms MirAlloc.stdDual_stdOsFFI2_satisfies_contracts
#print axioms MirAlloc.and_assign_stdDual_total
#print axioms MirAlloc.or_assign_stdDual_total
#print axioms MirAlloc.and_assign_stdDual_normalOk
#print axioms MirAlloc.or_assign_stdDual_normalOk
#print axioms MirAlloc.srel_of_mBookEq
#print axioms MirAlloc.applyStore_mBookEq
#print axioms MirAlloc.storeAtRef_mBookEq
#print axioms MirAlloc.allocAcc_inv
#print axioms MirAlloc.deallocAcc_inv_zero
#print axioms MirAlloc.mBookEq_refl
#print axioms MirAlloc.deallocAcc_inv_free
#print axioms MirAlloc.freeOneAcc_inv
#print axioms MirAlloc.dropResState_free_vec
#print axioms MirAlloc.dualDoDrop_inv
