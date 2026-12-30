import MirStringBridge

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 50000000
set_option maxRecDepth 200000

namespace MirFull

/-- Pure newline splitter on code lists: returns one code list per line, with trailing `[]`
after a final newline code `10` (matching `split("
")` semantics). -/
def splitCodesNL (cs : List Nat) : List (List Nat) :=
  match cs with
  | [] => [[]]
  | c :: rest =>
      if c == 10 then [] :: splitCodesNL rest
      else
        match splitCodesNL rest with
        | [] => [[c]]
        | l :: ls => (c :: l) :: ls

/-- Concatenates code-line lists interspersed with newline code `10` after each line. -/
def flattenWithNl (lss : List (List Nat)) : List Nat :=
  match lss with
  | [] => []
  | l :: rest => l ++ (10 :: flattenWithNl rest)

/-- Joins `String` lines with trailing `\n` after each line, producing ONE `String`. -/
def joinLinesWithNl (ls : List String) : String :=
  match ls with
  | [] => ""
  | s :: rest => s ++ ("\n" ++ joinLinesWithNl rest)

/-- Whole-`String` `.mir` parser entry: takes ONE `raw : String` argument and performs line
splitting internally via `splitCodesNL` on character codes before parsing. -/
def parseMirWholeString (fid : Nat) (raw : String) : Option MFunc :=
  parseMirLinesC fid (splitCodesNL (lineCodesOfStr raw))

theorem nl_codes_eq : ("\n" : String).toList.map Char.toNat = [10] := by decide
theorem empty_codes_eq : ("" : String).toList.map Char.toNat = [] := by decide

theorem splitCodesNL_nl_cons (ys : List Nat) :
    splitCodesNL (10 :: ys) = [] :: splitCodesNL ys := by
  simp [splitCodesNL]

theorem splitCodesNL_append_nl (xs ys : List Nat) (hx : (10 : Nat) ∉ xs) :
    splitCodesNL (xs ++ (10 :: ys)) = xs :: splitCodesNL ys := by
  induction xs with
  | nil =>
      simp only [List.nil_append]
      exact splitCodesNL_nl_cons ys
  | cons a xs' ih =>
      have hx' : (10 : Nat) ≠ a ∧ (10 : Nat) ∉ xs' := by simpa [List.mem_cons] using hx
      have ha10 : (a : Nat) ≠ 10 := by
        intro hcon
        exact hx'.1 hcon.symm
      have hab : (a == 10) = false := nat_beq_false_of_ne ha10
      simp [List.cons_append, splitCodesNL, hab, ih hx'.2]

/-- Universal symbolic correctness theorem for line splitting: for ANY list of code lines
none of which contains newline code 10, splitting `flattenWithNl lss` yields `lss ++ [[]]`. -/
theorem splitCodesNL_flattenWithNl (lss : List (List Nat))
    (hno : ∀ l, l ∈ lss → (10 : Nat) ∉ l) :
    splitCodesNL (flattenWithNl lss) = lss ++ [[]] := by
  induction lss with
  | nil => rfl
  | cons l rest ih =>
      have hl : (10 : Nat) ∉ l := hno l (by simp)
      have hrest : ∀ x, x ∈ rest → (10 : Nat) ∉ x := by
        intro x hxm
        exact hno x (List.mem_cons_of_mem l hxm)
      simp only [flattenWithNl, splitCodesNL_append_nl l (flattenWithNl rest) hl, ih hrest, List.cons_append]

/-- Symbolic `toList` algebra lemma for `joinLinesWithNl` (uses `String.toList_append` so no
`String` append or `toList` on the concatenated big string is ever reduced). -/
theorem lineCodesOfStr_append (a b : String) :
    lineCodesOfStr (a ++ b) = lineCodesOfStr a ++ lineCodesOfStr b := by
  simp only [lineCodesOfStr, String.toList_append, List.map_append]

theorem lineCodesOfStr_nl : lineCodesOfStr "\n" = [10] := by decide

theorem joinLinesWithNl_toCodes (ls : List String) :
    lineCodesOfStr (joinLinesWithNl ls) = flattenWithNl (ls.map lineCodesOfStr) := by
  induction ls with
  | nil =>
      simp only [joinLinesWithNl, List.map_nil, flattenWithNl, lineCodesOfStr, empty_codes_eq]
  | cons s rest ih =>
      simp only [joinLinesWithNl, lineCodesOfStr_append, lineCodesOfStr_nl, List.cons_append, List.nil_append,
        List.map_cons, flattenWithNl, ih]

/-- Generic internal line-splitting correctness for whole `String` text built by joining lines: for ANY `List String`
whose lines contain no newline, `parseMirWholeString` on the joined single `String` equals `parseMirLinesC` on the per-line codes
(with trailing empty line). This is an internal-parser universal lemma, not a computation on one fixed literal. -/
theorem parseMirWholeString_join_generic (fid : Nat) (ls : List String)
    (hno : ∀ l, l ∈ ls.map lineCodesOfStr → (10 : Nat) ∉ l) :
    parseMirWholeString fid (joinLinesWithNl ls) =
      parseMirLinesC fid ((ls.map lineCodesOfStr) ++ [[]]) := by
  simp only [parseMirWholeString, joinLinesWithNl_toCodes, splitCodesNL_flattenWithNl _ hno]

def PHYS_U : List String := [
  "fn bulk::<impl at crates/trit-orig/src/bulk.rs:93:1: 93:12>::count_unknowns(_1: &TriVec) -> usize {",
  "    debug self => _1;",
  "    let mut _0: usize;",
  "    let mut _2: std::option::Option<&std::vec::Vec<u64>>;",
  "    scope 1 (inlined std::option::Option::<Vec<u64>>::as_ref) {",
  "        let mut _3: isize;",
  "        let _4: &std::vec::Vec<u64>;",
  "        scope 2 {",
  "        }",
  "    }",
  "    scope 3 (inlined std::option::Option::<&Vec<u64>>::map_or::<usize, {closure@crates/trit-orig/src/bulk.rs:286:42: 286:50}>) {",
  "        let _5: &std::vec::Vec<u64>;",
  "        scope 4 {",
  "            scope 5 (inlined TriVec::count_unknowns::{closure#0}) {",
  "                scope 6 (inlined <Vec<u64> as Deref>::deref) {",
  "                    scope 7 (inlined Vec::<u64>::as_slice) {",
  "                        let _6: *const [u64];",
  "                        let mut _7: *const u64;",
  "                        let mut _8: usize;",
  "                        scope 8 (inlined Vec::<u64>::as_ptr) {",
  "                            scope 9 (inlined alloc::raw_vec::RawVec::<u64>::ptr) {",
  "                                scope 10 (inlined alloc::raw_vec::RawVecInner::ptr::<u64>) {",
  "                                    scope 11 (inlined alloc::raw_vec::RawVecInner::non_null::<u64>) {",
  "                                        let mut _9: std::ptr::NonNull<u8>;",
  "                                        scope 12 (inlined NonNull::<u8>::cast::<u64>) {",
  "                                            scope 13 (inlined NonNull::<u8>::as_ptr) {",
  "                                            }",
  "                                        }",
  "                                    }",
  "                                    scope 14 (inlined NonNull::<u64>::as_ptr) {",
  "                                    }",
  "                                }",
  "                            }",
  "                        }",
  "                    }",
  "                }",
  "                scope 15 (inlined core::slice::<impl [u64]>::iter) {",
  "                    scope 16 (inlined std::slice::Iter::<'_, u64>::new) {",
  "                        let mut _11: std::ptr::NonNull<[u64]>;",
  "                        let mut _12: *mut u64;",
  "                        let mut _13: *mut u64;",
  "                        scope 17 {",
  "                            let _10: std::ptr::NonNull<u64>;",
  "                            scope 18 {",
  "                                scope 19 {",
  "                                }",
  "                                scope 23 (inlined std::ptr::without_provenance::<u64>) {",
  "                                    scope 24 (inlined std::ptr::without_provenance_mut::<u64>) {",
  "                                    }",
  "                                }",
  "                                scope 25 (inlined NonNull::<u64>::as_ptr) {",
  "                                }",
  "                                scope 26 (inlined #[track_caller] std::ptr::mut_ptr::<impl *mut u64>::add) {",
  "                                }",
  "                            }",
  "                            scope 20 (inlined NonNull::<[u64]>::from_ref) {",
  "                            }",
  "                            scope 21 (inlined NonNull::<[u64]>::cast::<u64>) {",
  "                                let mut _14: *mut u64;",
  "                                let mut _15: *mut [u64];",
  "                                scope 22 (inlined NonNull::<[u64]>::as_ptr) {",
  "                                }",
  "                            }",
  "                        }",
  "                    }",
  "                }",
  "                scope 27 (inlined <std::slice::Iter<'_, u64> as Iterator>::map::<usize, {closure@crates/trit-orig/src/bulk.rs:287:31: 287:34}>) {",
  "                    scope 28 (inlined std::iter::Map::<std::slice::Iter<'_, u64>, {closure@crates/trit-orig/src/bulk.rs:287:31: 287:34}>::new) {",
  "                    }",
  "                }",
  "                scope 29 (inlined <std::iter::Map<std::slice::Iter<'_, u64>, {closure@crates/trit-orig/src/bulk.rs:287:31: 287:34}> as Iterator>::sum::<usize>) {",
  "                    scope 30 (inlined <usize as Sum>::sum::<std::iter::Map<std::slice::Iter<'_, u64>, {closure@crates/trit-orig/src/bulk.rs:287:31: 287:34}>>) {",
  "                        scope 31 (inlined <std::iter::Map<std::slice::Iter<'_, u64>, {closure@crates/trit-orig/src/bulk.rs:287:31: 287:34}> as Iterator>::fold::<usize, {closure@<usize as Sum>::sum<std::iter::Map<std::slice::Iter<'_, u64>, {closure@crates/trit-orig/src/bulk.rs:287:31: 287:34}>>::{closure#0}}>) {",
  "                            scope 32 (inlined iter::adapters::map::map_fold::<&u64, usize, usize, {closure@crates/trit-orig/src/bulk.rs:287:31: 287:34}, {closure@<usize as Sum>::sum<std::iter::Map<std::slice::Iter<'_, u64>, {closure@crates/trit-orig/src/bulk.rs:287:31: 287:34}>>::{closure#0}}>) {",
  "                            }",
  "                            scope 33 (inlined <std::slice::Iter<'_, u64> as Iterator>::fold::<usize, {closure@iter::adapters::map::map_fold<&u64, usize, usize, {closure@crates/trit-orig/src/bulk.rs:287:31: 287:34}, {closure@<usize as Sum>::sum<std::iter::Map<std::slice::Iter<'_, u64>, {closure@crates/trit-orig/src/bulk.rs:287:31: 287:34}>>::{closure#0}}>::{closure#0}}>) {",
  "                                let mut _16: bool;",
  "                                let _20: *mut u64;",
  "                                let mut _21: std::ptr::NonNull<u64>;",
  "                                let mut _22: usize;",
  "                                let mut _23: usize;",
  "                                let mut _24: bool;",
  "                                let mut _25: usize;",
  "                                scope 34 {",
  "                                    let _17: std::ptr::NonNull<u64>;",
  "                                    scope 35 {",
  "                                    }",
  "                                    scope 36 {",
  "                                        scope 45 (inlined <NonNull<u64> as PartialEq>::eq) {",
  "                                            let mut _26: *mut u64;",
  "                                            scope 46 (inlined NonNull::<u64>::as_ptr) {",
  "                                            }",
  "                                            scope 47 (inlined NonNull::<u64>::as_ptr) {",
  "                                            }",
  "                                        }",
  "                                    }",
  "                                    scope 43 (inlined std::ptr::const_ptr::<impl *const u64>::addr) {",
  "                                        scope 44 (inlined std::ptr::const_ptr::<impl *const u64>::cast::<()>) {",
  "                                        }",
  "                                    }",
  "                                }",
  "                                scope 37 {",
  "                                    let mut _18: usize;",
  "                                    scope 38 {",
  "                                        scope 39 {",
  "                                            scope 59 (inlined NonNull::<u64>::add) {",
  "                                                let mut _29: *mut u64;",
  "                                                scope 60 (inlined NonNull::<u64>::as_ptr) {",
  "                                                }",
  "                                            }",
  "                                            scope 61 (inlined NonNull::<u64>::as_ptr) {",
  "                                            }",
  "                                            scope 62 (inlined #[track_caller] core::num::<impl usize>::unchecked_add) {",
  "                                                scope 63 (inlined ub_checks::check_language_ub) {",
  "                                                    scope 64 (inlined ub_checks::check_language_ub::runtime) {",
  "                                                    }",
  "                                                }",
  "                                            }",
  "                                            scope 65 (inlined iter::adapters::map::map_fold::<&u64, usize, usize, {closure@crates/trit-orig/src/bulk.rs:287:31: 287:34}, {closure@<usize as Sum>::sum<std::iter::Map<std::slice::Iter<'_, u64>, {closure@crates/trit-orig/src/bulk.rs:287:31: 287:34}>>::{closure#0}}>::{closure#0}) {",
  "                                                let mut _30: usize;",
  "                                                scope 66 (inlined TriVec::count_unknowns::{closure#0}::{closure#0}) {",
  "                                                    let mut _31: u32;",
  "                                                    let mut _32: u64;",
  "                                                    scope 67 (inlined core::num::<impl u64>::count_ones) {",
  "                                                    }",
  "                                                }",
  "                                                scope 68 (inlined <usize as Sum>::sum::<std::iter::Map<std::slice::Iter<'_, u64>, {closure@crates/trit-orig/src/bulk.rs:287:31: 287:34}>>::{closure#0}) {",
  "                                                    let mut _33: (usize, bool);",
  "                                                }",
  "                                            }",
  "                                        }",
  "                                        scope 40 {",
  "                                            let _19: usize;",
  "                                            scope 41 {",
  "                                            }",
  "                                            scope 42 {",
  "                                                scope 50 (inlined NonNull::<u64>::offset_from_unsigned) {",
  "                                                    let mut _27: *const u64;",
  "                                                    scope 51 (inlined NonNull::<u64>::as_ptr) {",
  "                                                    }",
  "                                                    scope 52 (inlined NonNull::<u64>::as_ptr) {",
  "                                                    }",
  "                                                    scope 53 (inlined #[track_caller] std::ptr::mut_ptr::<impl *mut u64>::offset_from_unsigned) {",
  "                                                        let mut _28: *const u64;",
  "                                                        scope 54 (inlined #[track_caller] std::ptr::const_ptr::<impl *const u64>::offset_from_unsigned) {",
  "                                                            scope 55 {",
  "                                                            }",
  "                                                            scope 56 (inlined ub_checks::check_language_ub) {",
  "                                                                scope 57 (inlined ub_checks::check_language_ub::runtime) {",
  "                                                                }",
  "                                                            }",
  "                                                            scope 58 (inlined std::mem::size_of::<u64>) {",
  "                                                            }",
  "                                                        }",
  "                                                    }",
  "                                                }",
  "                                            }",
  "                                            scope 48 (inlined std::ptr::const_ptr::<impl *const u64>::addr) {",
  "                                                scope 49 (inlined std::ptr::const_ptr::<impl *const u64>::cast::<()>) {",
  "                                                }",
  "                                            }",
  "                                        }",
  "                                    }",
  "                                }",
  "                            }",
  "                        }",
  "                    }",
  "                }",
  "            }",
  "        }",
  "    }",
  "",
  "    bb0: {",
  "        StorageLive(_2);",
  "        StorageLive(_3);",
  "        _3 = discriminant(((*_1).2: std::option::Option<std::vec::Vec<u64>>));",
  "        switchInt(move _3) -> [0: bb2, 1: bb3, otherwise: bb1];",
  "    }",
  "",
  "    bb1: {",
  "        unreachable;",
  "    }",
  "",
  "    bb2: {",
  "        StorageDead(_3);",
  "        _0 = const 0_usize;",
  "        goto -> bb4;",
  "    }",
  "",
  "    bb3: {",
  "        StorageLive(_4);",
  "        _4 = &((((*_1).2: std::option::Option<std::vec::Vec<u64>>) as Some).0: std::vec::Vec<u64>);",
  "        _2 = std::option::Option::<&Vec<u64>>::Some(copy _4);",
  "        StorageDead(_4);",
  "        StorageDead(_3);",
  "        StorageLive(_5);",
  "        _5 = copy ((_2 as Some).0: &std::vec::Vec<u64>);",
  "        StorageLive(_6);",
  "        StorageLive(_8);",
  "        StorageLive(_10);",
  "        StorageLive(_12);",
  "        StorageLive(_13);",
  "        StorageLive(_17);",
  "        StorageLive(_7);",
  "        StorageLive(_9);",
  "        _9 = copy ((((*_5).0: alloc::raw_vec::RawVec<u64>).0: alloc::raw_vec::RawVecInner).0: std::ptr::NonNull<u8>);",
  "        _7 = copy _9 as *const u64 (Transmute);",
  "        StorageDead(_9);",
  "        _8 = copy ((*_5).1: usize);",
  "        _6 = *const [u64] from (copy _7, copy _8);",
  "        StorageDead(_7);",
  "        StorageLive(_11);",
  "        _11 = copy _6 as std::ptr::NonNull<[u64]> (Transmute);",
  "        StorageLive(_14);",
  "        StorageLive(_15);",
  "        _15 = copy _11 as *mut [u64] (Transmute);",
  "        _14 = copy _15 as *mut u64 (PtrToPtr);",
  "        StorageDead(_15);",
  "        _10 = copy _14 as std::ptr::NonNull<u64> (Transmute);",
  "        StorageDead(_14);",
  "        StorageDead(_11);",
  "        _13 = copy _10 as *mut u64 (Transmute);",
  "        _12 = Offset(copy _13, copy _8);",
  "        StorageLive(_18);",
  "        StorageLive(_19);",
  "        StorageLive(_16);",
  "        _17 = copy _12 as std::ptr::NonNull<u64> (Transmute);",
  "        StorageLive(_26);",
  "        _26 = copy _17 as *mut u64 (Transmute);",
  "        _16 = Eq(copy _13, copy _26);",
  "        StorageDead(_26);",
  "        switchInt(move _16) -> [0: bb7, otherwise: bb6];",
  "    }",
  "",
  "    bb4: {",
  "        StorageDead(_2);",
  "        return;",
  "    }",
  "",
  "    bb5: {",
  "        StorageDead(_19);",
  "        StorageDead(_18);",
  "        StorageDead(_17);",
  "        StorageDead(_13);",
  "        StorageDead(_12);",
  "        StorageDead(_10);",
  "        StorageDead(_8);",
  "        StorageDead(_6);",
  "        StorageDead(_5);",
  "        goto -> bb4;",
  "    }",
  "",
  "    bb6: {",
  "        _0 = const 0_usize;",
  "        StorageDead(_16);",
  "        goto -> bb5;",
  "    }",
  "",
  "    bb7: {",
  "        StorageDead(_16);",
  "        _0 = const 0_usize;",
  "        _18 = const 0_usize;",
  "        StorageLive(_27);",
  "        _27 = copy _10 as *const u64 (Transmute);",
  "        StorageLive(_28);",
  "        _28 = copy _17 as *const u64 (Transmute);",
  "        _19 = ptr_offset_from_unsigned::<u64>(move _28, move _27) -> [return: bb11, unwind unreachable];",
  "    }",
  "",
  "    bb8: {",
  "        StorageLive(_21);",
  "        StorageLive(_22);",
  "        _22 = copy _18;",
  "        StorageLive(_29);",
  "        _29 = Offset(copy _13, copy _22);",
  "        _21 = copy _29 as std::ptr::NonNull<u64> (Transmute);",
  "        StorageDead(_29);",
  "        StorageDead(_22);",
  "        _20 = copy _21 as *mut u64 (Transmute);",
  "        StorageDead(_21);",
  "        StorageLive(_30);",
  "        StorageLive(_31);",
  "        StorageLive(_32);",
  "        _32 = copy (*_20);",
  "        _31 = ctpop::<u64>(move _32) -> [return: bb12, unwind unreachable];",
  "    }",
  "",
  "    bb9: {",
  "        StorageDead(_25);",
  "        StorageDead(_24);",
  "        goto -> bb5;",
  "    }",
  "",
  "    bb10: {",
  "        StorageDead(_25);",
  "        StorageDead(_24);",
  "        goto -> bb8;",
  "    }",
  "",
  "    bb11: {",
  "        StorageDead(_28);",
  "        StorageDead(_27);",
  "        goto -> bb8;",
  "    }",
  "",
  "    bb12: {",
  "        StorageDead(_32);",
  "        _30 = move _31 as usize (IntToInt);",
  "        StorageDead(_31);",
  "        StorageLive(_33);",
  "        _33 = AddWithOverflow(copy _0, copy _30);",
  "        assert(!move (_33.1: bool), \"attempt to compute `{} + {}`, which would overflow\", copy _0, copy _30) -> [success: bb13, unwind continue];",
  "    }",
  "",
  "    bb13: {",
  "        _0 = move (_33.0: usize);",
  "        StorageDead(_33);",
  "        StorageDead(_30);",
  "        StorageLive(_23);",
  "        _23 = AddUnchecked(copy _18, const 1_usize);",
  "        _18 = move _23;",
  "        StorageDead(_23);",
  "        StorageLive(_24);",
  "        StorageLive(_25);",
  "        _25 = copy _18;",
  "        _24 = Eq(copy _19, move _25);",
  "        switchInt(move _24) -> [0: bb10, otherwise: bb9];",
  "    }",
  "}"
]


def PHYS_R : List String := [
  "fn bulk::<impl at crates/trit-core/src/bulk.rs:93:1: 93:12>::count_unknowns(_1: &TriVec) -> usize {",
  "    debug self => _1;",
  "    let mut _0: usize;",
  "    let mut _2: std::option::Option<&std::vec::Vec<u64>>;",
  "    let mut _5: bool;",
  "    let mut _6: usize;",
  "    let mut _7: usize;",
  "    let mut _8: usize;",
  "    let mut _9: u32;",
  "    let mut _10: u64;",
  "    let mut _11: &u64;",
  "    let mut _12: usize;",
  "    scope 1 {",
  "        debug planes => _3;",
  "        let _3: &std::vec::Vec<u64>;",
  "        scope 2 {",
  "            debug total => _0;",
  "            let mut _4: usize;",
  "            scope 3 {",
  "                debug i => _4;",
  "                scope 6 (inlined Vec::<u64>::len) {",
  "                    let mut _15: bool;",
  "                    scope 7 {",
  "                    }",
  "                }",
  "                scope 8 (inlined #[track_caller] <Vec<u64> as Index<usize>>::index) {",
  "                    scope 9 (inlined <Vec<u64> as Deref>::deref) {",
  "                        scope 10 (inlined Vec::<u64>::as_slice) {",
  "                            let _16: *const [u64];",
  "                            let mut _17: *const u64;",
  "                            let mut _18: usize;",
  "                            scope 11 (inlined Vec::<u64>::as_ptr) {",
  "                                scope 12 (inlined alloc::raw_vec::RawVec::<u64>::ptr) {",
  "                                    scope 13 (inlined alloc::raw_vec::RawVecInner::ptr::<u64>) {",
  "                                        scope 14 (inlined alloc::raw_vec::RawVecInner::non_null::<u64>) {",
  "                                            let mut _19: std::ptr::NonNull<u8>;",
  "                                            scope 15 (inlined NonNull::<u8>::cast::<u64>) {",
  "                                                scope 16 (inlined NonNull::<u8>::as_ptr) {",
  "                                                }",
  "                                            }",
  "                                        }",
  "                                        scope 17 (inlined NonNull::<u64>::as_ptr) {",
  "                                        }",
  "                                    }",
  "                                }",
  "                            }",
  "                        }",
  "                    }",
  "                    scope 18 (inlined #[track_caller] core::slice::index::<impl Index<usize> for [u64]>::index) {",
  "                        scope 19 (inlined #[track_caller] <usize as SliceIndex<[u64]>>::index) {",
  "                            let mut _20: bool;",
  "                        }",
  "                    }",
  "                }",
  "                scope 20 (inlined core::num::<impl u64>::count_ones) {",
  "                }",
  "            }",
  "        }",
  "        scope 4 (inlined std::option::Option::<Vec<u64>>::as_ref) {",
  "            let mut _13: isize;",
  "            let _14: &std::vec::Vec<u64>;",
  "            scope 5 {",
  "            }",
  "        }",
  "    }",
  "",
  "    bb0: {",
  "        StorageLive(_2);",
  "        StorageLive(_13);",
  "        _13 = discriminant(((*_1).2: std::option::Option<std::vec::Vec<u64>>));",
  "        switchInt(move _13) -> [0: bb6, 1: bb7, otherwise: bb5];",
  "    }",
  "",
  "    bb1: {",
  "        StorageLive(_5);",
  "        StorageLive(_6);",
  "        _6 = copy _4;",
  "        StorageLive(_7);",
  "        _7 = copy ((*_3).1: usize);",
  "        StorageLive(_15);",
  "        _15 = Le(copy _7, const 1152921504606846975_usize);",
  "        assume(move _15);",
  "        StorageDead(_15);",
  "        _5 = Lt(move _6, move _7);",
  "        switchInt(move _5) -> [0: bb3, otherwise: bb2];",
  "    }",
  "",
  "    bb2: {",
  "        StorageDead(_7);",
  "        StorageDead(_6);",
  "        StorageLive(_8);",
  "        StorageLive(_9);",
  "        StorageLive(_10);",
  "        StorageLive(_11);",
  "        StorageLive(_12);",
  "        _12 = copy _4;",
  "        StorageLive(_17);",
  "        StorageLive(_19);",
  "        _19 = copy ((((*_3).0: alloc::raw_vec::RawVec<u64>).0: alloc::raw_vec::RawVecInner).0: std::ptr::NonNull<u8>);",
  "        _17 = copy _19 as *const u64 (Transmute);",
  "        StorageDead(_19);",
  "        _18 = copy ((*_3).1: usize);",
  "        _16 = *const [u64] from (copy _17, copy _18);",
  "        StorageDead(_17);",
  "        StorageLive(_20);",
  "        _20 = Lt(copy _12, copy _18);",
  "        assert(move _20, \"index out of bounds: the length is {} but the index is {}\", copy _18, copy _12) -> [success: bb8, unwind continue];",
  "    }",
  "",
  "    bb3: {",
  "        StorageDead(_7);",
  "        StorageDead(_6);",
  "        StorageDead(_5);",
  "        StorageDead(_4);",
  "        StorageDead(_2);",
  "        goto -> bb4;",
  "    }",
  "",
  "    bb4: {",
  "        return;",
  "    }",
  "",
  "    bb5: {",
  "        unreachable;",
  "    }",
  "",
  "    bb6: {",
  "        StorageDead(_13);",
  "        StorageDead(_2);",
  "        _0 = const 0_usize;",
  "        goto -> bb4;",
  "    }",
  "",
  "    bb7: {",
  "        StorageLive(_14);",
  "        _14 = &((((*_1).2: std::option::Option<std::vec::Vec<u64>>) as Some).0: std::vec::Vec<u64>);",
  "        _2 = std::option::Option::<&Vec<u64>>::Some(copy _14);",
  "        StorageDead(_14);",
  "        StorageDead(_13);",
  "        _3 = copy ((_2 as Some).0: &std::vec::Vec<u64>);",
  "        _0 = const 0_usize;",
  "        StorageLive(_4);",
  "        _4 = const 0_usize;",
  "        goto -> bb1;",
  "    }",
  "",
  "    bb8: {",
  "        _11 = &(*_16)[_12];",
  "        StorageDead(_20);",
  "        _10 = copy (*_11);",
  "        StorageDead(_12);",
  "        _9 = ctpop::<u64>(move _10) -> [return: bb9, unwind unreachable];",
  "    }",
  "",
  "    bb9: {",
  "        StorageDead(_10);",
  "        _8 = move _9 as usize (IntToInt);",
  "        StorageDead(_9);",
  "        _0 = Add(copy _0, move _8);",
  "        StorageDead(_8);",
  "        StorageDead(_11);",
  "        _4 = Add(copy _4, const 1_usize);",
  "        StorageDead(_5);",
  "        goto -> bb1;",
  "    }",
  "}"
]


def RAW_WHOLE_U : String := joinLinesWithNl PHYS_U
def RAW_WHOLE_R : String := joinLinesWithNl PHYS_R

theorem all_str_u_eq_phys : ALL_STR_U = PHYS_U ++ [""] := by rfl
theorem all_str_r_eq_phys : ALL_STR_R = PHYS_R ++ [""] := by rfl

theorem phys_u_map_append_eq : PHYS_U.map lineCodesOfStr ++ [[]] = ALL_LINES_U := by
  have hm : (PHYS_U ++ [""]).map lineCodesOfStr = ALL_STR_U.map lineCodesOfStr := by
    rw [all_str_u_eq_phys]
  rw [List.map_append] at hm
  have he : ([""] : List String).map lineCodesOfStr = [[]] := by
    simp only [List.map_cons, List.map_nil, lineCodesOfStr, empty_codes_eq]
  rw [he, all_str_map_u_eq] at hm
  exact hm

theorem phys_r_map_append_eq : PHYS_R.map lineCodesOfStr ++ [[]] = ALL_LINES_R := by
  have hm : (PHYS_R ++ [""]).map lineCodesOfStr = ALL_STR_R.map lineCodesOfStr := by
    rw [all_str_r_eq_phys]
  rw [List.map_append] at hm
  have he : ([""] : List String).map lineCodesOfStr = [[]] := by
    simp only [List.map_cons, List.map_nil, lineCodesOfStr, empty_codes_eq]
  rw [he, all_str_map_r_eq] at hm
  exact hm

theorem all_lines_u_no_nl : ∀ l, l ∈ ALL_LINES_U → (10 : Nat) ∉ l := by decide
theorem all_lines_r_no_nl : ∀ l, l ∈ ALL_LINES_R → (10 : Nat) ∉ l := by decide

theorem parse_mir_whole_u_ok : parseMirWholeString 1000 RAW_WHOLE_U = some FU := by
  have hno : ∀ l, l ∈ PHYS_U.map lineCodesOfStr → (10 : Nat) ∉ l := by
    intro l hl
    apply all_lines_u_no_nl l
    rw [← phys_u_map_append_eq]
    exact List.mem_append_left _ hl
  have hg := parseMirWholeString_join_generic 1000 PHYS_U hno
  rw [phys_u_map_append_eq] at hg
  rw [RAW_WHOLE_U]
  rw [hg]
  exact parse_mir_lines_u_ok

theorem parse_mir_whole_r_ok : parseMirWholeString 2000 RAW_WHOLE_R = some FR := by
  have hno : ∀ l, l ∈ PHYS_R.map lineCodesOfStr → (10 : Nat) ∉ l := by
    intro l hl
    apply all_lines_r_no_nl l
    rw [← phys_r_map_append_eq]
    exact List.mem_append_left _ hl
  have hg := parseMirWholeString_join_generic 2000 PHYS_R hno
  rw [phys_r_map_append_eq] at hg
  rw [RAW_WHOLE_R]
  rw [hg]
  exact parse_mir_lines_r_ok

theorem whole_run_u_eq (fuel : Nat) (mem : List (Nat × MVal)) (args : List MVal) :
    runParsed (parseMirWholeString 1000 RAW_WHOLE_U) fuel mem args =
      runParsed (parseMirLinesC 1000 ALL_LINES_U) fuel mem args := by
  rw [parse_mir_whole_u_ok, parse_mir_lines_u_ok]

theorem whole_run_r_eq (fuel : Nat) (mem : List (Nat × MVal)) (args : List MVal) :
    runParsed (parseMirWholeString 2000 RAW_WHOLE_R) fuel mem args =
      runParsed (parseMirLinesC 2000 ALL_LINES_R) fuel mem args := by
  rw [parse_mir_whole_r_ok, parse_mir_lines_r_ok]

/-- Headline theorem with `parseMirWholeString` taking ONE whole `String` argument per function. -/
theorem whole_string_mir_count_unknowns_equiv (T D : Nat) (hTD : T < D) (uo : Option (List W))
    (hbound : ∀ xs, uo = some xs → xs.length ≤ 1152921504606846975)
    (hsum : natPopOpt uo < 18446744073709551616)
    (fuel : Nat) (hf : 1000 * (uLenW uo + 1) + 20000 ≤ fuel) :
    runParsed (parseMirWholeString 1000 RAW_WHOLE_U) fuel (initMem T D uo) [.ptr ⟨T, []⟩] =
      runParsed (parseMirWholeString 2000 RAW_WHOLE_R) fuel (initMem T D uo) [.ptr ⟨T, []⟩] ∧
    runParsed (parseMirWholeString 1000 RAW_WHOLE_U) fuel (initMem T D uo) [.ptr ⟨T, []⟩] = .ok (.u (uSumW uo)) ∧
    runParsed (parseMirWholeString 2000 RAW_WHOLE_R) fuel (initMem T D uo) [.ptr ⟨T, []⟩] = .ok (.u (uSumW uo)) := by
  rw [whole_run_u_eq, whole_run_r_eq]
  exact parsed_count_unknowns_equiv T D hTD uo hbound hsum fuel hf

theorem whole_string_mir_nat_exact (T D : Nat) (hTD : T < D) (uo : Option (List W))
    (hbound : ∀ xs, uo = some xs → xs.length ≤ 1152921504606846975)
    (hsum : natPopOpt uo < 18446744073709551616)
    (fuel : Nat) (hf : 1000 * (uLenW uo + 1) + 20000 ≤ fuel) :
    outToNat (runParsed (parseMirWholeString 1000 RAW_WHOLE_U) fuel (initMem T D uo) [.ptr ⟨T, []⟩]) =
      some (natPopOpt uo) ∧
    outToNat (runParsed (parseMirWholeString 2000 RAW_WHOLE_R) fuel (initMem T D uo) [.ptr ⟨T, []⟩]) =
      some (natPopOpt uo) := by
  rw [whole_run_u_eq, whole_run_r_eq]
  exact parsed_count_unknowns_nat_exact T D hTD uo hbound hsum fuel hf

theorem whole_string_mir_rewrite_nat_mod (T D : Nat) (hTD : T < D) (xs : List W)
    (hbound : xs.length ≤ 1152921504606846975)
    (fuel : Nat) (hf : 500 * (xs.length + 1) + 3000 ≤ fuel) :
    outToNat (runParsed (parseMirWholeString 2000 RAW_WHOLE_R) fuel
      (initMem T D (some xs)) [.ptr ⟨T, []⟩]) =
      some (natPopList xs % 18446744073709551616) := by
  rw [whole_run_r_eq]
  exact parsed_rewrite_nat_mod_unconditional T D hTD xs hbound fuel hf

end MirFull
