import MirCharonAstC10

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_1833 : CStmt := (CStmt.mk 1833 (CStKind.ckStorageLive 5))

def CAS_1834 : CStmt := (CStmt.mk 1834 (CStKind.ckStorageLive 6))

def CAS_1835 : CStmt := (CStmt.mk 1835 (CStKind.ckAssign (CPlace.mk 6 []) (CRValue.crUse (COperand.coCopy (CPlace.mk 4 [])))))

def CAS_1838 : CStmt := (CStmt.mk 1838 (CStKind.ckAssign (CPlace.mk 5 []) (CRValue.crBinary CBOp.cbShl (COperand.coConst (CConstVal.cIntC 1)) (COperand.coMove (CPlace.mk 6 [])))))

def CAS_1839 : CStmt := (CStmt.mk 1839 (CStKind.ckStorageDead 6))

def CAS_1840 : CStmt := (CStmt.mk 1840 (CStKind.ckAssign (CPlace.mk 7 []) (CRValue.crBinary CBOp.cbSub (COperand.coCopy (CPlace.mk 5 [])) (COperand.coConst (CConstVal.cIntC 1)))))

def CAS_1842 : CStmt := (CStmt.mk 1842 (CStKind.ckAssign (CPlace.mk 0 []) (CRValue.crUse (COperand.coMove (CPlace.mk 7 [])))))

def CAS_1843 : CStmt := (CStmt.mk 1843 (CStKind.ckStorageDead 5))

def CAS_1844 : CStmt := (CStmt.mk 1844 (CStKind.ckStorageDead 4))

def CAS_1845 : CStmt := (CStmt.mk 1845 (CStKind.ckStorageDead 2))

def CAS_1846 : CStmt := (CStmt.mk 1846 (CStKind.ckStorageDead 7))

def CAS_1849 : CStmt := (CStmt.mk 1849 (CStKind.ckStorageDead 1))

def CAS_1850 : CStmt := (CStmt.mk 1850 CStKind.ckReturn)

def CAB_127 : CBlock := (CBlock.mk 338 [CAS_1831, CAS_1832, CAS_1833, CAS_1834, CAS_1835, CAS_1838, CAS_1839, CAS_1840, CAS_1842, CAS_1843, CAS_1844, CAS_1845, CAS_1846, CAS_1849, CAS_1850])

def CAS_1851 : CStmt := (CStmt.mk 1851 (CStKind.ckSwitch (CScrutinee.csVal (COperand.coCopy (CPlace.mk 2 []))) [(Prod.mk (CPat.cpInt 0) 0)] ((some 1) : Option Nat) [CAB_126, CAB_127]))

def CAS_1852 : CStmt := (CStmt.mk 1852 (CStKind.ckAssign (CPlace.mk 0 []) (CRValue.crUse (COperand.coGlobal 6))))

def CAS_1853 : CStmt := (CStmt.mk 1853 (CStKind.ckStorageDead 2))

def CAS_1854 : CStmt := (CStmt.mk 1854 (CStKind.ckStorageDead 7))

def CAS_1857 : CStmt := (CStmt.mk 1857 (CStKind.ckStorageDead 1))

def CAS_1858 : CStmt := (CStmt.mk 1858 CStKind.ckReturn)

def CAB_125 : CBlock := (CBlock.mk 340 [CAS_1819, CAS_1822, CAS_1823, CAS_1824, CAS_1825, CAS_1828, CAS_1829, CAS_1851, CAS_1852, CAS_1853, CAS_1854, CAS_1857, CAS_1858])

def charonAst_did25 : CBody := (CBody.mk 1 CAB_125)

def CAS_1859 : CStmt := (CStmt.mk 1859 (CStKind.ckStorageLive 0))

def CAS_1860 : CStmt := (CStmt.mk 1860 (CStKind.ckStorageLive 3))

def CAS_1861 : CStmt := (CStmt.mk 1861 (CStKind.ckStorageLive 4))

def CAS_1862 : CStmt := (CStmt.mk 1862 (CStKind.ckStorageLive 5))

def CAS_1863 : CStmt := (CStmt.mk 1863 (CStKind.ckStorageLive 6))

def CAS_1864 : CStmt := (CStmt.mk 1864 (CStKind.ckStorageLive 7))

def CAS_1865 : CStmt := (CStmt.mk 1865 (CStKind.ckStorageLive 8))

def CAS_1866 : CStmt := (CStmt.mk 1866 (CStKind.ckAssign (CPlace.mk 8 []) (CRValue.crRef (CPlace.mk 2 []) CRefKind.crShared)))

def CAS_1867 : CStmt := (CStmt.mk 1867 (CStKind.ckStorageDead 2))

def CAS_1868 : CStmt := (CStmt.mk 1868 (CStKind.ckStorageDead 1))

def CAS_1869 : CStmt := (CStmt.mk 1869 CStKind.ckUnwindTerminate)

def CAB_130 : CBlock := (CBlock.mk 345 [CAS_1867, CAS_1868, CAS_1869])

def CAS_1870 : CStmt := (CStmt.mk 1870 (CStKind.ckDrop (CPlace.mk 2 []) 148 CAB_130))

def CAS_1871 : CStmt := (CStmt.mk 1871 (CStKind.ckStorageDead 2))

def CAS_1872 : CStmt := (CStmt.mk 1872 (CStKind.ckStorageDead 1))

def CAS_1873 : CStmt := (CStmt.mk 1873 CStKind.ckUnwindResume)

def CAB_129 : CBlock := (CBlock.mk 347 [CAS_1870, CAS_1871, CAS_1872, CAS_1873])

def CAS_1874 : CStmt := (CStmt.mk 1874 (CStKind.ckCall 149 [(COperand.coMove (CPlace.mk 8 []))] (CPlace.mk 7 []) CAB_129))

def CAS_1875 : CStmt := (CStmt.mk 1875 (CStKind.ckAssign (CPlace.mk 6 []) (CRValue.crRef (CPlace.mk 7 [CPStep.cDeref]) CRefKind.crShared)))

def CAS_1876 : CStmt := (CStmt.mk 1876 (CStKind.ckStorageDead 8))

def CAS_1877 : CStmt := (CStmt.mk 1877 (CStKind.ckStorageDead 2))

def CAS_1878 : CStmt := (CStmt.mk 1878 (CStKind.ckStorageDead 1))

def CAS_1879 : CStmt := (CStmt.mk 1879 CStKind.ckUnwindTerminate)

def CAB_132 : CBlock := (CBlock.mk 349 [CAS_1877, CAS_1878, CAS_1879])

def CAS_1880 : CStmt := (CStmt.mk 1880 (CStKind.ckDrop (CPlace.mk 2 []) 148 CAB_132))

def CAS_1881 : CStmt := (CStmt.mk 1881 (CStKind.ckStorageDead 2))

def CAS_1882 : CStmt := (CStmt.mk 1882 (CStKind.ckStorageDead 1))

def CAS_1883 : CStmt := (CStmt.mk 1883 CStKind.ckUnwindResume)

def CAB_131 : CBlock := (CBlock.mk 351 [CAS_1880, CAS_1881, CAS_1882, CAS_1883])

def CAS_1884 : CStmt := (CStmt.mk 1884 (CStKind.ckCall 150 [(COperand.coMove (CPlace.mk 6 []))] (CPlace.mk 5 []) CAB_131))

def CAS_1885 : CStmt := (CStmt.mk 1885 (CStKind.ckAssign (CPlace.mk 4 []) (CRValue.crRef (CPlace.mk 5 []) CRefKind.crTwoPhaseMut)))

def CAS_1886 : CStmt := (CStmt.mk 1886 (CStKind.ckStorageDead 6))

def CAS_1887 : CStmt := (CStmt.mk 1887 (CStKind.ckStorageLive 9))

def CAS_1888 : CStmt := (CStmt.mk 1888 (CStKind.ckAssign (CPlace.mk 9 []) (CRValue.crAggregate 49 false (none : Option Nat) [])))

def CAS_1889 : CStmt := (CStmt.mk 1889 (CStKind.ckStorageDead 2))

def CAS_1890 : CStmt := (CStmt.mk 1890 (CStKind.ckStorageDead 1))

def CAS_1891 : CStmt := (CStmt.mk 1891 CStKind.ckUnwindTerminate)

def CAB_134 : CBlock := (CBlock.mk 353 [CAS_1889, CAS_1890, CAS_1891])

end MirAlloc
