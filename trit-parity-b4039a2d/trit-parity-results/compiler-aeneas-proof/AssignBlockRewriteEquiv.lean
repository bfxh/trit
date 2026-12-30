import ExtractAdaptedRealAssignConcrete

namespace AssignBlockRewriteEquiv

open Aeneas Aeneas.Std

/-- Pure expression-level model of the original `let (o, x) = match alg ...; self.ones[w] = o;
new_unknowns.push(x)` block (using pure `U64` ops and `List` append for `Vec.push` on `some`). -/
def origAndBlock (alg : trit_core.algebra.Algebra) (o1 o2 x1 x2 m : Std.U64)
    (newUnknowns : Option (List Std.U64)) : Std.U64 × Option (List Std.U64) :=
  let (o, x) :=
    match alg with
    | .Bochvar =>
        let x_out := (x1 ||| x2) &&& m
        (((o1 &&& o2) &&& (~~~x_out)) &&& m, x_out)
    | .Kleene | .Lukasiewicz =>
        let f1 := (~~~o1) &&& (~~~x1)
        let f2 := (~~~o2) &&& (~~~x2)
        let o_out := (o1 &&& o2) &&& m
        let f_out := (f1 ||| f2) &&& m
        (o_out, (~~~(o_out ||| f_out)) &&& m)
  (o, newUnknowns.map (fun ps => ps ++ [x]))

/-- Pure expression-level model of the minimally rewritten per-branch assignment block. -/
def rewriteAndBlock (alg : trit_core.algebra.Algebra) (o1 o2 x1 x2 m : Std.U64)
    (newUnknowns : Option (List Std.U64)) : Std.U64 × Option (List Std.U64) :=
  match alg with
  | .Bochvar =>
      let x_out := (x1 ||| x2) &&& m
      let onesW := ((o1 &&& o2) &&& (~~~x_out)) &&& m
      (onesW, newUnknowns.map (fun ps => ps ++ [x_out]))
  | .Kleene | .Lukasiewicz =>
      let f1 := (~~~o1) &&& (~~~x1)
      let f2 := (~~~o2) &&& (~~~x2)
      let o_out := (o1 &&& o2) &&& m
      let f_out := (f1 ||| f2) &&& m
      (o_out, newUnknowns.map (fun ps => ps ++ [(~~~(o_out ||| f_out)) &&& m]))

theorem and_block_rewrite_equiv (alg : trit_core.algebra.Algebra) (o1 o2 x1 x2 m : Std.U64)
    (newUnknowns : Option (List Std.U64)) :
    origAndBlock alg o1 o2 x1 x2 m newUnknowns =
      rewriteAndBlock alg o1 o2 x1 x2 m newUnknowns := by
  cases alg <;> rfl

def origOrBlock (alg : trit_core.algebra.Algebra) (o1 o2 x1 x2 m : Std.U64)
    (newUnknowns : Option (List Std.U64)) : Std.U64 × Option (List Std.U64) :=
  let (o, x) :=
    match alg with
    | .Bochvar =>
        let x_out := (x1 ||| x2) &&& m
        (((o1 ||| o2) &&& (~~~x_out)) &&& m, x_out)
    | .Kleene | .Lukasiewicz =>
        let f1 := (~~~o1) &&& (~~~x1)
        let f2 := (~~~o2) &&& (~~~x2)
        let o_out := (o1 ||| o2) &&& m
        let f_out := (f1 &&& f2) &&& m
        (o_out, (~~~(o_out ||| f_out)) &&& m)
  (o, newUnknowns.map (fun ps => ps ++ [x]))

def rewriteOrBlock (alg : trit_core.algebra.Algebra) (o1 o2 x1 x2 m : Std.U64)
    (newUnknowns : Option (List Std.U64)) : Std.U64 × Option (List Std.U64) :=
  match alg with
  | .Bochvar =>
      let x_out := (x1 ||| x2) &&& m
      let onesW := ((o1 ||| o2) &&& (~~~x_out)) &&& m
      (onesW, newUnknowns.map (fun ps => ps ++ [x_out]))
  | .Kleene | .Lukasiewicz =>
      let f1 := (~~~o1) &&& (~~~x1)
      let f2 := (~~~o2) &&& (~~~x2)
      let o_out := (o1 ||| o2) &&& m
      let f_out := (f1 &&& f2) &&& m
      (o_out, newUnknowns.map (fun ps => ps ++ [(~~~(o_out ||| f_out)) &&& m]))

theorem or_block_rewrite_equiv (alg : trit_core.algebra.Algebra) (o1 o2 x1 x2 m : Std.U64)
    (newUnknowns : Option (List Std.U64)) :
    origOrBlock alg o1 o2 x1 x2 m newUnknowns =
      rewriteOrBlock alg o1 o2 x1 x2 m newUnknowns := by
  cases alg <;> rfl

end AssignBlockRewriteEquiv
