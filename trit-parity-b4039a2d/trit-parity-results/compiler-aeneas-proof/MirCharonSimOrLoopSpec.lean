import MirCharonSimOrCutPre

set_option linter.unusedVariables false
set_option maxHeartbeats 4000000
set_option maxRecDepth 100000

namespace MirAlloc

def OR_BODY : List CStmt := [CAS_1129, CAS_1130, CAS_1131, CAS_1132, CAS_1133, CAS_1155, CAS_1156, CAS_1160, CAS_1161, CAS_1162, CAS_1163, CAS_1164, CAS_1165, CAS_1166, CAS_1167, CAS_1168, CAS_1190, CAS_1191, CAS_1192, CAS_1193, CAS_1194, CAS_1195, CAS_1196, CAS_1197, CAS_1198, CAS_1199, CAS_1200, CAS_1201, CAS_1223, CAS_1224, CAS_1225, CAS_1226, CAS_1227, CAS_1228, CAS_1229, CAS_1230, CAS_1231, CAS_1232, CAS_1254, CAS_1255, CAS_1256, CAS_1257, CAS_1258, CAS_1259, CAS_1260, CAS_1282, CAS_1283, CAS_1284, CAS_1285, CAS_1286, CAS_1287, CAS_1288, CAS_1289, CAS_1311, CAS_1312, CAS_1313, CAS_1314, CAS_1315, CAS_1316, CAS_1317, CAS_1339, CAS_1340, CAS_1341, CAS_1342, CAS_1343, CAS_1344, CAS_1345, CAS_1346, CAS_1347, CAS_1348, CAS_1349, CAS_1371, CAS_1372, CAS_1373, CAS_1374, CAS_1375, CAS_1376, CAS_1510, CAS_1511, CAS_1512, CAS_1513, CAS_1514, CAS_1515, CAS_1516, CAS_1517, CAS_1518, CAS_1519, CAS_1520, CAS_1521, CAS_1522, CAS_1544, CAS_1545, CAS_1546, CAS_1547, CAS_1548, CAS_1549, CAS_1550, CAS_1551, CAS_1592, CAS_1593, CAS_1594, CAS_1595, CAS_1596, CAS_1597, CAS_1598, CAS_1599, CAS_1600, CAS_1601, CAS_1602, CAS_1605]

theorem or8_o_spec (o1 o2 x1 x2 m : W) (algTag : Nat) (h : algTag ≠ 2) :
    (BitVec.and (BitVec.or o1 o2) m) = (specWordOr o1 o2 x1 x2 m algTag).1 := by
  simp [specWordOr, h]

theorem or8_x_spec (o1 o2 x1 x2 m : W) (algTag : Nat) (h : algTag ≠ 2) :
    (BitVec.and (BitVec.not (BitVec.or (BitVec.and (BitVec.or o1 o2) m)
      (BitVec.and (BitVec.and (BitVec.and (BitVec.not o1) (BitVec.not x1))
        (BitVec.and (BitVec.not o2) (BitVec.not x2))) m))) m)
      = (specWordOr o1 o2 x1 x2 m algTag).2 := by
  simp [specWordOr, h]

theorem or9_x_spec (o1 o2 x1 x2 m : W) (algTag : Nat) (h : algTag = 2) :
    (BitVec.and (BitVec.or x1 x2) m) = (specWordOr o1 o2 x1 x2 m algTag).2 := by
  subst h; simp [specWordOr]

theorem or9_o_spec (o1 o2 x1 x2 m : W) (algTag : Nat) (h : algTag = 2) :
    (BitVec.and (BitVec.and (BitVec.or o1 o2) (BitVec.not (BitVec.and (BitVec.or x1 x2) m))) m)
      = (specWordOr o1 o2 x1 x2 m algTag).1 := by
  subst h; simp [specWordOr]

end MirAlloc
