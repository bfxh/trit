import MirAllocChunkStates
import MirAllocChunksO1_Part01

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxRecDepth 100000
set_option maxHeartbeats 100000000

namespace MirAlloc
theorem chunk_OR_20_ok : parseLinesA C_OR_20 ST_OR_20 = some ST_OR_21 := by decide

theorem chunk_OR_21_ok : parseLinesA C_OR_21 ST_OR_21 = some ST_OR_22 := by decide

theorem chunk_OR_22_ok : parseLinesA C_OR_22 ST_OR_22 = some ST_OR_23 := by decide

theorem chunk_OR_23_ok : parseLinesA C_OR_23 ST_OR_23 = some ST_OR_24 := by decide

theorem chunk_OR_24_ok : parseLinesA C_OR_24 ST_OR_24 = some ST_OR_25 := by decide

theorem chunk_OR_25_ok : parseLinesA C_OR_25 ST_OR_25 = some ST_OR_26 := by decide

theorem chunk_OR_26_ok : parseLinesA C_OR_26 ST_OR_26 = some ST_OR_27 := by decide

theorem chunk_OR_27_ok : parseLinesA C_OR_27 ST_OR_27 = some ST_OR_28 := by decide

theorem chunk_OR_28_ok : parseLinesA C_OR_28 ST_OR_28 = some ST_OR_29 := by decide

theorem chunk_OR_29_ok : parseLinesA C_OR_29 ST_OR_29 = some ST_OR_30 := by decide

theorem chunk_OR_30_ok : parseLinesA C_OR_30 ST_OR_30 = some ST_OR_31 := by decide

theorem chunk_OR_31_ok : parseLinesA C_OR_31 ST_OR_31 = some ST_OR_32 := by decide

theorem chunk_OR_32_ok : parseLinesA C_OR_32 ST_OR_32 = some ST_OR_33 := by decide

theorem chunk_OR_33_ok : parseLinesA C_OR_33 ST_OR_33 = some ST_OR_34 := by decide

theorem chunk_OR_34_ok : parseLinesA C_OR_34 ST_OR_34 = some ST_OR_35 := by decide

theorem chunk_OR_35_ok : parseLinesA C_OR_35 ST_OR_35 = some ST_OR_36 := by decide

theorem chunk_OR_36_ok : parseLinesA C_OR_36 ST_OR_36 = some ST_OR_37 := by decide

theorem chunk_OR_37_ok : parseLinesA C_OR_37 ST_OR_37 = some ST_OR_38 := by decide

theorem chunk_OR_38_ok : parseLinesA C_OR_38 ST_OR_38 = some ST_OR_39 := by decide

theorem chunk_OR_39_ok : parseLinesA C_OR_39 ST_OR_39 = some ST_OR_40 := by decide

end MirAlloc
