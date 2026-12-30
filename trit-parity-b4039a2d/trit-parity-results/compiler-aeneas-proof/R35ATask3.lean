import R35ALeavesAll
import R35ATask0
import R35ATask1

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35L_123_B73 (extra : List Nat) : List Nat := extra
def R35L_123_B72 (extra : List Nat) : List Nat := 44 :: extra
def R35L_123_B71 (extra : List Nat) : List Nat := 125 :: (R35L_123_B72 extra)
def R35L_123_B70 (extra : List Nat) : List Nat := 93 :: (R35L_123_B71 extra)
def R35L_123_B69 (extra : List Nat) : List Nat := 91 :: (R35L_123_B70 extra)
def R35L_123_B68 (extra : List Nat) : List Nat := 58 :: (R35L_123_B69 extra)
def R35L_123_B67 (extra : List Nat) : List Nat := 99 :: 111 :: 109 :: 109 :: 101 :: 110 :: 116 :: 115 :: 95 :: 98 :: 101 :: 102 :: 111 :: 114 :: 101 :: 34 :: (R35L_123_B68 extra)
def R35L_123_B66 (extra : List Nat) : List Nat := 34 :: (R35L_123_B67 extra)
def R35L_123_B65 (extra : List Nat) : List Nat := 44 :: (R35L_123_B66 extra)
def R35L_123_B64 (extra : List Nat) : List Nat := 125 :: (R35L_123_B65 extra)
def R35L_123_B63 (extra : List Nat) : List Nat := 125 :: (R35L_123_B64 extra)
def R35L_123_B62 (extra : List Nat) : List Nat := 93 :: (R35L_123_B63 extra)
def R35L_123_B61 (extra : List Nat) : List Nat := 100 :: 34 :: 58 :: 53 :: 51 :: 44 :: 34 :: 115 :: 116 :: 97 :: 116 :: 101 :: 109 :: 101 :: 110 :: 116 :: 115 :: 34 :: 58 :: 91 :: 93 :: 125 :: (R35L_123_B62 extra)
def R35L_123_B60 (extra : List Nat) : List Nat := 34 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 51 :: 53 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 55 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 51 :: 53 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 51 :: 53 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 44 :: 34 :: 105 :: (R35L_123_B61 extra)
def R35L_123_B59 (extra : List Nat) : List Nat := 123 :: (R35L_123_B60 extra)
def R35L_123_B58 (extra : List Nat) : List Nat := 44 :: (R35L_123_B59 extra)
def R35L_123_B57 (extra : List Nat) : List Nat := 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 44 :: 34 :: 105 :: 100 :: 34 :: 58 :: 50 :: 54 :: 54 :: 44 :: 34 :: 107 :: 105 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 66 :: 114 :: 101 :: 97 :: 107 :: 34 :: 58 :: 48 :: 125 :: 44 :: 34 :: 99 :: 111 :: 109 :: 109 :: 101 :: 110 :: 116 :: 115 :: 95 :: 98 :: 101 :: 102 :: 111 :: 114 :: 101 :: 34 :: 58 :: 91 :: 93 :: 125 :: 93 :: 125 :: (R35L_123_B58 extra)
def R35L_123_B56 (extra : List Nat) : List Nat := 100 :: 34 :: 58 :: 53 :: 50 :: 44 :: 34 :: 115 :: 116 :: 97 :: 116 :: 101 :: 109 :: 101 :: 110 :: 116 :: 115 :: 34 :: 58 :: 91 :: 123 :: 34 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 51 :: 53 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 55 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 51 :: 53 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 51 :: 53 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: (R35L_123_B57 extra)
def R35L_123_B55 (extra : List Nat) : List Nat := 34 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 51 :: 53 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 55 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 51 :: 53 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 51 :: 53 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 44 :: 34 :: 105 :: (R35L_123_B56 extra)
def R35L_123_B54 (extra : List Nat) : List Nat := 123 :: (R35L_123_B55 extra)
def R35L_123_B53 (extra : List Nat) : List Nat := 91 :: (R35L_123_B54 extra)
def R35L_123_B52 (extra : List Nat) : List Nat := 58 :: (R35L_123_B53 extra)
def R35L_123_B51 (extra : List Nat) : List Nat := 98 :: 114 :: 97 :: 110 :: 99 :: 104 :: 101 :: 115 :: 34 :: (R35L_123_B52 extra)
def R35L_123_B50 (extra : List Nat) : List Nat := 34 :: (R35L_123_B51 extra)
def R35L_123_B49 (extra : List Nat) : List Nat := 44 :: (R35L_123_B50 extra)
def R35L_123_B48 (extra : List Nat) : List Nat := 125 :: (R35L_123_B49 extra)
def R35L_123_B47 (extra : List Nat) : List Nat := 117 :: 108 :: 108 :: (R35L_123_B48 extra)
def R35L_123_B46 (extra : List Nat) : List Nat := 110 :: (R35L_123_B47 extra)
def R35L_123_B45 (extra : List Nat) : List Nat := 58 :: (R35L_123_B46 extra)
def R35L_123_B44 (extra : List Nat) : List Nat := 102 :: 97 :: 108 :: 108 :: 98 :: 97 :: 99 :: 107 :: 34 :: (R35L_123_B45 extra)
def R35L_123_B43 (extra : List Nat) : List Nat := 34 :: (R35L_123_B44 extra)
def R35L_123_B42 (extra : List Nat) : List Nat := 44 :: (R35L_123_B43 extra)
def R35L_123_B41 (extra : List Nat) : List Nat := 125 :: 125 :: 125 :: 44 :: 49 :: 93 :: 93 :: (R35L_123_B42 extra)
def R35L_123_B40 (extra : List Nat) : List Nat := 34 :: 85 :: 115 :: 105 :: 122 :: 101 :: 34 :: 125 :: 125 :: 125 :: 125 :: 93 :: 44 :: 34 :: 99 :: 111 :: 110 :: 115 :: 116 :: 95 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 114 :: 97 :: 105 :: 116 :: 95 :: 114 :: 101 :: 102 :: 115 :: 34 :: 58 :: 91 :: 93 :: 125 :: 44 :: 34 :: 98 :: 117 :: 105 :: 108 :: 116 :: 105 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 44 :: 49 :: 93 :: 125 :: 44 :: 34 :: 116 :: 121 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 83 :: 99 :: 97 :: 108 :: 97 :: 114 :: 34 :: 58 :: 123 :: 34 :: 73 :: 110 :: 116 :: 101 :: 103 :: 101 :: 114 :: 34 :: 58 :: 123 :: 34 :: 83 :: 105 :: 103 :: 110 :: 101 :: 100 :: 34 :: 58 :: 34 :: 73 :: 115 :: 105 :: 122 :: 101 :: 34 :: 125 :: 125 :: 125 :: (R35L_123_B41 extra)
def R35L_123_B39 (extra : List Nat) : List Nat := 48 :: 93 :: 44 :: 91 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 107 :: 105 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 68 :: 105 :: 115 :: 99 :: 114 :: 105 :: 109 :: 105 :: 110 :: 97 :: 110 :: 116 :: 34 :: 58 :: 91 :: 123 :: 34 :: 105 :: 100 :: 34 :: 58 :: 53 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 123 :: 34 :: 114 :: 101 :: 103 :: 105 :: 111 :: 110 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 121 :: 112 :: 101 :: 115 :: 34 :: 58 :: 91 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 83 :: 99 :: 97 :: 108 :: 97 :: 114 :: 34 :: 58 :: 123 :: 34 :: 73 :: 110 :: 116 :: 101 :: 103 :: 101 :: 114 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 115 :: 105 :: 103 :: 110 :: 101 :: 100 :: 34 :: 58 :: (R35L_123_B40 extra)
def R35L_123_B38 (extra : List Nat) : List Nat := 122 :: 101 :: 34 :: 125 :: 125 :: 125 :: 125 :: 93 :: 44 :: 34 :: 99 :: 111 :: 110 :: 115 :: 116 :: 95 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 114 :: 97 :: 105 :: 116 :: 95 :: 114 :: 101 :: 102 :: 115 :: 34 :: 58 :: 91 :: 93 :: 125 :: 44 :: 34 :: 98 :: 117 :: 105 :: 108 :: 116 :: 105 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 44 :: 48 :: 93 :: 125 :: 44 :: 34 :: 116 :: 121 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 83 :: 99 :: 97 :: 108 :: 97 :: 114 :: 34 :: 58 :: 123 :: 34 :: 73 :: 110 :: 116 :: 101 :: 103 :: 101 :: 114 :: 34 :: 58 :: 123 :: 34 :: 83 :: 105 :: 103 :: 110 :: 101 :: 100 :: 34 :: 58 :: 34 :: 73 :: 115 :: 105 :: 122 :: 101 :: 34 :: 125 :: 125 :: 125 :: 125 :: 125 :: 125 :: 44 :: (R35L_123_B39 extra)
def R35L_123_B37 (extra : List Nat) : List Nat := 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 107 :: 105 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 68 :: 105 :: 115 :: 99 :: 114 :: 105 :: 109 :: 105 :: 110 :: 97 :: 110 :: 116 :: 34 :: 58 :: 91 :: 123 :: 34 :: 105 :: 100 :: 34 :: 58 :: 53 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 123 :: 34 :: 114 :: 101 :: 103 :: 105 :: 111 :: 110 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 121 :: 112 :: 101 :: 115 :: 34 :: 58 :: 91 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 83 :: 99 :: 97 :: 108 :: 97 :: 114 :: 34 :: 58 :: 123 :: 34 :: 73 :: 110 :: 116 :: 101 :: 103 :: 101 :: 114 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 115 :: 105 :: 103 :: 110 :: 101 :: 100 :: 34 :: 58 :: 34 :: 85 :: 115 :: 105 :: (R35L_123_B38 extra)
def R35L_123_B36 (extra : List Nat) : List Nat := 91 :: (R35L_123_B37 extra)
def R35L_123_B35 (extra : List Nat) : List Nat := 91 :: (R35L_123_B36 extra)
def R35L_123_B34 (extra : List Nat) : List Nat := 58 :: (R35L_123_B35 extra)
def R35L_123_B33 (extra : List Nat) : List Nat := 98 :: 114 :: 97 :: 110 :: 99 :: 104 :: 101 :: 115 :: 34 :: (R35L_123_B34 extra)
def R35L_123_B32 (extra : List Nat) : List Nat := 34 :: (R35L_123_B33 extra)
def R35L_123_B31 (extra : List Nat) : List Nat := 44 :: (R35L_123_B32 extra)
def R35L_123_B30 (extra : List Nat) : List Nat := 116 :: 101 :: 103 :: 101 :: 114 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 115 :: 105 :: 103 :: 110 :: 101 :: 100 :: 34 :: 58 :: 34 :: 85 :: 115 :: 105 :: 122 :: 101 :: 34 :: 125 :: 125 :: 125 :: 125 :: 93 :: 44 :: 34 :: 99 :: 111 :: 110 :: 115 :: 116 :: 95 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 114 :: 97 :: 105 :: 116 :: 95 :: 114 :: 101 :: 102 :: 115 :: 34 :: 58 :: 91 :: 93 :: 125 :: 44 :: 34 :: 98 :: 117 :: 105 :: 108 :: 116 :: 105 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 125 :: 125 :: 125 :: (R35L_123_B31 extra)
def R35L_123_B29 (extra : List Nat) : List Nat := 34 :: 68 :: 105 :: 115 :: 99 :: 114 :: 105 :: 109 :: 105 :: 110 :: 97 :: 110 :: 116 :: 34 :: 58 :: 123 :: 34 :: 107 :: 105 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 76 :: 111 :: 99 :: 97 :: 108 :: 34 :: 58 :: 50 :: 55 :: 125 :: 44 :: 34 :: 116 :: 121 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 65 :: 100 :: 116 :: 34 :: 58 :: 123 :: 34 :: 105 :: 100 :: 34 :: 58 :: 53 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 123 :: 34 :: 114 :: 101 :: 103 :: 105 :: 111 :: 110 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 121 :: 112 :: 101 :: 115 :: 34 :: 58 :: 91 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 83 :: 99 :: 97 :: 108 :: 97 :: 114 :: 34 :: 58 :: 123 :: 34 :: 73 :: 110 :: (R35L_123_B30 extra)
def R35L_123_B28 (extra : List Nat) : List Nat := 123 :: (R35L_123_B29 extra)
def R35L_123_B27 (extra : List Nat) : List Nat := 58 :: (R35L_123_B28 extra)
def R35L_123_B26 (extra : List Nat) : List Nat := 115 :: 99 :: 114 :: 117 :: 116 :: 105 :: 110 :: 101 :: 101 :: 34 :: (R35L_123_B27 extra)
def R35L_123_B25 (extra : List Nat) : List Nat := 34 :: (R35L_123_B26 extra)
def R35L_123_B24 (extra : List Nat) : List Nat := 123 :: (R35L_123_B25 extra)
def R35L_123_B23 (extra : List Nat) : List Nat := 58 :: (R35L_123_B24 extra)
def R35L_123_B22 (extra : List Nat) : List Nat := 100 :: 97 :: 116 :: 97 :: 34 :: (R35L_123_B23 extra)
def R35L_123_B21 (extra : List Nat) : List Nat := 34 :: (R35L_123_B22 extra)
def R35L_123_B20 (extra : List Nat) : List Nat := 123 :: (R35L_123_B21 extra)
def R35L_123_B19 (extra : List Nat) : List Nat := 58 :: (R35L_123_B20 extra)
def R35L_123_B18 (extra : List Nat) : List Nat := 83 :: 119 :: 105 :: 116 :: 99 :: 104 :: 34 :: (R35L_123_B19 extra)
def R35L_123_B17 (extra : List Nat) : List Nat := 34 :: (R35L_123_B18 extra)
def R35L_123_B16 (extra : List Nat) : List Nat := 123 :: (R35L_123_B17 extra)
def R35L_123_B15 (extra : List Nat) : List Nat := 58 :: (R35L_123_B16 extra)
def R35L_123_B14 (extra : List Nat) : List Nat := 107 :: 105 :: 110 :: 100 :: 34 :: (R35L_123_B15 extra)
def R35L_123_B13 (extra : List Nat) : List Nat := 34 :: (R35L_123_B14 extra)
def R35L_123_B12 (extra : List Nat) : List Nat := 44 :: (R35L_123_B13 extra)
def R35L_123_B11 (extra : List Nat) : List Nat := 54 :: 56 :: (R35L_123_B12 extra)
def R35L_123_B10 (extra : List Nat) : List Nat := 50 :: (R35L_123_B11 extra)
def R35L_123_B9 (extra : List Nat) : List Nat := 58 :: (R35L_123_B10 extra)
def R35L_123_B8 (extra : List Nat) : List Nat := 105 :: 100 :: 34 :: (R35L_123_B9 extra)
def R35L_123_B7 (extra : List Nat) : List Nat := 34 :: (R35L_123_B8 extra)
def R35L_123_B6 (extra : List Nat) : List Nat := 44 :: (R35L_123_B7 extra)
def R35L_123_B5 (extra : List Nat) : List Nat := 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 51 :: 53 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 55 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 51 :: 53 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 51 :: 53 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: (R35L_123_B6 extra)
def R35L_123_B4 (extra : List Nat) : List Nat := 123 :: (R35L_123_B5 extra)
def R35L_123_B3 (extra : List Nat) : List Nat := 58 :: (R35L_123_B4 extra)
def R35L_123_B2 (extra : List Nat) : List Nat := 115 :: 112 :: 97 :: 110 :: 34 :: (R35L_123_B3 extra)
def R35L_123_B1 (extra : List Nat) : List Nat := 34 :: (R35L_123_B2 extra)
def R35L_123_B0 (extra : List Nat) : List Nat := 123 :: (R35L_123_B1 extra)
def R35TAST_123 : (CStmt) := ((CStmt.mk (R35ACA_880) ((CStKind.ckSwitch (R35ACA_894) (R35ACA_899) ((none : Option Nat)) ([R35TAST_124, R35TAST_125])))))
theorem R35L_123_LR0 : ∀ extra : List Nat, ((sExpectLitM [123] (999935))) ((R35L_123_B0 extra)) = some ((), (R35L_123_B1 extra)) := by
  intro extra
  have h1 : (R35L_123_B0 extra) = R35ACS_873 ++ 34 :: (R35L_123_B2 extra) := by rfl
  have h2 : (R35L_123_B1 extra) = 34 :: (R35L_123_B2 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [123] (999935))) u) h1) (Eq.trans (hlift_R35A_873 (R35L_123_B2 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR1 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999935))) ((R35L_123_B1 extra)) = some ((), (R35L_123_B3 extra)) := by
  intro extra
  have h1 : (R35L_123_B1 extra) = R35ACS_874 ++ 58 :: (R35L_123_B4 extra) := by rfl
  have h2 : (R35L_123_B3 extra) = 58 :: (R35L_123_B4 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 115, 112, 97, 110, 34] (999935))) u) h1) (Eq.trans (hlift_R35A_874 (R35L_123_B4 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR2 : ∀ extra : List Nat, ((sExpectLitM [58] (999935))) ((R35L_123_B3 extra)) = some ((), (R35L_123_B4 extra)) := by
  intro extra
  have h1 : (R35L_123_B3 extra) = R35ACS_875 ++ 123 :: (R35L_123_B5 extra) := by rfl
  have h2 : (R35L_123_B4 extra) = 123 :: (R35L_123_B5 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999935))) u) h1) (Eq.trans (hlift_R35A_875 (R35L_123_B5 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR3 : ∀ extra : List Nat, (cSkipVal 999935) ((R35L_123_B4 extra)) = some (R35ACA_876, (R35L_123_B6 extra)) := by
  intro extra
  have h1 : (R35L_123_B4 extra) = R35ACS_876 ++ 44 :: (R35L_123_B7 extra) := by rfl
  have h2 : (R35L_123_B6 extra) = 44 :: (R35L_123_B7 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cSkipVal 999935) u) h1) (Eq.trans (hlift_R35A_876 (R35L_123_B7 extra)) (congrArg (fun r : List Nat => some (R35ACA_876, r)) h2.symm))

theorem R35L_123_LR4 : ∀ extra : List Nat, ((sExpectLitM [44] (999935))) ((R35L_123_B6 extra)) = some ((), (R35L_123_B7 extra)) := by
  intro extra
  have h1 : (R35L_123_B6 extra) = R35ACS_877 ++ 34 :: (R35L_123_B8 extra) := by rfl
  have h2 : (R35L_123_B7 extra) = 34 :: (R35L_123_B8 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999935))) u) h1) (Eq.trans (hlift_R35A_877 (R35L_123_B8 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR5 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999935))) ((R35L_123_B7 extra)) = some ((), (R35L_123_B9 extra)) := by
  intro extra
  have h1 : (R35L_123_B7 extra) = R35ACS_878 ++ 58 :: (R35L_123_B10 extra) := by rfl
  have h2 : (R35L_123_B9 extra) = 58 :: (R35L_123_B10 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 105, 100, 34] (999935))) u) h1) (Eq.trans (hlift_R35A_878 (R35L_123_B10 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR6 : ∀ extra : List Nat, ((sExpectLitM [58] (999935))) ((R35L_123_B9 extra)) = some ((), (R35L_123_B10 extra)) := by
  intro extra
  have h1 : (R35L_123_B9 extra) = R35ACS_879 ++ 50 :: (R35L_123_B11 extra) := by rfl
  have h2 : (R35L_123_B10 extra) = 50 :: (R35L_123_B11 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999935))) u) h1) (Eq.trans (hlift_R35A_879 (R35L_123_B11 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR7 : ∀ extra : List Nat, (cNat 999935) ((R35L_123_B10 extra)) = some (R35ACA_880, (R35L_123_B12 extra)) := by
  intro extra
  have h1 : (R35L_123_B10 extra) = R35ACS_880 ++ 44 :: (R35L_123_B13 extra) := by rfl
  have h2 : (R35L_123_B12 extra) = 44 :: (R35L_123_B13 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cNat 999935) u) h1) (Eq.trans (hlift_R35A_880 (R35L_123_B13 extra)) (congrArg (fun r : List Nat => some (R35ACA_880, r)) h2.symm))

theorem R35L_123_LR8 : ∀ extra : List Nat, ((sExpectLitM [44] (999935))) ((R35L_123_B12 extra)) = some ((), (R35L_123_B13 extra)) := by
  intro extra
  have h1 : (R35L_123_B12 extra) = R35ACS_881 ++ 34 :: (R35L_123_B14 extra) := by rfl
  have h2 : (R35L_123_B13 extra) = 34 :: (R35L_123_B14 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999935))) u) h1) (Eq.trans (hlift_R35A_881 (R35L_123_B14 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR9 : ∀ extra : List Nat, ((sExpectLitM [34, 107, 105, 110, 100, 34] (999935))) ((R35L_123_B13 extra)) = some ((), (R35L_123_B15 extra)) := by
  intro extra
  have h1 : (R35L_123_B13 extra) = R35ACS_882 ++ 58 :: (R35L_123_B16 extra) := by rfl
  have h2 : (R35L_123_B15 extra) = 58 :: (R35L_123_B16 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 107, 105, 110, 100, 34] (999935))) u) h1) (Eq.trans (hlift_R35A_882 (R35L_123_B16 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR10 : ∀ extra : List Nat, ((sExpectLitM [58] (999935))) ((R35L_123_B15 extra)) = some ((), (R35L_123_B16 extra)) := by
  intro extra
  have h1 : (R35L_123_B15 extra) = R35ACS_883 ++ 123 :: (R35L_123_B17 extra) := by rfl
  have h2 : (R35L_123_B16 extra) = 123 :: (R35L_123_B17 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999935))) u) h1) (Eq.trans (hlift_R35A_883 (R35L_123_B17 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR11 : ∀ extra : List Nat, ((sSkipWsM (999934))) ((R35L_123_B16 extra)) = some ((), (R35L_123_B16 extra)) := by
  intro extra
  have h1 : (R35L_123_B16 extra) = R35ACS_884 ++ 123 :: (R35L_123_B17 extra) := by rfl
  have h2 : (R35L_123_B16 extra) = 123 :: (R35L_123_B17 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sSkipWsM (999934))) u) h1) (Eq.trans (hlift_R35A_884 (R35L_123_B17 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR12 : ∀ extra : List Nat, ((sExpectLitM [123] (999934))) ((R35L_123_B16 extra)) = some ((), (R35L_123_B17 extra)) := by
  intro extra
  have h1 : (R35L_123_B16 extra) = R35ACS_885 ++ 34 :: (R35L_123_B18 extra) := by rfl
  have h2 : (R35L_123_B17 extra) = 34 :: (R35L_123_B18 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [123] (999934))) u) h1) (Eq.trans (hlift_R35A_885 (R35L_123_B18 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR13 : ∀ extra : List Nat, (cStrBytes 999934) ((R35L_123_B17 extra)) = some (R35ACA_886, (R35L_123_B19 extra)) := by
  intro extra
  have h1 : (R35L_123_B17 extra) = R35ACS_886 ++ 58 :: (R35L_123_B20 extra) := by rfl
  have h2 : (R35L_123_B19 extra) = 58 :: (R35L_123_B20 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cStrBytes 999934) u) h1) (Eq.trans (hlift_R35A_886 (R35L_123_B20 extra)) (congrArg (fun r : List Nat => some (R35ACA_886, r)) h2.symm))

theorem R35L_123_LR14 : ∀ extra : List Nat, ((sExpectLitM [58] (999934))) ((R35L_123_B19 extra)) = some ((), (R35L_123_B20 extra)) := by
  intro extra
  have h1 : (R35L_123_B19 extra) = R35ACS_887 ++ 123 :: (R35L_123_B21 extra) := by rfl
  have h2 : (R35L_123_B20 extra) = 123 :: (R35L_123_B21 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999934))) u) h1) (Eq.trans (hlift_R35A_887 (R35L_123_B21 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR15 : ∀ extra : List Nat, ((sExpectLitM [123] (999934))) ((R35L_123_B20 extra)) = some ((), (R35L_123_B21 extra)) := by
  intro extra
  have h1 : (R35L_123_B20 extra) = R35ACS_888 ++ 34 :: (R35L_123_B22 extra) := by rfl
  have h2 : (R35L_123_B21 extra) = 34 :: (R35L_123_B22 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [123] (999934))) u) h1) (Eq.trans (hlift_R35A_888 (R35L_123_B22 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR16 : ∀ extra : List Nat, ((sExpectLitM [34, 100, 97, 116, 97, 34] (999934))) ((R35L_123_B21 extra)) = some ((), (R35L_123_B23 extra)) := by
  intro extra
  have h1 : (R35L_123_B21 extra) = R35ACS_889 ++ 58 :: (R35L_123_B24 extra) := by rfl
  have h2 : (R35L_123_B23 extra) = 58 :: (R35L_123_B24 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 100, 97, 116, 97, 34] (999934))) u) h1) (Eq.trans (hlift_R35A_889 (R35L_123_B24 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR17 : ∀ extra : List Nat, ((sExpectLitM [58] (999934))) ((R35L_123_B23 extra)) = some ((), (R35L_123_B24 extra)) := by
  intro extra
  have h1 : (R35L_123_B23 extra) = R35ACS_890 ++ 123 :: (R35L_123_B25 extra) := by rfl
  have h2 : (R35L_123_B24 extra) = 123 :: (R35L_123_B25 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999934))) u) h1) (Eq.trans (hlift_R35A_890 (R35L_123_B25 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR18 : ∀ extra : List Nat, ((sExpectLitM [123] (999934))) ((R35L_123_B24 extra)) = some ((), (R35L_123_B25 extra)) := by
  intro extra
  have h1 : (R35L_123_B24 extra) = R35ACS_891 ++ 34 :: (R35L_123_B26 extra) := by rfl
  have h2 : (R35L_123_B25 extra) = 34 :: (R35L_123_B26 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [123] (999934))) u) h1) (Eq.trans (hlift_R35A_891 (R35L_123_B26 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR19 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999934))) ((R35L_123_B25 extra)) = some ((), (R35L_123_B27 extra)) := by
  intro extra
  have h1 : (R35L_123_B25 extra) = R35ACS_892 ++ 58 :: (R35L_123_B28 extra) := by rfl
  have h2 : (R35L_123_B27 extra) = 58 :: (R35L_123_B28 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999934))) u) h1) (Eq.trans (hlift_R35A_892 (R35L_123_B28 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR20 : ∀ extra : List Nat, ((sExpectLitM [58] (999934))) ((R35L_123_B27 extra)) = some ((), (R35L_123_B28 extra)) := by
  intro extra
  have h1 : (R35L_123_B27 extra) = R35ACS_893 ++ 123 :: (R35L_123_B29 extra) := by rfl
  have h2 : (R35L_123_B28 extra) = 123 :: (R35L_123_B29 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999934))) u) h1) (Eq.trans (hlift_R35A_893 (R35L_123_B29 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR21 : ∀ extra : List Nat, (cScr 999934) ((R35L_123_B28 extra)) = some (R35ACA_894, (R35L_123_B31 extra)) := by
  intro extra
  have h1 : (R35L_123_B28 extra) = R35ACS_894 ++ 44 :: (R35L_123_B32 extra) := by rfl
  have h2 : (R35L_123_B31 extra) = 44 :: (R35L_123_B32 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cScr 999934) u) h1) (Eq.trans (hlift_R35A_894 (R35L_123_B32 extra)) (congrArg (fun r : List Nat => some (R35ACA_894, r)) h2.symm))

theorem R35L_123_LR22 : ∀ extra : List Nat, ((sExpectLitM [44] (999934))) ((R35L_123_B31 extra)) = some ((), (R35L_123_B32 extra)) := by
  intro extra
  have h1 : (R35L_123_B31 extra) = R35ACS_895 ++ 34 :: (R35L_123_B33 extra) := by rfl
  have h2 : (R35L_123_B32 extra) = 34 :: (R35L_123_B33 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999934))) u) h1) (Eq.trans (hlift_R35A_895 (R35L_123_B33 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR23 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999934))) ((R35L_123_B32 extra)) = some ((), (R35L_123_B34 extra)) := by
  intro extra
  have h1 : (R35L_123_B32 extra) = R35ACS_896 ++ 58 :: (R35L_123_B35 extra) := by rfl
  have h2 : (R35L_123_B34 extra) = 58 :: (R35L_123_B35 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999934))) u) h1) (Eq.trans (hlift_R35A_896 (R35L_123_B35 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR24 : ∀ extra : List Nat, ((sExpectLitM [58] (999934))) ((R35L_123_B34 extra)) = some ((), (R35L_123_B35 extra)) := by
  intro extra
  have h1 : (R35L_123_B34 extra) = R35ACS_897 ++ 91 :: (R35L_123_B36 extra) := by rfl
  have h2 : (R35L_123_B35 extra) = 91 :: (R35L_123_B36 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999934))) u) h1) (Eq.trans (hlift_R35A_897 (R35L_123_B36 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR25 : ∀ extra : List Nat, ((sExpectLitM [91] (999934))) ((R35L_123_B35 extra)) = some ((), (R35L_123_B36 extra)) := by
  intro extra
  have h1 : (R35L_123_B35 extra) = R35ACS_898 ++ 91 :: (R35L_123_B37 extra) := by rfl
  have h2 : (R35L_123_B36 extra) = 91 :: (R35L_123_B37 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [91] (999934))) u) h1) (Eq.trans (hlift_R35A_898 (R35L_123_B37 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR26 : ∀ extra : List Nat, (cPatBrListLoop 999934 (true) (([] : List (CPat × Nat)))) ((R35L_123_B36 extra)) = some (R35ACA_899, (R35L_123_B42 extra)) := by
  intro extra
  have h1 : (R35L_123_B36 extra) = R35ACS_899 ++ 44 :: (R35L_123_B43 extra) := by rfl
  have h2 : (R35L_123_B42 extra) = 44 :: (R35L_123_B43 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cPatBrListLoop 999934 (true) (([] : List (CPat × Nat)))) u) h1) (Eq.trans (hlift_R35A_899 (R35L_123_B43 extra)) (congrArg (fun r : List Nat => some (R35ACA_899, r)) h2.symm))

theorem R35L_123_LR27 : ∀ extra : List Nat, ((sExpectLitM [44] (999934))) ((R35L_123_B42 extra)) = some ((), (R35L_123_B43 extra)) := by
  intro extra
  have h1 : (R35L_123_B42 extra) = R35ACS_900 ++ 34 :: (R35L_123_B44 extra) := by rfl
  have h2 : (R35L_123_B43 extra) = 34 :: (R35L_123_B44 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999934))) u) h1) (Eq.trans (hlift_R35A_900 (R35L_123_B44 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR28 : ∀ extra : List Nat, ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999934))) ((R35L_123_B43 extra)) = some ((), (R35L_123_B45 extra)) := by
  intro extra
  have h1 : (R35L_123_B43 extra) = R35ACS_901 ++ 58 :: (R35L_123_B46 extra) := by rfl
  have h2 : (R35L_123_B45 extra) = 58 :: (R35L_123_B46 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999934))) u) h1) (Eq.trans (hlift_R35A_901 (R35L_123_B46 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR29 : ∀ extra : List Nat, ((sExpectLitM [58] (999934))) ((R35L_123_B45 extra)) = some ((), (R35L_123_B46 extra)) := by
  intro extra
  have h1 : (R35L_123_B45 extra) = R35ACS_902 ++ 110 :: (R35L_123_B47 extra) := by rfl
  have h2 : (R35L_123_B46 extra) = 110 :: (R35L_123_B47 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999934))) u) h1) (Eq.trans (hlift_R35A_902 (R35L_123_B47 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR30 : ∀ extra : List Nat, ((sExpectLitM [110, 117, 108, 108] (999934))) ((R35L_123_B46 extra)) = some ((), (R35L_123_B48 extra)) := by
  intro extra
  have h1 : (R35L_123_B46 extra) = R35ACS_903 ++ 125 :: (R35L_123_B49 extra) := by rfl
  have h2 : (R35L_123_B48 extra) = 125 :: (R35L_123_B49 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [110, 117, 108, 108] (999934))) u) h1) (Eq.trans (hlift_R35A_903 (R35L_123_B49 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR31 : ∀ extra : List Nat, ((sExpectLitM [125] (999934))) ((R35L_123_B48 extra)) = some ((), (R35L_123_B49 extra)) := by
  intro extra
  have h1 : (R35L_123_B48 extra) = R35ACS_904 ++ 44 :: (R35L_123_B50 extra) := by rfl
  have h2 : (R35L_123_B49 extra) = 44 :: (R35L_123_B50 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [125] (999934))) u) h1) (Eq.trans (hlift_R35A_904 (R35L_123_B50 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR32 : ∀ extra : List Nat, ((sExpectLitM [44] (999934))) ((R35L_123_B49 extra)) = some ((), (R35L_123_B50 extra)) := by
  intro extra
  have h1 : (R35L_123_B49 extra) = R35ACS_905 ++ 34 :: (R35L_123_B51 extra) := by rfl
  have h2 : (R35L_123_B50 extra) = 34 :: (R35L_123_B51 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999934))) u) h1) (Eq.trans (hlift_R35A_905 (R35L_123_B51 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR33 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999934))) ((R35L_123_B50 extra)) = some ((), (R35L_123_B52 extra)) := by
  intro extra
  have h1 : (R35L_123_B50 extra) = R35ACS_906 ++ 58 :: (R35L_123_B53 extra) := by rfl
  have h2 : (R35L_123_B52 extra) = 58 :: (R35L_123_B53 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999934))) u) h1) (Eq.trans (hlift_R35A_906 (R35L_123_B53 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR34 : ∀ extra : List Nat, ((sExpectLitM [58] (999934))) ((R35L_123_B52 extra)) = some ((), (R35L_123_B53 extra)) := by
  intro extra
  have h1 : (R35L_123_B52 extra) = R35ACS_907 ++ 91 :: (R35L_123_B54 extra) := by rfl
  have h2 : (R35L_123_B53 extra) = 91 :: (R35L_123_B54 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999934))) u) h1) (Eq.trans (hlift_R35A_907 (R35L_123_B54 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR35 : ∀ extra : List Nat, ((sExpectLitM [91] (999934))) ((R35L_123_B53 extra)) = some ((), (R35L_123_B54 extra)) := by
  intro extra
  have h1 : (R35L_123_B53 extra) = R35ACS_908 ++ 123 :: (R35L_123_B55 extra) := by rfl
  have h2 : (R35L_123_B54 extra) = 123 :: (R35L_123_B55 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [91] (999934))) u) h1) (Eq.trans (hlift_R35A_908 (R35L_123_B55 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR36 : ∀ extra : List Nat, (sSkipWsM 999933) ((R35L_123_B54 extra)) = some ((), (R35L_123_B54 extra)) := by
  intro extra
  have h1 : (R35L_123_B54 extra) = R35ACS_909 ++ 123 :: (R35L_123_B55 extra) := by rfl
  have h2 : (R35L_123_B54 extra) = 123 :: (R35L_123_B55 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (sSkipWsM 999933) u) h1) (Eq.trans (hlift_R35A_909 (R35L_123_B55 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR37 : ∀ extra : List Nat, (cBlock 999933) ((R35L_123_B54 extra)) = some (R35TAST_124, (R35L_123_B58 extra)) := by
  intro extra
  have h1 : (R35L_123_B54 extra) = (R35L_124_B0 (R35L_123_B59 extra)) := by rfl
  have h2 : (R35L_123_B58 extra) = (R35L_124_B22 (R35L_123_B59 extra)) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cBlock 999933) u) h1) (Eq.trans (R35CBL_124 (R35L_123_B59 extra)) (congrArg (fun r : List Nat => some (R35TAST_124, r)) h2.symm))

theorem R35L_123_LR38 : ∀ extra : List Nat, (sSkipWsM 999933) ((R35L_123_B58 extra)) = some ((), (R35L_123_B58 extra)) := by
  intro extra
  have h1 : (R35L_123_B58 extra) = R35ACS_926 ++ 44 :: (R35L_123_B59 extra) := by rfl
  have h2 : (R35L_123_B58 extra) = 44 :: (R35L_123_B59 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (sSkipWsM 999933) u) h1) (Eq.trans (hlift_R35A_926 (R35L_123_B59 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR39 : ∀ extra : List Nat, (sSkipWsM 999932) ((R35L_123_B59 extra)) = some ((), (R35L_123_B59 extra)) := by
  intro extra
  have h1 : (R35L_123_B59 extra) = R35ACS_927 ++ 123 :: (R35L_123_B60 extra) := by rfl
  have h2 : (R35L_123_B59 extra) = 123 :: (R35L_123_B60 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (sSkipWsM 999932) u) h1) (Eq.trans (hlift_R35A_927 (R35L_123_B60 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR40 : ∀ extra : List Nat, (cBlock 999932) ((R35L_123_B59 extra)) = some (R35TAST_125, (R35L_123_B62 extra)) := by
  intro extra
  have h1 : (R35L_123_B59 extra) = (R35L_125_B0 (R35L_123_B63 extra)) := by rfl
  have h2 : (R35L_123_B62 extra) = (R35L_125_B19 (R35L_123_B63 extra)) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cBlock 999932) u) h1) (Eq.trans (R35CBL_125 (R35L_123_B63 extra)) (congrArg (fun r : List Nat => some (R35TAST_125, r)) h2.symm))

theorem R35L_123_LR41 : ∀ extra : List Nat, (sSkipWsM 999932) ((R35L_123_B62 extra)) = some ((), (R35L_123_B62 extra)) := by
  intro extra
  have h1 : (R35L_123_B62 extra) = R35ACS_942 ++ 93 :: (R35L_123_B63 extra) := by rfl
  have h2 : (R35L_123_B62 extra) = 93 :: (R35L_123_B63 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (sSkipWsM 999932) u) h1) (Eq.trans (hlift_R35A_942 (R35L_123_B63 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR42 : ∀ extra : List Nat, ((sExpectLitM [125] (999934))) ((R35L_123_B63 extra)) = some ((), (R35L_123_B64 extra)) := by
  intro extra
  have h1 : (R35L_123_B63 extra) = R35ACS_943 ++ 125 :: (R35L_123_B65 extra) := by rfl
  have h2 : (R35L_123_B64 extra) = 125 :: (R35L_123_B65 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [125] (999934))) u) h1) (Eq.trans (hlift_R35A_943 (R35L_123_B65 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR43 : ∀ extra : List Nat, ((sExpectLitM [125] (999934))) ((R35L_123_B64 extra)) = some ((), (R35L_123_B65 extra)) := by
  intro extra
  have h1 : (R35L_123_B64 extra) = R35ACS_944 ++ 44 :: (R35L_123_B66 extra) := by rfl
  have h2 : (R35L_123_B65 extra) = 44 :: (R35L_123_B66 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [125] (999934))) u) h1) (Eq.trans (hlift_R35A_944 (R35L_123_B66 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR44 : ∀ extra : List Nat, ((sExpectLitM [44] (999935))) ((R35L_123_B65 extra)) = some ((), (R35L_123_B66 extra)) := by
  intro extra
  have h1 : (R35L_123_B65 extra) = R35ACS_945 ++ 34 :: (R35L_123_B67 extra) := by rfl
  have h2 : (R35L_123_B66 extra) = 34 :: (R35L_123_B67 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999935))) u) h1) (Eq.trans (hlift_R35A_945 (R35L_123_B67 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR45 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999935))) ((R35L_123_B66 extra)) = some ((), (R35L_123_B68 extra)) := by
  intro extra
  have h1 : (R35L_123_B66 extra) = R35ACS_946 ++ 58 :: (R35L_123_B69 extra) := by rfl
  have h2 : (R35L_123_B68 extra) = 58 :: (R35L_123_B69 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999935))) u) h1) (Eq.trans (hlift_R35A_946 (R35L_123_B69 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR46 : ∀ extra : List Nat, ((sExpectLitM [58] (999935))) ((R35L_123_B68 extra)) = some ((), (R35L_123_B69 extra)) := by
  intro extra
  have h1 : (R35L_123_B68 extra) = R35ACS_947 ++ 91 :: (R35L_123_B70 extra) := by rfl
  have h2 : (R35L_123_B69 extra) = 91 :: (R35L_123_B70 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999935))) u) h1) (Eq.trans (hlift_R35A_947 (R35L_123_B70 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_123_LR47 : ∀ extra : List Nat, (cSkipVal 999935) ((R35L_123_B69 extra)) = some (R35ACA_948, (R35L_123_B71 extra)) := by
  intro extra
  have h1 : (R35L_123_B69 extra) = R35ACS_948 ++ 125 :: (R35L_123_B72 extra) := by rfl
  have h2 : (R35L_123_B71 extra) = 125 :: (R35L_123_B72 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cSkipVal 999935) u) h1) (Eq.trans (hlift_R35A_948 (R35L_123_B72 extra)) (congrArg (fun r : List Nat => some (R35ACA_948, r)) h2.symm))

theorem R35L_123_LR48 : ∀ extra : List Nat, ((sExpectLitM [125] (999935))) ((R35L_123_B71 extra)) = some ((), (R35L_123_B72 extra)) := by
  intro extra
  have h1 : (R35L_123_B71 extra) = R35ACS_949 ++ 44 :: (R35L_123_B73 extra) := by rfl
  have h2 : (R35L_123_B72 extra) = 44 :: (R35L_123_B73 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [125] (999935))) u) h1) (Eq.trans (hlift_R35A_949 (R35L_123_B73 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35CBL_123 : ∀ extra : List Nat, (cStmt 999936 (R35L_123_B0 extra)) = some (R35TAST_123, (R35L_123_B72 extra)) := by
  intro extra
  unfold cStmt
  try dsimp only
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B1 extra))) ?_ ?_
  exact (R35L_123_LR0 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B4 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B3 extra))) ?_ ?_
  exact (R35L_123_LR1 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B4 extra))) ?_ ?_
  exact (R35L_123_LR2 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_876)) (r1 := ((R35L_123_B6 extra))) ?_ ?_
  exact (R35L_123_LR3 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B7 extra))) ?_ ?_
  exact (R35L_123_LR4 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B10 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B9 extra))) ?_ ?_
  exact (R35L_123_LR5 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B10 extra))) ?_ ?_
  exact (R35L_123_LR6 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_880)) (r1 := ((R35L_123_B12 extra))) ?_ ?_
  exact (R35L_123_LR7 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B13 extra))) ?_ ?_
  exact (R35L_123_LR8 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B16 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B15 extra))) ?_ ?_
  exact (R35L_123_LR9 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B16 extra))) ?_ ?_
  exact (R35L_123_LR10 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := ((CStKind.ckSwitch (R35ACA_894) (R35ACA_899) ((none : Option Nat)) ([R35TAST_124, R35TAST_125])))) (r1 := ((R35L_123_B65 extra))) ?_ ?_
  unfold cStmtKind
  try dsimp only
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B16 extra))) ?_ ?_
  exact (R35L_123_LR11 extra)
  try dsimp only
  refine sBind_run (a := (123)) (r1 := ((R35L_123_B16 extra))) ?_ ?_
  exact (sPeek_run_all 123 (R35L_123_B17 extra))
  try dsimp only
  refine sBool_false_run (by rfl) ?_
  try dsimp only
  refine sBool_true_run (by rfl) ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B17 extra))) ?_ ?_
  exact (R35L_123_LR12 extra)
  try dsimp only
  refine sBind_run (a := (R35ACA_886)) (r1 := ((R35L_123_B19 extra))) ?_ ?_
  exact (R35L_123_LR13 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B20 extra))) ?_ ?_
  exact (R35L_123_LR14 extra)
  try dsimp only
  refine sBool_false_run (by rfl) ?_
  try dsimp only
  refine sBool_false_run (by rfl) ?_
  try dsimp only
  refine sBool_false_run (by rfl) ?_
  try dsimp only
  refine sBool_false_run (by rfl) ?_
  try dsimp only
  refine sBool_true_run (by rfl) ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B21 extra))) ?_ ?_
  exact (R35L_123_LR15 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B24 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B23 extra))) ?_ ?_
  exact (R35L_123_LR16 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B24 extra))) ?_ ?_
  exact (R35L_123_LR17 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B25 extra))) ?_ ?_
  exact (R35L_123_LR18 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B28 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B27 extra))) ?_ ?_
  exact (R35L_123_LR19 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B28 extra))) ?_ ?_
  exact (R35L_123_LR20 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_894)) (r1 := ((R35L_123_B31 extra))) ?_ ?_
  exact (R35L_123_LR21 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B32 extra))) ?_ ?_
  exact (R35L_123_LR22 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B35 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B34 extra))) ?_ ?_
  exact (R35L_123_LR23 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B35 extra))) ?_ ?_
  exact (R35L_123_LR24 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B36 extra))) ?_ ?_
  exact (R35L_123_LR25 extra)
  try dsimp only
  refine sBind_run (a := (R35ACA_899)) (r1 := ((R35L_123_B42 extra))) ?_ ?_
  exact (R35L_123_LR26 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B43 extra))) ?_ ?_
  exact (R35L_123_LR27 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B46 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B45 extra))) ?_ ?_
  exact (R35L_123_LR28 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B46 extra))) ?_ ?_
  exact (R35L_123_LR29 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := ((none : Option Nat))) (r1 := ((R35L_123_B48 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (110)) (r1 := ((R35L_123_B46 extra))) ?_ ?_
  exact (sPeek_run_all 110 (R35L_123_B47 extra))
  try dsimp only
  refine sBool_true_run (by rfl) ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B48 extra))) ?_ ?_
  exact (R35L_123_LR30 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B49 extra))) ?_ ?_
  exact (R35L_123_LR31 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B50 extra))) ?_ ?_
  exact (R35L_123_LR32 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B53 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B52 extra))) ?_ ?_
  exact (R35L_123_LR33 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B53 extra))) ?_ ?_
  exact (R35L_123_LR34 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B54 extra))) ?_ ?_
  exact (R35L_123_LR35 extra)
  try dsimp only
  refine sBind_run (a := ([R35TAST_124, R35TAST_125])) (r1 := ((R35L_123_B63 extra))) ?_ ?_
  exact (Eq.trans (cBlockListLoop_step (fuel := 999933) (allowEnd := true) (accRev := (([] : List CBlock))) (buf := ((R35L_123_B54 extra))) (r1 := ((R35L_123_B54 extra))) (r2 := ((R35L_123_B58 extra))) (r3 := ((R35L_123_B58 extra))) (r4 := ((R35L_123_B59 extra))) (b := 123) (d := 44) (v := R35TAST_124) (hws := (R35L_123_LR36 extra)) (hpeek := (sPeek_run_all 123 (R35L_123_B55 extra))) (hb := (by rfl)) (hitem := (R35L_123_LR37 extra)) (hws2 := (R35L_123_LR38 extra)) (hpeek2 := (sPeek_run_all 44 (R35L_123_B59 extra))) (hcomma := (by rfl)) (hread2 := (sRead_run_all 44 (R35L_123_B59 extra)))) (cBlockListLoop_last (fuel := 999932) (allowEnd := false) (accRev := ((R35TAST_124 :: ([] : List CBlock)))) (buf := ((R35L_123_B59 extra))) (r1 := ((R35L_123_B59 extra))) (r2 := ((R35L_123_B62 extra))) (r3 := ((R35L_123_B62 extra))) (r4 := ((R35L_123_B63 extra))) (b := 123) (d := 93) (v := R35TAST_125) (hws := (R35L_123_LR39 extra)) (hpeek := (sPeek_run_all 123 (R35L_123_B60 extra))) (hb := (by rfl)) (hitem := (R35L_123_LR40 extra)) (hws2 := (R35L_123_LR41 extra)) (hpeek2 := (sPeek_run_all 93 (R35L_123_B63 extra))) (hcomma := (by rfl)) (hbr := (by rfl)) (hread2 := (sRead_run_all 93 (R35L_123_B63 extra)))))
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B64 extra))) ?_ ?_
  exact (R35L_123_LR42 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B65 extra))) ?_ ?_
  exact (R35L_123_LR43 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B66 extra))) ?_ ?_
  exact (R35L_123_LR44 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B69 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B68 extra))) ?_ ?_
  exact (R35L_123_LR45 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B69 extra))) ?_ ?_
  exact (R35L_123_LR46 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_948)) (r1 := ((R35L_123_B71 extra))) ?_ ?_
  exact (R35L_123_LR47 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_123_B72 extra))) ?_ ?_
  exact (R35L_123_LR48 extra)
  exact sPure_run


def R35L_258_B73 (extra : List Nat) : List Nat := extra
def R35L_258_B72 (extra : List Nat) : List Nat := 44 :: extra
def R35L_258_B71 (extra : List Nat) : List Nat := 125 :: (R35L_258_B72 extra)
def R35L_258_B70 (extra : List Nat) : List Nat := 93 :: (R35L_258_B71 extra)
def R35L_258_B69 (extra : List Nat) : List Nat := 91 :: (R35L_258_B70 extra)
def R35L_258_B68 (extra : List Nat) : List Nat := 58 :: (R35L_258_B69 extra)
def R35L_258_B67 (extra : List Nat) : List Nat := 99 :: 111 :: 109 :: 109 :: 101 :: 110 :: 116 :: 115 :: 95 :: 98 :: 101 :: 102 :: 111 :: 114 :: 101 :: 34 :: (R35L_258_B68 extra)
def R35L_258_B66 (extra : List Nat) : List Nat := 34 :: (R35L_258_B67 extra)
def R35L_258_B65 (extra : List Nat) : List Nat := 44 :: (R35L_258_B66 extra)
def R35L_258_B64 (extra : List Nat) : List Nat := 125 :: (R35L_258_B65 extra)
def R35L_258_B63 (extra : List Nat) : List Nat := 125 :: (R35L_258_B64 extra)
def R35L_258_B62 (extra : List Nat) : List Nat := 93 :: (R35L_258_B63 extra)
def R35L_258_B61 (extra : List Nat) : List Nat := 100 :: 34 :: 58 :: 50 :: 49 :: 54 :: 44 :: 34 :: 115 :: 116 :: 97 :: 116 :: 101 :: 109 :: 101 :: 110 :: 116 :: 115 :: 34 :: 58 :: 91 :: 93 :: 125 :: (R35L_258_B62 extra)
def R35L_258_B60 (extra : List Nat) : List Nat := 34 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 55 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 55 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 55 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 51 :: 53 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 44 :: 34 :: 105 :: (R35L_258_B61 extra)
def R35L_258_B59 (extra : List Nat) : List Nat := 123 :: (R35L_258_B60 extra)
def R35L_258_B58 (extra : List Nat) : List Nat := 44 :: (R35L_258_B59 extra)
def R35L_258_B57 (extra : List Nat) : List Nat := 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 44 :: 34 :: 105 :: 100 :: 34 :: 58 :: 49 :: 49 :: 53 :: 56 :: 44 :: 34 :: 107 :: 105 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 66 :: 114 :: 101 :: 97 :: 107 :: 34 :: 58 :: 48 :: 125 :: 44 :: 34 :: 99 :: 111 :: 109 :: 109 :: 101 :: 110 :: 116 :: 115 :: 95 :: 98 :: 101 :: 102 :: 111 :: 114 :: 101 :: 34 :: 58 :: 91 :: 93 :: 125 :: 93 :: 125 :: (R35L_258_B58 extra)
def R35L_258_B56 (extra : List Nat) : List Nat := 100 :: 34 :: 58 :: 50 :: 49 :: 53 :: 44 :: 34 :: 115 :: 116 :: 97 :: 116 :: 101 :: 109 :: 101 :: 110 :: 116 :: 115 :: 34 :: 58 :: 91 :: 123 :: 34 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 55 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 55 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 55 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 51 :: 53 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: (R35L_258_B57 extra)
def R35L_258_B55 (extra : List Nat) : List Nat := 34 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 55 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 55 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 55 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 51 :: 53 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 44 :: 34 :: 105 :: (R35L_258_B56 extra)
def R35L_258_B54 (extra : List Nat) : List Nat := 123 :: (R35L_258_B55 extra)
def R35L_258_B53 (extra : List Nat) : List Nat := 91 :: (R35L_258_B54 extra)
def R35L_258_B52 (extra : List Nat) : List Nat := 58 :: (R35L_258_B53 extra)
def R35L_258_B51 (extra : List Nat) : List Nat := 98 :: 114 :: 97 :: 110 :: 99 :: 104 :: 101 :: 115 :: 34 :: (R35L_258_B52 extra)
def R35L_258_B50 (extra : List Nat) : List Nat := 34 :: (R35L_258_B51 extra)
def R35L_258_B49 (extra : List Nat) : List Nat := 44 :: (R35L_258_B50 extra)
def R35L_258_B48 (extra : List Nat) : List Nat := 125 :: (R35L_258_B49 extra)
def R35L_258_B47 (extra : List Nat) : List Nat := 117 :: 108 :: 108 :: (R35L_258_B48 extra)
def R35L_258_B46 (extra : List Nat) : List Nat := 110 :: (R35L_258_B47 extra)
def R35L_258_B45 (extra : List Nat) : List Nat := 58 :: (R35L_258_B46 extra)
def R35L_258_B44 (extra : List Nat) : List Nat := 102 :: 97 :: 108 :: 108 :: 98 :: 97 :: 99 :: 107 :: 34 :: (R35L_258_B45 extra)
def R35L_258_B43 (extra : List Nat) : List Nat := 34 :: (R35L_258_B44 extra)
def R35L_258_B42 (extra : List Nat) : List Nat := 44 :: (R35L_258_B43 extra)
def R35L_258_B41 (extra : List Nat) : List Nat := 125 :: 125 :: 125 :: 44 :: 49 :: 93 :: 93 :: (R35L_258_B42 extra)
def R35L_258_B40 (extra : List Nat) : List Nat := 34 :: 85 :: 115 :: 105 :: 122 :: 101 :: 34 :: 125 :: 125 :: 125 :: 125 :: 93 :: 44 :: 34 :: 99 :: 111 :: 110 :: 115 :: 116 :: 95 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 114 :: 97 :: 105 :: 116 :: 95 :: 114 :: 101 :: 102 :: 115 :: 34 :: 58 :: 91 :: 93 :: 125 :: 44 :: 34 :: 98 :: 117 :: 105 :: 108 :: 116 :: 105 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 44 :: 49 :: 93 :: 125 :: 44 :: 34 :: 116 :: 121 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 83 :: 99 :: 97 :: 108 :: 97 :: 114 :: 34 :: 58 :: 123 :: 34 :: 73 :: 110 :: 116 :: 101 :: 103 :: 101 :: 114 :: 34 :: 58 :: 123 :: 34 :: 83 :: 105 :: 103 :: 110 :: 101 :: 100 :: 34 :: 58 :: 34 :: 73 :: 115 :: 105 :: 122 :: 101 :: 34 :: 125 :: 125 :: 125 :: (R35L_258_B41 extra)
def R35L_258_B39 (extra : List Nat) : List Nat := 48 :: 93 :: 44 :: 91 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 107 :: 105 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 68 :: 105 :: 115 :: 99 :: 114 :: 105 :: 109 :: 105 :: 110 :: 97 :: 110 :: 116 :: 34 :: 58 :: 91 :: 123 :: 34 :: 105 :: 100 :: 34 :: 58 :: 53 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 123 :: 34 :: 114 :: 101 :: 103 :: 105 :: 111 :: 110 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 121 :: 112 :: 101 :: 115 :: 34 :: 58 :: 91 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 83 :: 99 :: 97 :: 108 :: 97 :: 114 :: 34 :: 58 :: 123 :: 34 :: 73 :: 110 :: 116 :: 101 :: 103 :: 101 :: 114 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 115 :: 105 :: 103 :: 110 :: 101 :: 100 :: 34 :: 58 :: (R35L_258_B40 extra)
def R35L_258_B38 (extra : List Nat) : List Nat := 122 :: 101 :: 34 :: 125 :: 125 :: 125 :: 125 :: 93 :: 44 :: 34 :: 99 :: 111 :: 110 :: 115 :: 116 :: 95 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 114 :: 97 :: 105 :: 116 :: 95 :: 114 :: 101 :: 102 :: 115 :: 34 :: 58 :: 91 :: 93 :: 125 :: 44 :: 34 :: 98 :: 117 :: 105 :: 108 :: 116 :: 105 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 44 :: 48 :: 93 :: 125 :: 44 :: 34 :: 116 :: 121 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 83 :: 99 :: 97 :: 108 :: 97 :: 114 :: 34 :: 58 :: 123 :: 34 :: 73 :: 110 :: 116 :: 101 :: 103 :: 101 :: 114 :: 34 :: 58 :: 123 :: 34 :: 83 :: 105 :: 103 :: 110 :: 101 :: 100 :: 34 :: 58 :: 34 :: 73 :: 115 :: 105 :: 122 :: 101 :: 34 :: 125 :: 125 :: 125 :: 125 :: 125 :: 125 :: 44 :: (R35L_258_B39 extra)
def R35L_258_B37 (extra : List Nat) : List Nat := 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 107 :: 105 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 68 :: 105 :: 115 :: 99 :: 114 :: 105 :: 109 :: 105 :: 110 :: 97 :: 110 :: 116 :: 34 :: 58 :: 91 :: 123 :: 34 :: 105 :: 100 :: 34 :: 58 :: 53 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 123 :: 34 :: 114 :: 101 :: 103 :: 105 :: 111 :: 110 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 121 :: 112 :: 101 :: 115 :: 34 :: 58 :: 91 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 83 :: 99 :: 97 :: 108 :: 97 :: 114 :: 34 :: 58 :: 123 :: 34 :: 73 :: 110 :: 116 :: 101 :: 103 :: 101 :: 114 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 115 :: 105 :: 103 :: 110 :: 101 :: 100 :: 34 :: 58 :: 34 :: 85 :: 115 :: 105 :: (R35L_258_B38 extra)
def R35L_258_B36 (extra : List Nat) : List Nat := 91 :: (R35L_258_B37 extra)
def R35L_258_B35 (extra : List Nat) : List Nat := 91 :: (R35L_258_B36 extra)
def R35L_258_B34 (extra : List Nat) : List Nat := 58 :: (R35L_258_B35 extra)
def R35L_258_B33 (extra : List Nat) : List Nat := 98 :: 114 :: 97 :: 110 :: 99 :: 104 :: 101 :: 115 :: 34 :: (R35L_258_B34 extra)
def R35L_258_B32 (extra : List Nat) : List Nat := 34 :: (R35L_258_B33 extra)
def R35L_258_B31 (extra : List Nat) : List Nat := 44 :: (R35L_258_B32 extra)
def R35L_258_B30 (extra : List Nat) : List Nat := 116 :: 101 :: 103 :: 101 :: 114 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 115 :: 105 :: 103 :: 110 :: 101 :: 100 :: 34 :: 58 :: 34 :: 85 :: 115 :: 105 :: 122 :: 101 :: 34 :: 125 :: 125 :: 125 :: 125 :: 93 :: 44 :: 34 :: 99 :: 111 :: 110 :: 115 :: 116 :: 95 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 114 :: 97 :: 105 :: 116 :: 95 :: 114 :: 101 :: 102 :: 115 :: 34 :: 58 :: 91 :: 93 :: 125 :: 44 :: 34 :: 98 :: 117 :: 105 :: 108 :: 116 :: 105 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 125 :: 125 :: 125 :: (R35L_258_B31 extra)
def R35L_258_B29 (extra : List Nat) : List Nat := 34 :: 68 :: 105 :: 115 :: 99 :: 114 :: 105 :: 109 :: 105 :: 110 :: 97 :: 110 :: 116 :: 34 :: 58 :: 123 :: 34 :: 107 :: 105 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 76 :: 111 :: 99 :: 97 :: 108 :: 34 :: 58 :: 50 :: 55 :: 125 :: 44 :: 34 :: 116 :: 121 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 65 :: 100 :: 116 :: 34 :: 58 :: 123 :: 34 :: 105 :: 100 :: 34 :: 58 :: 53 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 123 :: 34 :: 114 :: 101 :: 103 :: 105 :: 111 :: 110 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 121 :: 112 :: 101 :: 115 :: 34 :: 58 :: 91 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 83 :: 99 :: 97 :: 108 :: 97 :: 114 :: 34 :: 58 :: 123 :: 34 :: 73 :: 110 :: (R35L_258_B30 extra)
def R35L_258_B28 (extra : List Nat) : List Nat := 123 :: (R35L_258_B29 extra)
def R35L_258_B27 (extra : List Nat) : List Nat := 58 :: (R35L_258_B28 extra)
def R35L_258_B26 (extra : List Nat) : List Nat := 115 :: 99 :: 114 :: 117 :: 116 :: 105 :: 110 :: 101 :: 101 :: 34 :: (R35L_258_B27 extra)
def R35L_258_B25 (extra : List Nat) : List Nat := 34 :: (R35L_258_B26 extra)
def R35L_258_B24 (extra : List Nat) : List Nat := 123 :: (R35L_258_B25 extra)
def R35L_258_B23 (extra : List Nat) : List Nat := 58 :: (R35L_258_B24 extra)
def R35L_258_B22 (extra : List Nat) : List Nat := 100 :: 97 :: 116 :: 97 :: 34 :: (R35L_258_B23 extra)
def R35L_258_B21 (extra : List Nat) : List Nat := 34 :: (R35L_258_B22 extra)
def R35L_258_B20 (extra : List Nat) : List Nat := 123 :: (R35L_258_B21 extra)
def R35L_258_B19 (extra : List Nat) : List Nat := 58 :: (R35L_258_B20 extra)
def R35L_258_B18 (extra : List Nat) : List Nat := 83 :: 119 :: 105 :: 116 :: 99 :: 104 :: 34 :: (R35L_258_B19 extra)
def R35L_258_B17 (extra : List Nat) : List Nat := 34 :: (R35L_258_B18 extra)
def R35L_258_B16 (extra : List Nat) : List Nat := 123 :: (R35L_258_B17 extra)
def R35L_258_B15 (extra : List Nat) : List Nat := 58 :: (R35L_258_B16 extra)
def R35L_258_B14 (extra : List Nat) : List Nat := 107 :: 105 :: 110 :: 100 :: 34 :: (R35L_258_B15 extra)
def R35L_258_B13 (extra : List Nat) : List Nat := 34 :: (R35L_258_B14 extra)
def R35L_258_B12 (extra : List Nat) : List Nat := 44 :: (R35L_258_B13 extra)
def R35L_258_B11 (extra : List Nat) : List Nat := 49 :: 54 :: 48 :: (R35L_258_B12 extra)
def R35L_258_B10 (extra : List Nat) : List Nat := 49 :: (R35L_258_B11 extra)
def R35L_258_B9 (extra : List Nat) : List Nat := 58 :: (R35L_258_B10 extra)
def R35L_258_B8 (extra : List Nat) : List Nat := 105 :: 100 :: 34 :: (R35L_258_B9 extra)
def R35L_258_B7 (extra : List Nat) : List Nat := 34 :: (R35L_258_B8 extra)
def R35L_258_B6 (extra : List Nat) : List Nat := 44 :: (R35L_258_B7 extra)
def R35L_258_B5 (extra : List Nat) : List Nat := 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 55 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 55 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 55 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 51 :: 53 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: (R35L_258_B6 extra)
def R35L_258_B4 (extra : List Nat) : List Nat := 123 :: (R35L_258_B5 extra)
def R35L_258_B3 (extra : List Nat) : List Nat := 58 :: (R35L_258_B4 extra)
def R35L_258_B2 (extra : List Nat) : List Nat := 115 :: 112 :: 97 :: 110 :: 34 :: (R35L_258_B3 extra)
def R35L_258_B1 (extra : List Nat) : List Nat := 34 :: (R35L_258_B2 extra)
def R35L_258_B0 (extra : List Nat) : List Nat := 123 :: (R35L_258_B1 extra)
def R35TAST_258 : (CStmt) := ((CStmt.mk (R35ACA_2910) ((CStKind.ckSwitch (R35ACA_2924) (R35ACA_2929) ((none : Option Nat)) ([R35TAST_259, R35TAST_260])))))
theorem R35L_258_LR0 : ∀ extra : List Nat, ((sExpectLitM [123] (999935))) ((R35L_258_B0 extra)) = some ((), (R35L_258_B1 extra)) := by
  intro extra
  have h1 : (R35L_258_B0 extra) = R35ACS_2903 ++ 34 :: (R35L_258_B2 extra) := by rfl
  have h2 : (R35L_258_B1 extra) = 34 :: (R35L_258_B2 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [123] (999935))) u) h1) (Eq.trans (hlift_R35A_2903 (R35L_258_B2 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR1 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 112, 97, 110, 34] (999935))) ((R35L_258_B1 extra)) = some ((), (R35L_258_B3 extra)) := by
  intro extra
  have h1 : (R35L_258_B1 extra) = R35ACS_2904 ++ 58 :: (R35L_258_B4 extra) := by rfl
  have h2 : (R35L_258_B3 extra) = 58 :: (R35L_258_B4 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 115, 112, 97, 110, 34] (999935))) u) h1) (Eq.trans (hlift_R35A_2904 (R35L_258_B4 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR2 : ∀ extra : List Nat, ((sExpectLitM [58] (999935))) ((R35L_258_B3 extra)) = some ((), (R35L_258_B4 extra)) := by
  intro extra
  have h1 : (R35L_258_B3 extra) = R35ACS_2905 ++ 123 :: (R35L_258_B5 extra) := by rfl
  have h2 : (R35L_258_B4 extra) = 123 :: (R35L_258_B5 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999935))) u) h1) (Eq.trans (hlift_R35A_2905 (R35L_258_B5 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR3 : ∀ extra : List Nat, (cSkipVal 999935) ((R35L_258_B4 extra)) = some (R35ACA_2906, (R35L_258_B6 extra)) := by
  intro extra
  have h1 : (R35L_258_B4 extra) = R35ACS_2906 ++ 44 :: (R35L_258_B7 extra) := by rfl
  have h2 : (R35L_258_B6 extra) = 44 :: (R35L_258_B7 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cSkipVal 999935) u) h1) (Eq.trans (hlift_R35A_2906 (R35L_258_B7 extra)) (congrArg (fun r : List Nat => some (R35ACA_2906, r)) h2.symm))

theorem R35L_258_LR4 : ∀ extra : List Nat, ((sExpectLitM [44] (999935))) ((R35L_258_B6 extra)) = some ((), (R35L_258_B7 extra)) := by
  intro extra
  have h1 : (R35L_258_B6 extra) = R35ACS_2907 ++ 34 :: (R35L_258_B8 extra) := by rfl
  have h2 : (R35L_258_B7 extra) = 34 :: (R35L_258_B8 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999935))) u) h1) (Eq.trans (hlift_R35A_2907 (R35L_258_B8 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR5 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999935))) ((R35L_258_B7 extra)) = some ((), (R35L_258_B9 extra)) := by
  intro extra
  have h1 : (R35L_258_B7 extra) = R35ACS_2908 ++ 58 :: (R35L_258_B10 extra) := by rfl
  have h2 : (R35L_258_B9 extra) = 58 :: (R35L_258_B10 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 105, 100, 34] (999935))) u) h1) (Eq.trans (hlift_R35A_2908 (R35L_258_B10 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR6 : ∀ extra : List Nat, ((sExpectLitM [58] (999935))) ((R35L_258_B9 extra)) = some ((), (R35L_258_B10 extra)) := by
  intro extra
  have h1 : (R35L_258_B9 extra) = R35ACS_2909 ++ 49 :: (R35L_258_B11 extra) := by rfl
  have h2 : (R35L_258_B10 extra) = 49 :: (R35L_258_B11 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999935))) u) h1) (Eq.trans (hlift_R35A_2909 (R35L_258_B11 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR7 : ∀ extra : List Nat, (cNat 999935) ((R35L_258_B10 extra)) = some (R35ACA_2910, (R35L_258_B12 extra)) := by
  intro extra
  have h1 : (R35L_258_B10 extra) = R35ACS_2910 ++ 44 :: (R35L_258_B13 extra) := by rfl
  have h2 : (R35L_258_B12 extra) = 44 :: (R35L_258_B13 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cNat 999935) u) h1) (Eq.trans (hlift_R35A_2910 (R35L_258_B13 extra)) (congrArg (fun r : List Nat => some (R35ACA_2910, r)) h2.symm))

theorem R35L_258_LR8 : ∀ extra : List Nat, ((sExpectLitM [44] (999935))) ((R35L_258_B12 extra)) = some ((), (R35L_258_B13 extra)) := by
  intro extra
  have h1 : (R35L_258_B12 extra) = R35ACS_2911 ++ 34 :: (R35L_258_B14 extra) := by rfl
  have h2 : (R35L_258_B13 extra) = 34 :: (R35L_258_B14 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999935))) u) h1) (Eq.trans (hlift_R35A_2911 (R35L_258_B14 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR9 : ∀ extra : List Nat, ((sExpectLitM [34, 107, 105, 110, 100, 34] (999935))) ((R35L_258_B13 extra)) = some ((), (R35L_258_B15 extra)) := by
  intro extra
  have h1 : (R35L_258_B13 extra) = R35ACS_2912 ++ 58 :: (R35L_258_B16 extra) := by rfl
  have h2 : (R35L_258_B15 extra) = 58 :: (R35L_258_B16 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 107, 105, 110, 100, 34] (999935))) u) h1) (Eq.trans (hlift_R35A_2912 (R35L_258_B16 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR10 : ∀ extra : List Nat, ((sExpectLitM [58] (999935))) ((R35L_258_B15 extra)) = some ((), (R35L_258_B16 extra)) := by
  intro extra
  have h1 : (R35L_258_B15 extra) = R35ACS_2913 ++ 123 :: (R35L_258_B17 extra) := by rfl
  have h2 : (R35L_258_B16 extra) = 123 :: (R35L_258_B17 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999935))) u) h1) (Eq.trans (hlift_R35A_2913 (R35L_258_B17 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR11 : ∀ extra : List Nat, ((sSkipWsM (999934))) ((R35L_258_B16 extra)) = some ((), (R35L_258_B16 extra)) := by
  intro extra
  have h1 : (R35L_258_B16 extra) = R35ACS_2914 ++ 123 :: (R35L_258_B17 extra) := by rfl
  have h2 : (R35L_258_B16 extra) = 123 :: (R35L_258_B17 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sSkipWsM (999934))) u) h1) (Eq.trans (hlift_R35A_2914 (R35L_258_B17 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR12 : ∀ extra : List Nat, ((sExpectLitM [123] (999934))) ((R35L_258_B16 extra)) = some ((), (R35L_258_B17 extra)) := by
  intro extra
  have h1 : (R35L_258_B16 extra) = R35ACS_2915 ++ 34 :: (R35L_258_B18 extra) := by rfl
  have h2 : (R35L_258_B17 extra) = 34 :: (R35L_258_B18 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [123] (999934))) u) h1) (Eq.trans (hlift_R35A_2915 (R35L_258_B18 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR13 : ∀ extra : List Nat, (cStrBytes 999934) ((R35L_258_B17 extra)) = some (R35ACA_2916, (R35L_258_B19 extra)) := by
  intro extra
  have h1 : (R35L_258_B17 extra) = R35ACS_2916 ++ 58 :: (R35L_258_B20 extra) := by rfl
  have h2 : (R35L_258_B19 extra) = 58 :: (R35L_258_B20 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cStrBytes 999934) u) h1) (Eq.trans (hlift_R35A_2916 (R35L_258_B20 extra)) (congrArg (fun r : List Nat => some (R35ACA_2916, r)) h2.symm))

theorem R35L_258_LR14 : ∀ extra : List Nat, ((sExpectLitM [58] (999934))) ((R35L_258_B19 extra)) = some ((), (R35L_258_B20 extra)) := by
  intro extra
  have h1 : (R35L_258_B19 extra) = R35ACS_2917 ++ 123 :: (R35L_258_B21 extra) := by rfl
  have h2 : (R35L_258_B20 extra) = 123 :: (R35L_258_B21 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999934))) u) h1) (Eq.trans (hlift_R35A_2917 (R35L_258_B21 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR15 : ∀ extra : List Nat, ((sExpectLitM [123] (999934))) ((R35L_258_B20 extra)) = some ((), (R35L_258_B21 extra)) := by
  intro extra
  have h1 : (R35L_258_B20 extra) = R35ACS_2918 ++ 34 :: (R35L_258_B22 extra) := by rfl
  have h2 : (R35L_258_B21 extra) = 34 :: (R35L_258_B22 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [123] (999934))) u) h1) (Eq.trans (hlift_R35A_2918 (R35L_258_B22 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR16 : ∀ extra : List Nat, ((sExpectLitM [34, 100, 97, 116, 97, 34] (999934))) ((R35L_258_B21 extra)) = some ((), (R35L_258_B23 extra)) := by
  intro extra
  have h1 : (R35L_258_B21 extra) = R35ACS_2919 ++ 58 :: (R35L_258_B24 extra) := by rfl
  have h2 : (R35L_258_B23 extra) = 58 :: (R35L_258_B24 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 100, 97, 116, 97, 34] (999934))) u) h1) (Eq.trans (hlift_R35A_2919 (R35L_258_B24 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR17 : ∀ extra : List Nat, ((sExpectLitM [58] (999934))) ((R35L_258_B23 extra)) = some ((), (R35L_258_B24 extra)) := by
  intro extra
  have h1 : (R35L_258_B23 extra) = R35ACS_2920 ++ 123 :: (R35L_258_B25 extra) := by rfl
  have h2 : (R35L_258_B24 extra) = 123 :: (R35L_258_B25 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999934))) u) h1) (Eq.trans (hlift_R35A_2920 (R35L_258_B25 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR18 : ∀ extra : List Nat, ((sExpectLitM [123] (999934))) ((R35L_258_B24 extra)) = some ((), (R35L_258_B25 extra)) := by
  intro extra
  have h1 : (R35L_258_B24 extra) = R35ACS_2921 ++ 34 :: (R35L_258_B26 extra) := by rfl
  have h2 : (R35L_258_B25 extra) = 34 :: (R35L_258_B26 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [123] (999934))) u) h1) (Eq.trans (hlift_R35A_2921 (R35L_258_B26 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR19 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999934))) ((R35L_258_B25 extra)) = some ((), (R35L_258_B27 extra)) := by
  intro extra
  have h1 : (R35L_258_B25 extra) = R35ACS_2922 ++ 58 :: (R35L_258_B28 extra) := by rfl
  have h2 : (R35L_258_B27 extra) = 58 :: (R35L_258_B28 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999934))) u) h1) (Eq.trans (hlift_R35A_2922 (R35L_258_B28 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR20 : ∀ extra : List Nat, ((sExpectLitM [58] (999934))) ((R35L_258_B27 extra)) = some ((), (R35L_258_B28 extra)) := by
  intro extra
  have h1 : (R35L_258_B27 extra) = R35ACS_2923 ++ 123 :: (R35L_258_B29 extra) := by rfl
  have h2 : (R35L_258_B28 extra) = 123 :: (R35L_258_B29 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999934))) u) h1) (Eq.trans (hlift_R35A_2923 (R35L_258_B29 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR21 : ∀ extra : List Nat, (cScr 999934) ((R35L_258_B28 extra)) = some (R35ACA_2924, (R35L_258_B31 extra)) := by
  intro extra
  have h1 : (R35L_258_B28 extra) = R35ACS_2924 ++ 44 :: (R35L_258_B32 extra) := by rfl
  have h2 : (R35L_258_B31 extra) = 44 :: (R35L_258_B32 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cScr 999934) u) h1) (Eq.trans (hlift_R35A_2924 (R35L_258_B32 extra)) (congrArg (fun r : List Nat => some (R35ACA_2924, r)) h2.symm))

theorem R35L_258_LR22 : ∀ extra : List Nat, ((sExpectLitM [44] (999934))) ((R35L_258_B31 extra)) = some ((), (R35L_258_B32 extra)) := by
  intro extra
  have h1 : (R35L_258_B31 extra) = R35ACS_2925 ++ 34 :: (R35L_258_B33 extra) := by rfl
  have h2 : (R35L_258_B32 extra) = 34 :: (R35L_258_B33 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999934))) u) h1) (Eq.trans (hlift_R35A_2925 (R35L_258_B33 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR23 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999934))) ((R35L_258_B32 extra)) = some ((), (R35L_258_B34 extra)) := by
  intro extra
  have h1 : (R35L_258_B32 extra) = R35ACS_2926 ++ 58 :: (R35L_258_B35 extra) := by rfl
  have h2 : (R35L_258_B34 extra) = 58 :: (R35L_258_B35 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999934))) u) h1) (Eq.trans (hlift_R35A_2926 (R35L_258_B35 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR24 : ∀ extra : List Nat, ((sExpectLitM [58] (999934))) ((R35L_258_B34 extra)) = some ((), (R35L_258_B35 extra)) := by
  intro extra
  have h1 : (R35L_258_B34 extra) = R35ACS_2927 ++ 91 :: (R35L_258_B36 extra) := by rfl
  have h2 : (R35L_258_B35 extra) = 91 :: (R35L_258_B36 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999934))) u) h1) (Eq.trans (hlift_R35A_2927 (R35L_258_B36 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR25 : ∀ extra : List Nat, ((sExpectLitM [91] (999934))) ((R35L_258_B35 extra)) = some ((), (R35L_258_B36 extra)) := by
  intro extra
  have h1 : (R35L_258_B35 extra) = R35ACS_2928 ++ 91 :: (R35L_258_B37 extra) := by rfl
  have h2 : (R35L_258_B36 extra) = 91 :: (R35L_258_B37 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [91] (999934))) u) h1) (Eq.trans (hlift_R35A_2928 (R35L_258_B37 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR26 : ∀ extra : List Nat, (cPatBrListLoop 999934 (true) (([] : List (CPat × Nat)))) ((R35L_258_B36 extra)) = some (R35ACA_2929, (R35L_258_B42 extra)) := by
  intro extra
  have h1 : (R35L_258_B36 extra) = R35ACS_2929 ++ 44 :: (R35L_258_B43 extra) := by rfl
  have h2 : (R35L_258_B42 extra) = 44 :: (R35L_258_B43 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cPatBrListLoop 999934 (true) (([] : List (CPat × Nat)))) u) h1) (Eq.trans (hlift_R35A_2929 (R35L_258_B43 extra)) (congrArg (fun r : List Nat => some (R35ACA_2929, r)) h2.symm))

theorem R35L_258_LR27 : ∀ extra : List Nat, ((sExpectLitM [44] (999934))) ((R35L_258_B42 extra)) = some ((), (R35L_258_B43 extra)) := by
  intro extra
  have h1 : (R35L_258_B42 extra) = R35ACS_2930 ++ 34 :: (R35L_258_B44 extra) := by rfl
  have h2 : (R35L_258_B43 extra) = 34 :: (R35L_258_B44 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999934))) u) h1) (Eq.trans (hlift_R35A_2930 (R35L_258_B44 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR28 : ∀ extra : List Nat, ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999934))) ((R35L_258_B43 extra)) = some ((), (R35L_258_B45 extra)) := by
  intro extra
  have h1 : (R35L_258_B43 extra) = R35ACS_2931 ++ 58 :: (R35L_258_B46 extra) := by rfl
  have h2 : (R35L_258_B45 extra) = 58 :: (R35L_258_B46 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 102, 97, 108, 108, 98, 97, 99, 107, 34] (999934))) u) h1) (Eq.trans (hlift_R35A_2931 (R35L_258_B46 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR29 : ∀ extra : List Nat, ((sExpectLitM [58] (999934))) ((R35L_258_B45 extra)) = some ((), (R35L_258_B46 extra)) := by
  intro extra
  have h1 : (R35L_258_B45 extra) = R35ACS_2932 ++ 110 :: (R35L_258_B47 extra) := by rfl
  have h2 : (R35L_258_B46 extra) = 110 :: (R35L_258_B47 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999934))) u) h1) (Eq.trans (hlift_R35A_2932 (R35L_258_B47 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR30 : ∀ extra : List Nat, ((sExpectLitM [110, 117, 108, 108] (999934))) ((R35L_258_B46 extra)) = some ((), (R35L_258_B48 extra)) := by
  intro extra
  have h1 : (R35L_258_B46 extra) = R35ACS_2933 ++ 125 :: (R35L_258_B49 extra) := by rfl
  have h2 : (R35L_258_B48 extra) = 125 :: (R35L_258_B49 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [110, 117, 108, 108] (999934))) u) h1) (Eq.trans (hlift_R35A_2933 (R35L_258_B49 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR31 : ∀ extra : List Nat, ((sExpectLitM [125] (999934))) ((R35L_258_B48 extra)) = some ((), (R35L_258_B49 extra)) := by
  intro extra
  have h1 : (R35L_258_B48 extra) = R35ACS_2934 ++ 44 :: (R35L_258_B50 extra) := by rfl
  have h2 : (R35L_258_B49 extra) = 44 :: (R35L_258_B50 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [125] (999934))) u) h1) (Eq.trans (hlift_R35A_2934 (R35L_258_B50 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR32 : ∀ extra : List Nat, ((sExpectLitM [44] (999934))) ((R35L_258_B49 extra)) = some ((), (R35L_258_B50 extra)) := by
  intro extra
  have h1 : (R35L_258_B49 extra) = R35ACS_2935 ++ 34 :: (R35L_258_B51 extra) := by rfl
  have h2 : (R35L_258_B50 extra) = 34 :: (R35L_258_B51 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999934))) u) h1) (Eq.trans (hlift_R35A_2935 (R35L_258_B51 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR33 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999934))) ((R35L_258_B50 extra)) = some ((), (R35L_258_B52 extra)) := by
  intro extra
  have h1 : (R35L_258_B50 extra) = R35ACS_2936 ++ 58 :: (R35L_258_B53 extra) := by rfl
  have h2 : (R35L_258_B52 extra) = 58 :: (R35L_258_B53 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999934))) u) h1) (Eq.trans (hlift_R35A_2936 (R35L_258_B53 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR34 : ∀ extra : List Nat, ((sExpectLitM [58] (999934))) ((R35L_258_B52 extra)) = some ((), (R35L_258_B53 extra)) := by
  intro extra
  have h1 : (R35L_258_B52 extra) = R35ACS_2937 ++ 91 :: (R35L_258_B54 extra) := by rfl
  have h2 : (R35L_258_B53 extra) = 91 :: (R35L_258_B54 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999934))) u) h1) (Eq.trans (hlift_R35A_2937 (R35L_258_B54 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR35 : ∀ extra : List Nat, ((sExpectLitM [91] (999934))) ((R35L_258_B53 extra)) = some ((), (R35L_258_B54 extra)) := by
  intro extra
  have h1 : (R35L_258_B53 extra) = R35ACS_2938 ++ 123 :: (R35L_258_B55 extra) := by rfl
  have h2 : (R35L_258_B54 extra) = 123 :: (R35L_258_B55 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [91] (999934))) u) h1) (Eq.trans (hlift_R35A_2938 (R35L_258_B55 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR36 : ∀ extra : List Nat, (sSkipWsM 999933) ((R35L_258_B54 extra)) = some ((), (R35L_258_B54 extra)) := by
  intro extra
  have h1 : (R35L_258_B54 extra) = R35ACS_2939 ++ 123 :: (R35L_258_B55 extra) := by rfl
  have h2 : (R35L_258_B54 extra) = 123 :: (R35L_258_B55 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (sSkipWsM 999933) u) h1) (Eq.trans (hlift_R35A_2939 (R35L_258_B55 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR37 : ∀ extra : List Nat, (cBlock 999933) ((R35L_258_B54 extra)) = some (R35TAST_259, (R35L_258_B58 extra)) := by
  intro extra
  have h1 : (R35L_258_B54 extra) = (R35L_259_B0 (R35L_258_B59 extra)) := by rfl
  have h2 : (R35L_258_B58 extra) = (R35L_259_B22 (R35L_258_B59 extra)) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cBlock 999933) u) h1) (Eq.trans (R35CBL_259 (R35L_258_B59 extra)) (congrArg (fun r : List Nat => some (R35TAST_259, r)) h2.symm))

theorem R35L_258_LR38 : ∀ extra : List Nat, (sSkipWsM 999933) ((R35L_258_B58 extra)) = some ((), (R35L_258_B58 extra)) := by
  intro extra
  have h1 : (R35L_258_B58 extra) = R35ACS_2956 ++ 44 :: (R35L_258_B59 extra) := by rfl
  have h2 : (R35L_258_B58 extra) = 44 :: (R35L_258_B59 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (sSkipWsM 999933) u) h1) (Eq.trans (hlift_R35A_2956 (R35L_258_B59 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR39 : ∀ extra : List Nat, (sSkipWsM 999932) ((R35L_258_B59 extra)) = some ((), (R35L_258_B59 extra)) := by
  intro extra
  have h1 : (R35L_258_B59 extra) = R35ACS_2957 ++ 123 :: (R35L_258_B60 extra) := by rfl
  have h2 : (R35L_258_B59 extra) = 123 :: (R35L_258_B60 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (sSkipWsM 999932) u) h1) (Eq.trans (hlift_R35A_2957 (R35L_258_B60 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR40 : ∀ extra : List Nat, (cBlock 999932) ((R35L_258_B59 extra)) = some (R35TAST_260, (R35L_258_B62 extra)) := by
  intro extra
  have h1 : (R35L_258_B59 extra) = (R35L_260_B0 (R35L_258_B63 extra)) := by rfl
  have h2 : (R35L_258_B62 extra) = (R35L_260_B19 (R35L_258_B63 extra)) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cBlock 999932) u) h1) (Eq.trans (R35CBL_260 (R35L_258_B63 extra)) (congrArg (fun r : List Nat => some (R35TAST_260, r)) h2.symm))

theorem R35L_258_LR41 : ∀ extra : List Nat, (sSkipWsM 999932) ((R35L_258_B62 extra)) = some ((), (R35L_258_B62 extra)) := by
  intro extra
  have h1 : (R35L_258_B62 extra) = R35ACS_2972 ++ 93 :: (R35L_258_B63 extra) := by rfl
  have h2 : (R35L_258_B62 extra) = 93 :: (R35L_258_B63 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (sSkipWsM 999932) u) h1) (Eq.trans (hlift_R35A_2972 (R35L_258_B63 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR42 : ∀ extra : List Nat, ((sExpectLitM [125] (999934))) ((R35L_258_B63 extra)) = some ((), (R35L_258_B64 extra)) := by
  intro extra
  have h1 : (R35L_258_B63 extra) = R35ACS_2973 ++ 125 :: (R35L_258_B65 extra) := by rfl
  have h2 : (R35L_258_B64 extra) = 125 :: (R35L_258_B65 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [125] (999934))) u) h1) (Eq.trans (hlift_R35A_2973 (R35L_258_B65 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR43 : ∀ extra : List Nat, ((sExpectLitM [125] (999934))) ((R35L_258_B64 extra)) = some ((), (R35L_258_B65 extra)) := by
  intro extra
  have h1 : (R35L_258_B64 extra) = R35ACS_2974 ++ 44 :: (R35L_258_B66 extra) := by rfl
  have h2 : (R35L_258_B65 extra) = 44 :: (R35L_258_B66 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [125] (999934))) u) h1) (Eq.trans (hlift_R35A_2974 (R35L_258_B66 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR44 : ∀ extra : List Nat, ((sExpectLitM [44] (999935))) ((R35L_258_B65 extra)) = some ((), (R35L_258_B66 extra)) := by
  intro extra
  have h1 : (R35L_258_B65 extra) = R35ACS_2975 ++ 34 :: (R35L_258_B67 extra) := by rfl
  have h2 : (R35L_258_B66 extra) = 34 :: (R35L_258_B67 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [44] (999935))) u) h1) (Eq.trans (hlift_R35A_2975 (R35L_258_B67 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR45 : ∀ extra : List Nat, ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999935))) ((R35L_258_B66 extra)) = some ((), (R35L_258_B68 extra)) := by
  intro extra
  have h1 : (R35L_258_B66 extra) = R35ACS_2976 ++ 58 :: (R35L_258_B69 extra) := by rfl
  have h2 : (R35L_258_B68 extra) = 58 :: (R35L_258_B69 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [34, 99, 111, 109, 109, 101, 110, 116, 115, 95, 98, 101, 102, 111, 114, 101, 34] (999935))) u) h1) (Eq.trans (hlift_R35A_2976 (R35L_258_B69 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR46 : ∀ extra : List Nat, ((sExpectLitM [58] (999935))) ((R35L_258_B68 extra)) = some ((), (R35L_258_B69 extra)) := by
  intro extra
  have h1 : (R35L_258_B68 extra) = R35ACS_2977 ++ 91 :: (R35L_258_B70 extra) := by rfl
  have h2 : (R35L_258_B69 extra) = 91 :: (R35L_258_B70 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [58] (999935))) u) h1) (Eq.trans (hlift_R35A_2977 (R35L_258_B70 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_258_LR47 : ∀ extra : List Nat, (cSkipVal 999935) ((R35L_258_B69 extra)) = some (R35ACA_2978, (R35L_258_B71 extra)) := by
  intro extra
  have h1 : (R35L_258_B69 extra) = R35ACS_2978 ++ 125 :: (R35L_258_B72 extra) := by rfl
  have h2 : (R35L_258_B71 extra) = 125 :: (R35L_258_B72 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cSkipVal 999935) u) h1) (Eq.trans (hlift_R35A_2978 (R35L_258_B72 extra)) (congrArg (fun r : List Nat => some (R35ACA_2978, r)) h2.symm))

theorem R35L_258_LR48 : ∀ extra : List Nat, ((sExpectLitM [125] (999935))) ((R35L_258_B71 extra)) = some ((), (R35L_258_B72 extra)) := by
  intro extra
  have h1 : (R35L_258_B71 extra) = R35ACS_2979 ++ 44 :: (R35L_258_B73 extra) := by rfl
  have h2 : (R35L_258_B72 extra) = 44 :: (R35L_258_B73 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sExpectLitM [125] (999935))) u) h1) (Eq.trans (hlift_R35A_2979 (R35L_258_B73 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35CBL_258 : ∀ extra : List Nat, (cStmt 999936 (R35L_258_B0 extra)) = some (R35TAST_258, (R35L_258_B72 extra)) := by
  intro extra
  unfold cStmt
  try dsimp only
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B1 extra))) ?_ ?_
  exact (R35L_258_LR0 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B4 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B3 extra))) ?_ ?_
  exact (R35L_258_LR1 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B4 extra))) ?_ ?_
  exact (R35L_258_LR2 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_2906)) (r1 := ((R35L_258_B6 extra))) ?_ ?_
  exact (R35L_258_LR3 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B7 extra))) ?_ ?_
  exact (R35L_258_LR4 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B10 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B9 extra))) ?_ ?_
  exact (R35L_258_LR5 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B10 extra))) ?_ ?_
  exact (R35L_258_LR6 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_2910)) (r1 := ((R35L_258_B12 extra))) ?_ ?_
  exact (R35L_258_LR7 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B13 extra))) ?_ ?_
  exact (R35L_258_LR8 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B16 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B15 extra))) ?_ ?_
  exact (R35L_258_LR9 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B16 extra))) ?_ ?_
  exact (R35L_258_LR10 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := ((CStKind.ckSwitch (R35ACA_2924) (R35ACA_2929) ((none : Option Nat)) ([R35TAST_259, R35TAST_260])))) (r1 := ((R35L_258_B65 extra))) ?_ ?_
  unfold cStmtKind
  try dsimp only
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B16 extra))) ?_ ?_
  exact (R35L_258_LR11 extra)
  try dsimp only
  refine sBind_run (a := (123)) (r1 := ((R35L_258_B16 extra))) ?_ ?_
  exact (sPeek_run_all 123 (R35L_258_B17 extra))
  try dsimp only
  refine sBool_false_run (by rfl) ?_
  try dsimp only
  refine sBool_true_run (by rfl) ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B17 extra))) ?_ ?_
  exact (R35L_258_LR12 extra)
  try dsimp only
  refine sBind_run (a := (R35ACA_2916)) (r1 := ((R35L_258_B19 extra))) ?_ ?_
  exact (R35L_258_LR13 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B20 extra))) ?_ ?_
  exact (R35L_258_LR14 extra)
  try dsimp only
  refine sBool_false_run (by rfl) ?_
  try dsimp only
  refine sBool_false_run (by rfl) ?_
  try dsimp only
  refine sBool_false_run (by rfl) ?_
  try dsimp only
  refine sBool_false_run (by rfl) ?_
  try dsimp only
  refine sBool_true_run (by rfl) ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B21 extra))) ?_ ?_
  exact (R35L_258_LR15 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B24 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B23 extra))) ?_ ?_
  exact (R35L_258_LR16 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B24 extra))) ?_ ?_
  exact (R35L_258_LR17 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B25 extra))) ?_ ?_
  exact (R35L_258_LR18 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B28 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B27 extra))) ?_ ?_
  exact (R35L_258_LR19 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B28 extra))) ?_ ?_
  exact (R35L_258_LR20 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_2924)) (r1 := ((R35L_258_B31 extra))) ?_ ?_
  exact (R35L_258_LR21 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B32 extra))) ?_ ?_
  exact (R35L_258_LR22 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B35 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B34 extra))) ?_ ?_
  exact (R35L_258_LR23 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B35 extra))) ?_ ?_
  exact (R35L_258_LR24 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B36 extra))) ?_ ?_
  exact (R35L_258_LR25 extra)
  try dsimp only
  refine sBind_run (a := (R35ACA_2929)) (r1 := ((R35L_258_B42 extra))) ?_ ?_
  exact (R35L_258_LR26 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B43 extra))) ?_ ?_
  exact (R35L_258_LR27 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B46 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B45 extra))) ?_ ?_
  exact (R35L_258_LR28 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B46 extra))) ?_ ?_
  exact (R35L_258_LR29 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := ((none : Option Nat))) (r1 := ((R35L_258_B48 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (110)) (r1 := ((R35L_258_B46 extra))) ?_ ?_
  exact (sPeek_run_all 110 (R35L_258_B47 extra))
  try dsimp only
  refine sBool_true_run (by rfl) ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B48 extra))) ?_ ?_
  exact (R35L_258_LR30 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B49 extra))) ?_ ?_
  exact (R35L_258_LR31 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B50 extra))) ?_ ?_
  exact (R35L_258_LR32 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B53 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B52 extra))) ?_ ?_
  exact (R35L_258_LR33 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B53 extra))) ?_ ?_
  exact (R35L_258_LR34 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B54 extra))) ?_ ?_
  exact (R35L_258_LR35 extra)
  try dsimp only
  refine sBind_run (a := ([R35TAST_259, R35TAST_260])) (r1 := ((R35L_258_B63 extra))) ?_ ?_
  exact (Eq.trans (cBlockListLoop_step (fuel := 999933) (allowEnd := true) (accRev := (([] : List CBlock))) (buf := ((R35L_258_B54 extra))) (r1 := ((R35L_258_B54 extra))) (r2 := ((R35L_258_B58 extra))) (r3 := ((R35L_258_B58 extra))) (r4 := ((R35L_258_B59 extra))) (b := 123) (d := 44) (v := R35TAST_259) (hws := (R35L_258_LR36 extra)) (hpeek := (sPeek_run_all 123 (R35L_258_B55 extra))) (hb := (by rfl)) (hitem := (R35L_258_LR37 extra)) (hws2 := (R35L_258_LR38 extra)) (hpeek2 := (sPeek_run_all 44 (R35L_258_B59 extra))) (hcomma := (by rfl)) (hread2 := (sRead_run_all 44 (R35L_258_B59 extra)))) (cBlockListLoop_last (fuel := 999932) (allowEnd := false) (accRev := ((R35TAST_259 :: ([] : List CBlock)))) (buf := ((R35L_258_B59 extra))) (r1 := ((R35L_258_B59 extra))) (r2 := ((R35L_258_B62 extra))) (r3 := ((R35L_258_B62 extra))) (r4 := ((R35L_258_B63 extra))) (b := 123) (d := 93) (v := R35TAST_260) (hws := (R35L_258_LR39 extra)) (hpeek := (sPeek_run_all 123 (R35L_258_B60 extra))) (hb := (by rfl)) (hitem := (R35L_258_LR40 extra)) (hws2 := (R35L_258_LR41 extra)) (hpeek2 := (sPeek_run_all 93 (R35L_258_B63 extra))) (hcomma := (by rfl)) (hbr := (by rfl)) (hread2 := (sRead_run_all 93 (R35L_258_B63 extra)))))
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B64 extra))) ?_ ?_
  exact (R35L_258_LR42 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B65 extra))) ?_ ?_
  exact (R35L_258_LR43 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B66 extra))) ?_ ?_
  exact (R35L_258_LR44 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B69 extra))) ?_ ?_
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B68 extra))) ?_ ?_
  exact (R35L_258_LR45 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B69 extra))) ?_ ?_
  exact (R35L_258_LR46 extra)
  exact sPure_run
  try dsimp only
  refine sBind_run (a := (R35ACA_2978)) (r1 := ((R35L_258_B71 extra))) ?_ ?_
  exact (R35L_258_LR47 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_258_B72 extra))) ?_ ?_
  exact (R35L_258_LR48 extra)
  exact sPure_run


def R35L_313_B17 (extra : List Nat) : List Nat := extra
def R35L_313_B16 (extra : List Nat) : List Nat := 125 :: extra
def R35L_313_B15 (extra : List Nat) : List Nat := 117 :: 116 :: 97 :: 98 :: 108 :: 101 :: 34 :: 58 :: 116 :: 114 :: 117 :: 101 :: 44 :: 34 :: 98 :: 111 :: 114 :: 114 :: 111 :: 119 :: 99 :: 107 :: 95 :: 99 :: 111 :: 110 :: 115 :: 116 :: 114 :: 97 :: 105 :: 110 :: 116 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 100 :: 114 :: 111 :: 112 :: 95 :: 102 :: 108 :: 97 :: 103 :: 95 :: 102 :: 111 :: 114 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 93 :: (R35L_313_B16 extra)
def R35L_313_B14 (extra : List Nat) : List Nat := 34 :: 58 :: 49 :: 57 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 52 :: 51 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 50 :: 52 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 44 :: 34 :: 116 :: 121 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 83 :: 99 :: 97 :: 108 :: 97 :: 114 :: 34 :: 58 :: 123 :: 34 :: 73 :: 110 :: 116 :: 101 :: 103 :: 101 :: 114 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 115 :: 105 :: 103 :: 110 :: 101 :: 100 :: 34 :: 58 :: 34 :: 85 :: 115 :: 105 :: 122 :: 101 :: 34 :: 125 :: 125 :: 125 :: 125 :: 44 :: 34 :: 109 :: (R35L_313_B15 extra)
def R35L_313_B13 (extra : List Nat) : List Nat := 119 :: 99 :: 107 :: 95 :: 99 :: 111 :: 110 :: 115 :: 116 :: 114 :: 97 :: 105 :: 110 :: 116 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 100 :: 114 :: 111 :: 112 :: 95 :: 102 :: 108 :: 97 :: 103 :: 95 :: 102 :: 111 :: 114 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 44 :: 123 :: 34 :: 105 :: 110 :: 100 :: 101 :: 120 :: 34 :: 58 :: 49 :: 48 :: 44 :: 34 :: 110 :: 97 :: 109 :: 101 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 44 :: 34 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 52 :: 51 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: (R35L_313_B14 extra)
def R35L_313_B12 (extra : List Nat) : List Nat := 58 :: 52 :: 51 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 53 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 44 :: 34 :: 116 :: 121 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 83 :: 99 :: 97 :: 108 :: 97 :: 114 :: 34 :: 58 :: 123 :: 34 :: 73 :: 110 :: 116 :: 101 :: 103 :: 101 :: 114 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 115 :: 105 :: 103 :: 110 :: 101 :: 100 :: 34 :: 58 :: 34 :: 85 :: 115 :: 105 :: 122 :: 101 :: 34 :: 125 :: 125 :: 125 :: 125 :: 44 :: 34 :: 109 :: 117 :: 116 :: 97 :: 98 :: 108 :: 101 :: 34 :: 58 :: 116 :: 114 :: 117 :: 101 :: 44 :: 34 :: 98 :: 111 :: 114 :: 114 :: 111 :: (R35L_313_B13 extra)
def R35L_313_B11 (extra : List Nat) : List Nat := 91 :: 93 :: 44 :: 34 :: 100 :: 114 :: 111 :: 112 :: 95 :: 102 :: 108 :: 97 :: 103 :: 95 :: 102 :: 111 :: 114 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 44 :: 123 :: 34 :: 105 :: 110 :: 100 :: 101 :: 120 :: 34 :: 58 :: 57 :: 44 :: 34 :: 110 :: 97 :: 109 :: 101 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 44 :: 34 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 52 :: 51 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 55 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: (R35L_313_B12 extra)
def R35L_313_B10 (extra : List Nat) : List Nat := 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 44 :: 34 :: 116 :: 121 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 83 :: 99 :: 97 :: 108 :: 97 :: 114 :: 34 :: 58 :: 123 :: 34 :: 73 :: 110 :: 116 :: 101 :: 103 :: 101 :: 114 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 115 :: 105 :: 103 :: 110 :: 101 :: 100 :: 34 :: 58 :: 34 :: 85 :: 115 :: 105 :: 122 :: 101 :: 34 :: 125 :: 125 :: 125 :: 125 :: 44 :: 34 :: 109 :: 117 :: 116 :: 97 :: 98 :: 108 :: 101 :: 34 :: 58 :: 116 :: 114 :: 117 :: 101 :: 44 :: 34 :: 98 :: 111 :: 114 :: 114 :: 111 :: 119 :: 99 :: 107 :: 95 :: 99 :: 111 :: 110 :: 115 :: 116 :: 114 :: 97 :: 105 :: 110 :: 116 :: 115 :: 34 :: 58 :: (R35L_313_B11 extra)
def R35L_313_B9 (extra : List Nat) : List Nat := 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 44 :: 123 :: 34 :: 105 :: 110 :: 100 :: 101 :: 120 :: 34 :: 58 :: 56 :: 44 :: 34 :: 110 :: 97 :: 109 :: 101 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 44 :: 34 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 52 :: 51 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 55 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 52 :: 51 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 49 :: 125 :: 125 :: 44 :: 34 :: (R35L_313_B10 extra)
def R35L_313_B8 (extra : List Nat) : List Nat := 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 44 :: 34 :: 116 :: 121 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 83 :: 99 :: 97 :: 108 :: 97 :: 114 :: 34 :: 58 :: 123 :: 34 :: 73 :: 110 :: 116 :: 101 :: 103 :: 101 :: 114 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 115 :: 105 :: 103 :: 110 :: 101 :: 100 :: 34 :: 58 :: 34 :: 85 :: 115 :: 105 :: 122 :: 101 :: 34 :: 125 :: 125 :: 125 :: 125 :: 44 :: 34 :: 109 :: 117 :: 116 :: 97 :: 98 :: 108 :: 101 :: 34 :: 58 :: 116 :: 114 :: 117 :: 101 :: 44 :: 34 :: 98 :: 111 :: 114 :: 114 :: 111 :: 119 :: 99 :: 107 :: 95 :: 99 :: 111 :: 110 :: 115 :: 116 :: 114 :: 97 :: 105 :: 110 :: 116 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 100 :: 114 :: 111 :: 112 :: 95 :: 102 :: 108 :: 97 :: 103 :: 95 :: 102 :: 111 :: 114 :: (R35L_313_B9 extra)
def R35L_313_B7 (extra : List Nat) : List Nat := 55 :: 44 :: 34 :: 110 :: 97 :: 109 :: 101 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 44 :: 34 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 52 :: 51 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 55 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 52 :: 51 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 53 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: (R35L_313_B8 extra)
def R35L_313_B6 (extra : List Nat) : List Nat := 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 44 :: 34 :: 116 :: 121 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 83 :: 99 :: 97 :: 108 :: 97 :: 114 :: 34 :: 58 :: 34 :: 66 :: 111 :: 111 :: 108 :: 34 :: 125 :: 125 :: 44 :: 34 :: 109 :: 117 :: 116 :: 97 :: 98 :: 108 :: 101 :: 34 :: 58 :: 116 :: 114 :: 117 :: 101 :: 44 :: 34 :: 98 :: 111 :: 114 :: 114 :: 111 :: 119 :: 99 :: 107 :: 95 :: 99 :: 111 :: 110 :: 115 :: 116 :: 114 :: 97 :: 105 :: 110 :: 116 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 100 :: 114 :: 111 :: 112 :: 95 :: 102 :: 108 :: 97 :: 103 :: 95 :: 102 :: 111 :: 114 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 44 :: 123 :: 34 :: 105 :: 110 :: 100 :: 101 :: 120 :: 34 :: 58 :: (R35L_313_B7 extra)
def R35L_313_B5 (extra : List Nat) : List Nat := 123 :: 34 :: 105 :: 110 :: 100 :: 101 :: 120 :: 34 :: 58 :: 54 :: 44 :: 34 :: 110 :: 97 :: 109 :: 101 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 44 :: 34 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 52 :: 51 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 55 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 52 :: 51 :: 54 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 50 :: 52 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: (R35L_313_B6 extra)
def R35L_313_B4 (extra : List Nat) : List Nat := 44 :: (R35L_313_B5 extra)
def R35L_313_B3 (extra : List Nat) : List Nat := 95 :: 102 :: 108 :: 97 :: 103 :: 95 :: 102 :: 111 :: 114 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: (R35L_313_B4 extra)
def R35L_313_B2 (extra : List Nat) : List Nat := 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 44 :: 34 :: 116 :: 121 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 83 :: 99 :: 97 :: 108 :: 97 :: 114 :: 34 :: 58 :: 123 :: 34 :: 73 :: 110 :: 116 :: 101 :: 103 :: 101 :: 114 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 115 :: 105 :: 103 :: 110 :: 101 :: 100 :: 34 :: 58 :: 34 :: 85 :: 115 :: 105 :: 122 :: 101 :: 34 :: 125 :: 125 :: 125 :: 125 :: 44 :: 34 :: 109 :: 117 :: 116 :: 97 :: 98 :: 108 :: 101 :: 34 :: 58 :: 116 :: 114 :: 117 :: 101 :: 44 :: 34 :: 98 :: 111 :: 114 :: 114 :: 111 :: 119 :: 99 :: 107 :: 95 :: 99 :: 111 :: 110 :: 115 :: 116 :: 114 :: 97 :: 105 :: 110 :: 116 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 100 :: 114 :: 111 :: 112 :: (R35L_313_B3 extra)
def R35L_313_B1 (extra : List Nat) : List Nat := 34 :: 105 :: 110 :: 100 :: 101 :: 120 :: 34 :: 58 :: 53 :: 44 :: 34 :: 110 :: 97 :: 109 :: 101 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 44 :: 34 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 52 :: 51 :: 53 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 54 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 52 :: 51 :: 53 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 57 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: (R35L_313_B2 extra)
def R35L_313_B0 (extra : List Nat) : List Nat := 123 :: (R35L_313_B1 extra)
def R35TAST_313 : (Unit) := (R35ACA_4828)
theorem R35L_313_LR0 : ∀ extra : List Nat, ((sSkipWsM (999992))) ((R35L_313_B0 extra)) = some ((), (R35L_313_B0 extra)) := by
  intro extra
  have h1 : (R35L_313_B0 extra) = R35ACS_4825 ++ 123 :: (R35L_313_B1 extra) := by rfl
  have h2 : (R35L_313_B0 extra) = 123 :: (R35L_313_B1 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sSkipWsM (999992))) u) h1) (Eq.trans (hlift_R35A_4825 (R35L_313_B1 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_313_LR1 : ∀ extra : List Nat, (cSkipVal 999992) ((R35L_313_B0 extra)) = some (R35ACA_4826, (R35L_313_B4 extra)) := by
  intro extra
  have h1 : (R35L_313_B0 extra) = R35ACS_4826 ++ 44 :: (R35L_313_B5 extra) := by rfl
  have h2 : (R35L_313_B4 extra) = 44 :: (R35L_313_B5 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cSkipVal 999992) u) h1) (Eq.trans (hlift_R35A_4826 (R35L_313_B5 extra)) (congrArg (fun r : List Nat => some (R35ACA_4826, r)) h2.symm))

theorem R35L_313_LR2 : ∀ extra : List Nat, ((sSkipWsM (999992))) ((R35L_313_B4 extra)) = some ((), (R35L_313_B4 extra)) := by
  intro extra
  have h1 : (R35L_313_B4 extra) = R35ACS_4827 ++ 44 :: (R35L_313_B5 extra) := by rfl
  have h2 : (R35L_313_B4 extra) = 44 :: (R35L_313_B5 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sSkipWsM (999992))) u) h1) (Eq.trans (hlift_R35A_4827 (R35L_313_B5 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_313_LR3 : ∀ extra : List Nat, (cSjArr 999992 (false)) ((R35L_313_B5 extra)) = some (R35ACA_4828, (R35L_313_B16 extra)) := by
  intro extra
  have h1 : (R35L_313_B5 extra) = R35ACS_4828 ++ 125 :: (R35L_313_B17 extra) := by rfl
  have h2 : (R35L_313_B16 extra) = 125 :: (R35L_313_B17 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cSjArr 999992 (false)) u) h1) (Eq.trans (hlift_R35A_4828 (R35L_313_B17 extra)) (congrArg (fun r : List Nat => some (R35ACA_4828, r)) h2.symm))

theorem R35CBL_313 : ∀ extra : List Nat, (cSjArr 999993 (false) (R35L_313_B0 extra)) = some (R35TAST_313, (R35L_313_B16 extra)) := by
  intro extra
  unfold cSjArr
  try dsimp only
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_313_B0 extra))) ?_ ?_
  exact (R35L_313_LR0 extra)
  try dsimp only
  refine sBind_run (a := (123)) (r1 := ((R35L_313_B0 extra))) ?_ ?_
  exact (sPeek_run_all 123 (R35L_313_B1 extra))
  try dsimp only
  refine sBool_false_run (by rfl) ?_
  try dsimp only
  refine sBind_run (a := (R35ACA_4826)) (r1 := ((R35L_313_B4 extra))) ?_ ?_
  exact (R35L_313_LR1 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_313_B4 extra))) ?_ ?_
  exact (R35L_313_LR2 extra)
  try dsimp only
  refine sBind_run (a := (44)) (r1 := ((R35L_313_B4 extra))) ?_ ?_
  exact (sPeek_run_all 44 (R35L_313_B5 extra))
  try dsimp only
  refine sBool_true_run (by rfl) ?_
  try dsimp only
  refine sBind_run (a := (44)) (r1 := ((R35L_313_B5 extra))) ?_ ?_
  exact (sRead_run_all 44 (R35L_313_B5 extra))
  exact (R35L_313_LR3 extra)


def R35L_110_B16 (extra : List Nat) : List Nat := extra
def R35L_110_B15 (extra : List Nat) : List Nat := 125 :: extra
def R35L_110_B14 (extra : List Nat) : List Nat := 93 :: 125 :: 44 :: 34 :: 98 :: 117 :: 105 :: 108 :: 116 :: 105 :: 110 :: 34 :: 58 :: 34 :: 84 :: 117 :: 112 :: 108 :: 101 :: 34 :: 125 :: 125 :: 125 :: 44 :: 34 :: 109 :: 117 :: 116 :: 97 :: 98 :: 108 :: 101 :: 34 :: 58 :: 116 :: 114 :: 117 :: 101 :: 44 :: 34 :: 98 :: 111 :: 114 :: 114 :: 111 :: 119 :: 99 :: 107 :: 95 :: 99 :: 111 :: 110 :: 115 :: 116 :: 114 :: 97 :: 105 :: 110 :: 116 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 100 :: 114 :: 111 :: 112 :: 95 :: 102 :: 108 :: 97 :: 103 :: 95 :: 102 :: 111 :: 114 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 93 :: (R35L_110_B15 extra)
def R35L_110_B13 (extra : List Nat) : List Nat := 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 44 :: 34 :: 116 :: 121 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 65 :: 100 :: 116 :: 34 :: 58 :: 123 :: 34 :: 105 :: 100 :: 34 :: 58 :: 48 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 123 :: 34 :: 114 :: 101 :: 103 :: 105 :: 111 :: 110 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 121 :: 112 :: 101 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 99 :: 111 :: 110 :: 115 :: 116 :: 95 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 114 :: 97 :: 105 :: 116 :: 95 :: 114 :: 101 :: 102 :: 115 :: 34 :: 58 :: 91 :: (R35L_110_B14 extra)
def R35L_110_B12 (extra : List Nat) : List Nat := 108 :: 125 :: 44 :: 123 :: 34 :: 105 :: 110 :: 100 :: 101 :: 120 :: 34 :: 58 :: 49 :: 49 :: 49 :: 44 :: 34 :: 110 :: 97 :: 109 :: 101 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 44 :: 34 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 54 :: 51 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 49 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 54 :: 51 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 51 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: (R35L_110_B13 extra)
def R35L_110_B11 (extra : List Nat) : List Nat := 105 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 125 :: 93 :: 44 :: 34 :: 99 :: 111 :: 110 :: 115 :: 116 :: 95 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 114 :: 97 :: 105 :: 116 :: 95 :: 114 :: 101 :: 102 :: 115 :: 34 :: 58 :: 91 :: 93 :: 125 :: 44 :: 34 :: 98 :: 117 :: 105 :: 108 :: 116 :: 105 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 125 :: 44 :: 34 :: 109 :: 117 :: 116 :: 97 :: 98 :: 108 :: 101 :: 34 :: 58 :: 116 :: 114 :: 117 :: 101 :: 44 :: 34 :: 98 :: 111 :: 114 :: 114 :: 111 :: 119 :: 99 :: 107 :: 95 :: 99 :: 111 :: 110 :: 115 :: 116 :: 114 :: 97 :: 105 :: 110 :: 116 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 100 :: 114 :: 111 :: 112 :: 95 :: 102 :: 108 :: 97 :: 103 :: 95 :: 102 :: 111 :: 114 :: 34 :: 58 :: 110 :: 117 :: 108 :: (R35L_110_B12 extra)
def R35L_110_B10 (extra : List Nat) : List Nat := 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 123 :: 34 :: 114 :: 101 :: 103 :: 105 :: 111 :: 110 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 121 :: 112 :: 101 :: 115 :: 34 :: 58 :: 91 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 83 :: 99 :: 97 :: 108 :: 97 :: 114 :: 34 :: 58 :: 123 :: 34 :: 73 :: 110 :: 116 :: 101 :: 103 :: 101 :: 114 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 115 :: 105 :: 103 :: 110 :: 101 :: 100 :: 34 :: 58 :: 34 :: 85 :: 54 :: 52 :: 34 :: 125 :: 125 :: 125 :: 125 :: 93 :: 44 :: 34 :: 99 :: 111 :: 110 :: 115 :: 116 :: 95 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 114 :: 97 :: 105 :: 116 :: 95 :: 114 :: 101 :: 102 :: 115 :: 34 :: 58 :: 91 :: 93 :: 125 :: 44 :: 34 :: 98 :: 117 :: 105 :: 108 :: 116 :: (R35L_110_B11 extra)
def R35L_110_B9 (extra : List Nat) : List Nat := 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 44 :: 34 :: 116 :: 121 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 65 :: 100 :: 116 :: 34 :: 58 :: 123 :: 34 :: 105 :: 100 :: 34 :: 58 :: 53 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 123 :: 34 :: 114 :: 101 :: 103 :: 105 :: 111 :: 110 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 121 :: 112 :: 101 :: 115 :: 34 :: 58 :: 91 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 65 :: 100 :: 116 :: 34 :: 58 :: 123 :: 34 :: 105 :: 100 :: 34 :: 58 :: 55 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: (R35L_110_B10 extra)
def R35L_110_B8 (extra : List Nat) : List Nat := 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 44 :: 123 :: 34 :: 105 :: 110 :: 100 :: 101 :: 120 :: 34 :: 58 :: 49 :: 49 :: 48 :: 44 :: 34 :: 110 :: 97 :: 109 :: 101 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 44 :: 34 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 54 :: 49 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 51 :: 54 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 54 :: 49 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 52 :: 48 :: 125 :: 125 :: (R35L_110_B9 extra)
def R35L_110_B7 (extra : List Nat) : List Nat := 103 :: 110 :: 101 :: 100 :: 34 :: 58 :: 34 :: 85 :: 54 :: 52 :: 34 :: 125 :: 125 :: 125 :: 125 :: 93 :: 44 :: 34 :: 99 :: 111 :: 110 :: 115 :: 116 :: 95 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 114 :: 97 :: 105 :: 116 :: 95 :: 114 :: 101 :: 102 :: 115 :: 34 :: 58 :: 91 :: 93 :: 125 :: 44 :: 34 :: 98 :: 117 :: 105 :: 108 :: 116 :: 105 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 125 :: 44 :: 34 :: 109 :: 117 :: 116 :: 97 :: 98 :: 108 :: 101 :: 34 :: 58 :: 116 :: 114 :: 117 :: 101 :: 44 :: 34 :: 98 :: 111 :: 114 :: 114 :: 111 :: 119 :: 99 :: 107 :: 95 :: 99 :: 111 :: 110 :: 115 :: 116 :: 114 :: 97 :: 105 :: 110 :: 116 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 100 :: 114 :: 111 :: 112 :: 95 :: 102 :: 108 :: 97 :: 103 :: 95 :: 102 :: 111 :: 114 :: 34 :: (R35L_110_B8 extra)
def R35L_110_B6 (extra : List Nat) : List Nat := 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 44 :: 34 :: 116 :: 121 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 65 :: 100 :: 116 :: 34 :: 58 :: 123 :: 34 :: 105 :: 100 :: 34 :: 58 :: 55 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 123 :: 34 :: 114 :: 101 :: 103 :: 105 :: 111 :: 110 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 121 :: 112 :: 101 :: 115 :: 34 :: 58 :: 91 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 83 :: 99 :: 97 :: 108 :: 97 :: 114 :: 34 :: 58 :: 123 :: 34 :: 73 :: 110 :: 116 :: 101 :: 103 :: 101 :: 114 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 115 :: 105 :: (R35L_110_B7 extra)
def R35L_110_B5 (extra : List Nat) : List Nat := 123 :: 34 :: 105 :: 110 :: 100 :: 101 :: 120 :: 34 :: 58 :: 49 :: 48 :: 57 :: 44 :: 34 :: 110 :: 97 :: 109 :: 101 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 44 :: 34 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 54 :: 48 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 53 :: 48 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 54 :: 48 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 53 :: 54 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: (R35L_110_B6 extra)
def R35L_110_B4 (extra : List Nat) : List Nat := 44 :: (R35L_110_B5 extra)
def R35L_110_B3 (extra : List Nat) : List Nat := 95 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 114 :: 97 :: 105 :: 116 :: 95 :: 114 :: 101 :: 102 :: 115 :: 34 :: 58 :: 91 :: 93 :: 125 :: 44 :: 34 :: 98 :: 117 :: 105 :: 108 :: 116 :: 105 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 125 :: 44 :: 34 :: 77 :: 117 :: 116 :: 34 :: 93 :: 125 :: 125 :: 44 :: 34 :: 109 :: 117 :: 116 :: 97 :: 98 :: 108 :: 101 :: 34 :: 58 :: 116 :: 114 :: 117 :: 101 :: 44 :: 34 :: 98 :: 111 :: 114 :: 114 :: 111 :: 119 :: 99 :: 107 :: 95 :: 99 :: 111 :: 110 :: 115 :: 116 :: 114 :: 97 :: 105 :: 110 :: 116 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 100 :: 114 :: 111 :: 112 :: 95 :: 102 :: 108 :: 97 :: 103 :: 95 :: 102 :: 111 :: 114 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: (R35L_110_B4 extra)
def R35L_110_B2 (extra : List Nat) : List Nat := 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 44 :: 34 :: 116 :: 121 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 82 :: 101 :: 102 :: 34 :: 58 :: 91 :: 123 :: 34 :: 66 :: 111 :: 100 :: 121 :: 34 :: 58 :: 53 :: 50 :: 125 :: 44 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 65 :: 100 :: 116 :: 34 :: 58 :: 123 :: 34 :: 105 :: 100 :: 34 :: 58 :: 50 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 123 :: 34 :: 114 :: 101 :: 103 :: 105 :: 111 :: 110 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 121 :: 112 :: 101 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 99 :: 111 :: 110 :: 115 :: 116 :: (R35L_110_B3 extra)
def R35L_110_B1 (extra : List Nat) : List Nat := 34 :: 105 :: 110 :: 100 :: 101 :: 120 :: 34 :: 58 :: 49 :: 48 :: 56 :: 44 :: 34 :: 110 :: 97 :: 109 :: 101 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 44 :: 34 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 54 :: 48 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 50 :: 56 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 51 :: 54 :: 48 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 51 :: 50 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: (R35L_110_B2 extra)
def R35L_110_B0 (extra : List Nat) : List Nat := 123 :: (R35L_110_B1 extra)
def R35TAST_110 : (Unit) := (R35ACA_346)
theorem R35L_110_LR0 : ∀ extra : List Nat, ((sSkipWsM (999889))) ((R35L_110_B0 extra)) = some ((), (R35L_110_B0 extra)) := by
  intro extra
  have h1 : (R35L_110_B0 extra) = R35ACS_343 ++ 123 :: (R35L_110_B1 extra) := by rfl
  have h2 : (R35L_110_B0 extra) = 123 :: (R35L_110_B1 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sSkipWsM (999889))) u) h1) (Eq.trans (hlift_R35A_343 (R35L_110_B1 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_110_LR1 : ∀ extra : List Nat, (cSkipVal 999889) ((R35L_110_B0 extra)) = some (R35ACA_344, (R35L_110_B4 extra)) := by
  intro extra
  have h1 : (R35L_110_B0 extra) = R35ACS_344 ++ 44 :: (R35L_110_B5 extra) := by rfl
  have h2 : (R35L_110_B4 extra) = 44 :: (R35L_110_B5 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cSkipVal 999889) u) h1) (Eq.trans (hlift_R35A_344 (R35L_110_B5 extra)) (congrArg (fun r : List Nat => some (R35ACA_344, r)) h2.symm))

theorem R35L_110_LR2 : ∀ extra : List Nat, ((sSkipWsM (999889))) ((R35L_110_B4 extra)) = some ((), (R35L_110_B4 extra)) := by
  intro extra
  have h1 : (R35L_110_B4 extra) = R35ACS_345 ++ 44 :: (R35L_110_B5 extra) := by rfl
  have h2 : (R35L_110_B4 extra) = 44 :: (R35L_110_B5 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sSkipWsM (999889))) u) h1) (Eq.trans (hlift_R35A_345 (R35L_110_B5 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_110_LR3 : ∀ extra : List Nat, (cSjArr 999889 (false)) ((R35L_110_B5 extra)) = some (R35ACA_346, (R35L_110_B15 extra)) := by
  intro extra
  have h1 : (R35L_110_B5 extra) = R35ACS_346 ++ 125 :: (R35L_110_B16 extra) := by rfl
  have h2 : (R35L_110_B15 extra) = 125 :: (R35L_110_B16 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cSjArr 999889 (false)) u) h1) (Eq.trans (hlift_R35A_346 (R35L_110_B16 extra)) (congrArg (fun r : List Nat => some (R35ACA_346, r)) h2.symm))

theorem R35CBL_110 : ∀ extra : List Nat, (cSjArr 999890 (false) (R35L_110_B0 extra)) = some (R35TAST_110, (R35L_110_B15 extra)) := by
  intro extra
  unfold cSjArr
  try dsimp only
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_110_B0 extra))) ?_ ?_
  exact (R35L_110_LR0 extra)
  try dsimp only
  refine sBind_run (a := (123)) (r1 := ((R35L_110_B0 extra))) ?_ ?_
  exact (sPeek_run_all 123 (R35L_110_B1 extra))
  try dsimp only
  refine sBool_false_run (by rfl) ?_
  try dsimp only
  refine sBind_run (a := (R35ACA_344)) (r1 := ((R35L_110_B4 extra))) ?_ ?_
  exact (R35L_110_LR1 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_110_B4 extra))) ?_ ?_
  exact (R35L_110_LR2 extra)
  try dsimp only
  refine sBind_run (a := (44)) (r1 := ((R35L_110_B4 extra))) ?_ ?_
  exact (sPeek_run_all 44 (R35L_110_B5 extra))
  try dsimp only
  refine sBool_true_run (by rfl) ?_
  try dsimp only
  refine sBind_run (a := (44)) (r1 := ((R35L_110_B5 extra))) ?_ ?_
  exact (sRead_run_all 44 (R35L_110_B5 extra))
  exact (R35L_110_LR3 extra)


def R35L_245_B16 (extra : List Nat) : List Nat := extra
def R35L_245_B15 (extra : List Nat) : List Nat := 125 :: extra
def R35L_245_B14 (extra : List Nat) : List Nat := 93 :: 125 :: 44 :: 34 :: 98 :: 117 :: 105 :: 108 :: 116 :: 105 :: 110 :: 34 :: 58 :: 34 :: 84 :: 117 :: 112 :: 108 :: 101 :: 34 :: 125 :: 125 :: 125 :: 44 :: 34 :: 109 :: 117 :: 116 :: 97 :: 98 :: 108 :: 101 :: 34 :: 58 :: 116 :: 114 :: 117 :: 101 :: 44 :: 34 :: 98 :: 111 :: 114 :: 114 :: 111 :: 119 :: 99 :: 107 :: 95 :: 99 :: 111 :: 110 :: 115 :: 116 :: 114 :: 97 :: 105 :: 110 :: 116 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 100 :: 114 :: 111 :: 112 :: 95 :: 102 :: 108 :: 97 :: 103 :: 95 :: 102 :: 111 :: 114 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 93 :: (R35L_245_B15 extra)
def R35L_245_B13 (extra : List Nat) : List Nat := 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 44 :: 34 :: 116 :: 121 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 65 :: 100 :: 116 :: 34 :: 58 :: 123 :: 34 :: 105 :: 100 :: 34 :: 58 :: 48 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 123 :: 34 :: 114 :: 101 :: 103 :: 105 :: 111 :: 110 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 121 :: 112 :: 101 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 99 :: 111 :: 110 :: 115 :: 116 :: 95 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 114 :: 97 :: 105 :: 116 :: 95 :: 114 :: 101 :: 102 :: 115 :: 34 :: 58 :: 91 :: (R35L_245_B14 extra)
def R35L_245_B12 (extra : List Nat) : List Nat := 108 :: 125 :: 44 :: 123 :: 34 :: 105 :: 110 :: 100 :: 101 :: 120 :: 34 :: 58 :: 49 :: 49 :: 49 :: 44 :: 34 :: 110 :: 97 :: 109 :: 101 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 44 :: 34 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 52 :: 48 :: 52 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 49 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 52 :: 48 :: 52 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 49 :: 51 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: (R35L_245_B13 extra)
def R35L_245_B11 (extra : List Nat) : List Nat := 105 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 125 :: 93 :: 44 :: 34 :: 99 :: 111 :: 110 :: 115 :: 116 :: 95 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 114 :: 97 :: 105 :: 116 :: 95 :: 114 :: 101 :: 102 :: 115 :: 34 :: 58 :: 91 :: 93 :: 125 :: 44 :: 34 :: 98 :: 117 :: 105 :: 108 :: 116 :: 105 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 125 :: 44 :: 34 :: 109 :: 117 :: 116 :: 97 :: 98 :: 108 :: 101 :: 34 :: 58 :: 116 :: 114 :: 117 :: 101 :: 44 :: 34 :: 98 :: 111 :: 114 :: 114 :: 111 :: 119 :: 99 :: 107 :: 95 :: 99 :: 111 :: 110 :: 115 :: 116 :: 114 :: 97 :: 105 :: 110 :: 116 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 100 :: 114 :: 111 :: 112 :: 95 :: 102 :: 108 :: 97 :: 103 :: 95 :: 102 :: 111 :: 114 :: 34 :: 58 :: 110 :: 117 :: 108 :: (R35L_245_B12 extra)
def R35L_245_B10 (extra : List Nat) : List Nat := 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 123 :: 34 :: 114 :: 101 :: 103 :: 105 :: 111 :: 110 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 121 :: 112 :: 101 :: 115 :: 34 :: 58 :: 91 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 83 :: 99 :: 97 :: 108 :: 97 :: 114 :: 34 :: 58 :: 123 :: 34 :: 73 :: 110 :: 116 :: 101 :: 103 :: 101 :: 114 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 115 :: 105 :: 103 :: 110 :: 101 :: 100 :: 34 :: 58 :: 34 :: 85 :: 54 :: 52 :: 34 :: 125 :: 125 :: 125 :: 125 :: 93 :: 44 :: 34 :: 99 :: 111 :: 110 :: 115 :: 116 :: 95 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 114 :: 97 :: 105 :: 116 :: 95 :: 114 :: 101 :: 102 :: 115 :: 34 :: 58 :: 91 :: 93 :: 125 :: 44 :: 34 :: 98 :: 117 :: 105 :: 108 :: 116 :: (R35L_245_B11 extra)
def R35L_245_B9 (extra : List Nat) : List Nat := 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 44 :: 34 :: 116 :: 121 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 65 :: 100 :: 116 :: 34 :: 58 :: 123 :: 34 :: 105 :: 100 :: 34 :: 58 :: 53 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 123 :: 34 :: 114 :: 101 :: 103 :: 105 :: 111 :: 110 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 121 :: 112 :: 101 :: 115 :: 34 :: 58 :: 91 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 65 :: 100 :: 116 :: 34 :: 58 :: 123 :: 34 :: 105 :: 100 :: 34 :: 58 :: 55 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: (R35L_245_B10 extra)
def R35L_245_B8 (extra : List Nat) : List Nat := 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 44 :: 123 :: 34 :: 105 :: 110 :: 100 :: 101 :: 120 :: 34 :: 58 :: 49 :: 49 :: 48 :: 44 :: 34 :: 110 :: 97 :: 109 :: 101 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 44 :: 34 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 52 :: 48 :: 50 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 51 :: 54 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 52 :: 48 :: 50 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 52 :: 48 :: 125 :: 125 :: (R35L_245_B9 extra)
def R35L_245_B7 (extra : List Nat) : List Nat := 103 :: 110 :: 101 :: 100 :: 34 :: 58 :: 34 :: 85 :: 54 :: 52 :: 34 :: 125 :: 125 :: 125 :: 125 :: 93 :: 44 :: 34 :: 99 :: 111 :: 110 :: 115 :: 116 :: 95 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 114 :: 97 :: 105 :: 116 :: 95 :: 114 :: 101 :: 102 :: 115 :: 34 :: 58 :: 91 :: 93 :: 125 :: 44 :: 34 :: 98 :: 117 :: 105 :: 108 :: 116 :: 105 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 125 :: 44 :: 34 :: 109 :: 117 :: 116 :: 97 :: 98 :: 108 :: 101 :: 34 :: 58 :: 116 :: 114 :: 117 :: 101 :: 44 :: 34 :: 98 :: 111 :: 114 :: 114 :: 111 :: 119 :: 99 :: 107 :: 95 :: 99 :: 111 :: 110 :: 115 :: 116 :: 114 :: 97 :: 105 :: 110 :: 116 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 100 :: 114 :: 111 :: 112 :: 95 :: 102 :: 108 :: 97 :: 103 :: 95 :: 102 :: 111 :: 114 :: 34 :: (R35L_245_B8 extra)
def R35L_245_B6 (extra : List Nat) : List Nat := 97 :: 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 44 :: 34 :: 116 :: 121 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 65 :: 100 :: 116 :: 34 :: 58 :: 123 :: 34 :: 105 :: 100 :: 34 :: 58 :: 55 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 123 :: 34 :: 114 :: 101 :: 103 :: 105 :: 111 :: 110 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 121 :: 112 :: 101 :: 115 :: 34 :: 58 :: 91 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 83 :: 99 :: 97 :: 108 :: 97 :: 114 :: 34 :: 58 :: 123 :: 34 :: 73 :: 110 :: 116 :: 101 :: 103 :: 101 :: 114 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 115 :: 105 :: (R35L_245_B7 extra)
def R35L_245_B5 (extra : List Nat) : List Nat := 123 :: 34 :: 105 :: 110 :: 100 :: 101 :: 120 :: 34 :: 58 :: 49 :: 48 :: 57 :: 44 :: 34 :: 110 :: 97 :: 109 :: 101 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 44 :: 34 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 52 :: 48 :: 49 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 53 :: 48 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 52 :: 48 :: 49 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 53 :: 54 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: (R35L_245_B6 extra)
def R35L_245_B4 (extra : List Nat) : List Nat := 44 :: (R35L_245_B5 extra)
def R35L_245_B3 (extra : List Nat) : List Nat := 95 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 114 :: 97 :: 105 :: 116 :: 95 :: 114 :: 101 :: 102 :: 115 :: 34 :: 58 :: 91 :: 93 :: 125 :: 44 :: 34 :: 98 :: 117 :: 105 :: 108 :: 116 :: 105 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 125 :: 44 :: 34 :: 77 :: 117 :: 116 :: 34 :: 93 :: 125 :: 125 :: 44 :: 34 :: 109 :: 117 :: 116 :: 97 :: 98 :: 108 :: 101 :: 34 :: 58 :: 116 :: 114 :: 117 :: 101 :: 44 :: 34 :: 98 :: 111 :: 114 :: 114 :: 111 :: 119 :: 99 :: 107 :: 95 :: 99 :: 111 :: 110 :: 115 :: 116 :: 114 :: 97 :: 105 :: 110 :: 116 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 100 :: 114 :: 111 :: 112 :: 95 :: 102 :: 108 :: 97 :: 103 :: 95 :: 102 :: 111 :: 114 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: (R35L_245_B4 extra)
def R35L_245_B2 (extra : List Nat) : List Nat := 116 :: 101 :: 100 :: 95 :: 102 :: 114 :: 111 :: 109 :: 95 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 125 :: 125 :: 44 :: 34 :: 116 :: 121 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 82 :: 101 :: 102 :: 34 :: 58 :: 91 :: 123 :: 34 :: 66 :: 111 :: 100 :: 121 :: 34 :: 58 :: 53 :: 50 :: 125 :: 44 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 65 :: 100 :: 116 :: 34 :: 58 :: 123 :: 34 :: 105 :: 100 :: 34 :: 58 :: 50 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 105 :: 99 :: 115 :: 34 :: 58 :: 123 :: 34 :: 114 :: 101 :: 103 :: 105 :: 111 :: 110 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 116 :: 121 :: 112 :: 101 :: 115 :: 34 :: 58 :: 91 :: 93 :: 44 :: 34 :: 99 :: 111 :: 110 :: 115 :: 116 :: (R35L_245_B3 extra)
def R35L_245_B1 (extra : List Nat) : List Nat := 34 :: 105 :: 110 :: 100 :: 101 :: 120 :: 34 :: 58 :: 49 :: 48 :: 56 :: 44 :: 34 :: 110 :: 97 :: 109 :: 101 :: 34 :: 58 :: 110 :: 117 :: 108 :: 108 :: 44 :: 34 :: 115 :: 112 :: 97 :: 110 :: 34 :: 58 :: 123 :: 34 :: 85 :: 110 :: 116 :: 97 :: 103 :: 103 :: 101 :: 100 :: 34 :: 58 :: 123 :: 34 :: 100 :: 97 :: 116 :: 97 :: 34 :: 58 :: 123 :: 34 :: 102 :: 105 :: 108 :: 101 :: 95 :: 105 :: 100 :: 34 :: 58 :: 57 :: 44 :: 34 :: 98 :: 101 :: 103 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 52 :: 48 :: 49 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 50 :: 56 :: 125 :: 44 :: 34 :: 101 :: 110 :: 100 :: 34 :: 58 :: 123 :: 34 :: 108 :: 105 :: 110 :: 101 :: 34 :: 58 :: 52 :: 48 :: 49 :: 44 :: 34 :: 99 :: 111 :: 108 :: 34 :: 58 :: 51 :: 50 :: 125 :: 125 :: 44 :: 34 :: 103 :: 101 :: 110 :: 101 :: 114 :: 97 :: (R35L_245_B2 extra)
def R35L_245_B0 (extra : List Nat) : List Nat := 123 :: (R35L_245_B1 extra)
def R35TAST_245 : (Unit) := (R35ACA_2376)
theorem R35L_245_LR0 : ∀ extra : List Nat, ((sSkipWsM (999889))) ((R35L_245_B0 extra)) = some ((), (R35L_245_B0 extra)) := by
  intro extra
  have h1 : (R35L_245_B0 extra) = R35ACS_2373 ++ 123 :: (R35L_245_B1 extra) := by rfl
  have h2 : (R35L_245_B0 extra) = 123 :: (R35L_245_B1 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sSkipWsM (999889))) u) h1) (Eq.trans (hlift_R35A_2373 (R35L_245_B1 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_245_LR1 : ∀ extra : List Nat, (cSkipVal 999889) ((R35L_245_B0 extra)) = some (R35ACA_2374, (R35L_245_B4 extra)) := by
  intro extra
  have h1 : (R35L_245_B0 extra) = R35ACS_2374 ++ 44 :: (R35L_245_B5 extra) := by rfl
  have h2 : (R35L_245_B4 extra) = 44 :: (R35L_245_B5 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cSkipVal 999889) u) h1) (Eq.trans (hlift_R35A_2374 (R35L_245_B5 extra)) (congrArg (fun r : List Nat => some (R35ACA_2374, r)) h2.symm))

theorem R35L_245_LR2 : ∀ extra : List Nat, ((sSkipWsM (999889))) ((R35L_245_B4 extra)) = some ((), (R35L_245_B4 extra)) := by
  intro extra
  have h1 : (R35L_245_B4 extra) = R35ACS_2375 ++ 44 :: (R35L_245_B5 extra) := by rfl
  have h2 : (R35L_245_B4 extra) = 44 :: (R35L_245_B5 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => ((sSkipWsM (999889))) u) h1) (Eq.trans (hlift_R35A_2375 (R35L_245_B5 extra)) (congrArg (fun r : List Nat => some ((), r)) h2.symm))

theorem R35L_245_LR3 : ∀ extra : List Nat, (cSjArr 999889 (false)) ((R35L_245_B5 extra)) = some (R35ACA_2376, (R35L_245_B15 extra)) := by
  intro extra
  have h1 : (R35L_245_B5 extra) = R35ACS_2376 ++ 125 :: (R35L_245_B16 extra) := by rfl
  have h2 : (R35L_245_B15 extra) = 125 :: (R35L_245_B16 extra) := by rfl
  exact Eq.trans (congrArg (fun u : List Nat => (cSjArr 999889 (false)) u) h1) (Eq.trans (hlift_R35A_2376 (R35L_245_B16 extra)) (congrArg (fun r : List Nat => some (R35ACA_2376, r)) h2.symm))

theorem R35CBL_245 : ∀ extra : List Nat, (cSjArr 999890 (false) (R35L_245_B0 extra)) = some (R35TAST_245, (R35L_245_B15 extra)) := by
  intro extra
  unfold cSjArr
  try dsimp only
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_245_B0 extra))) ?_ ?_
  exact (R35L_245_LR0 extra)
  try dsimp only
  refine sBind_run (a := (123)) (r1 := ((R35L_245_B0 extra))) ?_ ?_
  exact (sPeek_run_all 123 (R35L_245_B1 extra))
  try dsimp only
  refine sBool_false_run (by rfl) ?_
  try dsimp only
  refine sBind_run (a := (R35ACA_2374)) (r1 := ((R35L_245_B4 extra))) ?_ ?_
  exact (R35L_245_LR1 extra)
  try dsimp only
  refine sBind_run (a := (())) (r1 := ((R35L_245_B4 extra))) ?_ ?_
  exact (R35L_245_LR2 extra)
  try dsimp only
  refine sBind_run (a := (44)) (r1 := ((R35L_245_B4 extra))) ?_ ?_
  exact (sPeek_run_all 44 (R35L_245_B5 extra))
  try dsimp only
  refine sBool_true_run (by rfl) ?_
  try dsimp only
  refine sBind_run (a := (44)) (r1 := ((R35L_245_B5 extra))) ?_ ?_
  exact (sRead_run_all 44 (R35L_245_B5 extra))
  exact (R35L_245_LR3 extra)

end MirAlloc
