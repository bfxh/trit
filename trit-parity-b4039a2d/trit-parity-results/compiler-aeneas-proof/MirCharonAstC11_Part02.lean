import MirCharonAstC10
import MirCharonAstC11_Part01

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
def CAS_1892 : CStmt := (CStmt.mk 1892 (CStKind.ckDrop (CPlace.mk 2 []) 148 CAB_134))

def CAS_1893 : CStmt := (CStmt.mk 1893 (CStKind.ckStorageDead 2))

def CAS_1894 : CStmt := (CStmt.mk 1894 (CStKind.ckStorageDead 1))

def CAS_1895 : CStmt := (CStmt.mk 1895 CStKind.ckUnwindResume)

def CAB_133 : CBlock := (CBlock.mk 355 [CAS_1892, CAS_1893, CAS_1894, CAS_1895])

def CAS_1896 : CStmt := (CStmt.mk 1896 (CStKind.ckCall 151 [(COperand.coMove (CPlace.mk 4 [])), (COperand.coMove (CPlace.mk 9 []))] (CPlace.mk 3 []) CAB_133))

def CAS_1897 : CStmt := (CStmt.mk 1897 (CStKind.ckStorageDead 9))

def CAS_1898 : CStmt := (CStmt.mk 1898 (CStKind.ckStorageDead 7))

def CAS_1899 : CStmt := (CStmt.mk 1899 (CStKind.ckStorageDead 5))

def CAS_1900 : CStmt := (CStmt.mk 1900 (CStKind.ckStorageDead 4))

def CAS_1901 : CStmt := (CStmt.mk 1901 (CStKind.ckStorageLive 10))

def CAS_1902 : CStmt := (CStmt.mk 1902 (CStKind.ckAssign (CPlace.mk 10 []) (CRValue.crAggregate 5 false (some 0 : Option Nat) [])))

def CAS_1903 : CStmt := (CStmt.mk 1903 (CStKind.ckAssign (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 2)]) (CRValue.crUse (COperand.coMove (CPlace.mk 10 [])))))

def CAS_1904 : CStmt := (CStmt.mk 1904 (CStKind.ckStorageDead 2))

def CAS_1905 : CStmt := (CStmt.mk 1905 (CStKind.ckStorageDead 1))

def CAS_1906 : CStmt := (CStmt.mk 1906 CStKind.ckUnwindTerminate)

def CAB_137 : CBlock := (CBlock.mk 357 [CAS_1904, CAS_1905, CAS_1906])

def CAS_1907 : CStmt := (CStmt.mk 1907 (CStKind.ckDrop (CPlace.mk 10 []) 49 CAB_137))

def CAS_1908 : CStmt := (CStmt.mk 1908 (CStKind.ckStorageDead 2))

def CAS_1909 : CStmt := (CStmt.mk 1909 (CStKind.ckStorageDead 1))

def CAS_1910 : CStmt := (CStmt.mk 1910 CStKind.ckUnwindTerminate)

def CAB_138 : CBlock := (CBlock.mk 359 [CAS_1908, CAS_1909, CAS_1910])

def CAS_1911 : CStmt := (CStmt.mk 1911 (CStKind.ckDrop (CPlace.mk 2 []) 148 CAB_138))

def CAS_1912 : CStmt := (CStmt.mk 1912 (CStKind.ckStorageDead 2))

def CAS_1913 : CStmt := (CStmt.mk 1913 (CStKind.ckStorageDead 1))

def CAS_1914 : CStmt := (CStmt.mk 1914 CStKind.ckUnwindResume)

def CAB_136 : CBlock := (CBlock.mk 362 [CAS_1903, CAS_1907, CAS_1911, CAS_1912, CAS_1913, CAS_1914])

def CAS_1915 : CStmt := (CStmt.mk 1915 (CStKind.ckDrop (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 2)]) 49 CAB_136))

def CAS_1916 : CStmt := (CStmt.mk 1916 (CStKind.ckAssign (CPlace.mk 1 [CPStep.cDeref, (CPStep.cField (none) 2)]) (CRValue.crUse (COperand.coMove (CPlace.mk 10 [])))))

def CAS_1917 : CStmt := (CStmt.mk 1917 (CStKind.ckStorageDead 2))

def CAS_1918 : CStmt := (CStmt.mk 1918 (CStKind.ckStorageDead 1))

def CAS_1919 : CStmt := (CStmt.mk 1919 CStKind.ckUnwindTerminate)

def CAB_140 : CBlock := (CBlock.mk 364 [CAS_1917, CAS_1918, CAS_1919])

def CAS_1920 : CStmt := (CStmt.mk 1920 (CStKind.ckDrop (CPlace.mk 2 []) 148 CAB_140))

def CAS_1921 : CStmt := (CStmt.mk 1921 (CStKind.ckStorageDead 2))

def CAS_1922 : CStmt := (CStmt.mk 1922 (CStKind.ckStorageDead 1))

def CAS_1923 : CStmt := (CStmt.mk 1923 CStKind.ckUnwindResume)

def CAB_139 : CBlock := (CBlock.mk 366 [CAS_1920, CAS_1921, CAS_1922, CAS_1923])

def CAS_1924 : CStmt := (CStmt.mk 1924 (CStKind.ckDrop (CPlace.mk 10 []) 49 CAB_139))

def CAS_1925 : CStmt := (CStmt.mk 1925 (CStKind.ckStorageDead 10))

def CAS_1926 : CStmt := (CStmt.mk 1926 (CStKind.ckAssign (CPlace.mk 0 []) (CRValue.crAggregate 0 true (none : Option Nat) [])))

def CAB_135 : CBlock := (CBlock.mk 370 [CAS_1897, CAS_1898, CAS_1899, CAS_1900, CAS_1901, CAS_1902, CAS_1915, CAS_1916, CAS_1924, CAS_1925, CAS_1926])

def CAS_1928 : CStmt := (CStmt.mk 1928 (CStKind.ckStorageDead 9))

def CAS_1929 : CStmt := (CStmt.mk 1929 (CStKind.ckStorageDead 7))

def CAS_1930 : CStmt := (CStmt.mk 1930 (CStKind.ckStorageDead 5))

def CAS_1931 : CStmt := (CStmt.mk 1931 (CStKind.ckStorageDead 4))

def CAS_1932 : CStmt := (CStmt.mk 1932 (CStKind.ckStorageLive 11))

def CAS_1933 : CStmt := (CStmt.mk 1933 (CStKind.ckStorageLive 12))

def CAS_1934 : CStmt := (CStmt.mk 1934 (CStKind.ckAssign (CPlace.mk 12 []) (CRValue.crUse (COperand.coMove (CPlace.mk 2 [])))))

def CAS_1935 : CStmt := (CStmt.mk 1935 (CStKind.ckAssign (CPlace.mk 11 []) (CRValue.crAggregate 5 false (some 1 : Option Nat) [(COperand.coMove (CPlace.mk 12 []))])))

def CAS_1936 : CStmt := (CStmt.mk 1936 (CStKind.ckStorageDead 2))

def CAS_1937 : CStmt := (CStmt.mk 1937 (CStKind.ckStorageDead 1))

def CAS_1938 : CStmt := (CStmt.mk 1938 CStKind.ckUnwindTerminate)

def CAB_143 : CBlock := (CBlock.mk 372 [CAS_1936, CAS_1937, CAS_1938])

def CAS_1939 : CStmt := (CStmt.mk 1939 (CStKind.ckDrop (CPlace.mk 11 []) 49 CAB_143))

def CAS_1940 : CStmt := (CStmt.mk 1940 (CStKind.ckStorageDead 2))

def CAS_1941 : CStmt := (CStmt.mk 1941 (CStKind.ckStorageDead 1))

def CAS_1942 : CStmt := (CStmt.mk 1942 CStKind.ckUnwindTerminate)

def CAB_144 : CBlock := (CBlock.mk 374 [CAS_1940, CAS_1941, CAS_1942])

def CAS_1943 : CStmt := (CStmt.mk 1943 (CStKind.ckDrop (CPlace.mk 2 []) 148 CAB_144))

end MirAlloc
