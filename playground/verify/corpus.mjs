// 前端差分语料：人工边界用例 + 固定种子的伪随机表达式。
// 每条用例都只给「同一输入」，期望值由原生 oracle 或浏览器里的真实 WASM 重算。

function makeRng(seed) {
  let state = seed >>> 0;
  return () => {
    state = (state + 0x6d2b79f5) >>> 0;
    let value = Math.imul(state ^ (state >>> 15), 1 | state);
    value ^= value + Math.imul(value ^ (value >>> 7), 61 | value);
    return ((value ^ (value >>> 14)) >>> 0) / 4294967296;
  };
}

const TERNARY_ALGEBRAS = ["kleene", "lukasiewicz", "bochvar"];
const TERNARY_VALUES = ["0", "1", "X"];
const BELNAP_VALUES = ["T", "F", "B", "N"];

function pick(rng, items) {
  return items[Math.floor(rng() * items.length)];
}

function randomExpr(rng, depth = 3) {
  if (depth <= 0 || rng() < 0.3) {
    const leaves = ["a", "b", "c", "0", "1"];
    return pick(rng, leaves);
  }
  const kind = rng();
  if (kind < 0.25) return `(!${randomExpr(rng, depth - 1)})`;
  const op = pick(rng, ["&", "|", "=>"]);
  return `(${randomExpr(rng, depth - 1)} ${op} ${randomExpr(rng, depth - 1)})`;
}

function ternaryAssignment(rng, count = 2) {
  const vars = ["a", "b", "c"].slice(0, count);
  return vars.map((name) => `${name}=${pick(rng, TERNARY_VALUES)}`).join(",");
}

function belnapAssignment(rng, count = 2) {
  const vars = ["a", "b", "c"].slice(0, count);
  return vars.map((name) => `${name}=${pick(rng, BELNAP_VALUES)}`).join(",");
}

function curatedCases() {
  const andNetlist = "input a\ninput b\noutput y\ngate AND a b y\n";
  const elevenInputs = `${Array.from({ length: 11 }, (_, index) => `input i${index}`).join("\n")}\noutput y\ngate AND i0 i1 y\n`;
  return [
    // evalExpr
    ["evalExpr", ["a & (b | c)", "a=1,b=X,c=0", "kleene"]],
    ["evalExpr", ["a | b", "a=1,b=X", "kleene"]],
    ["evalExpr", ["a | b", "a=1,b=X", "lukasiewicz"]],
    ["evalExpr", ["a | b", "a=1,b=X", "bochvar"]],
    ["evalExpr", ["a => b", "a=X,b=X", "kleene"]],
    ["evalExpr", ["a => b", "a=X,b=X", "lukasiewicz"]],
    ["evalExpr", ["a => b", "a=X,b=X", "bochvar"]],
    ["evalExpr", ["a & b", "a=1", "kleene"]],
    ["evalExpr", ["a & b", "a=1,b=0", "kleene"]],
    ["evalExpr", ["!a | b", "a=0,b=X", "kleene"]],
    ["evalExpr", ["a <=> b", "a=X,b=X", "kleene"]],
    ["evalExpr", ["1 & X", "", "kleene"]],
    ["evalExpr", ["a &", "a=1", "kleene"]],
    ["evalExpr", ["", "", "kleene"]],
    ["evalExpr", ["a & b", "bad", "kleene"]],
    ["evalExpr", ["a & b", "a=1,Z", "kleene"]],
    ["evalExpr", ["a & b", "a=1,b=", "kleene"]],
    ["evalExpr", ["a", "a=1", "bogus"]],
    ["evalExpr", ["a", "a=22", "kleene"]],
    // truthTable
    ["truthTable", ["a & b", "kleene"]],
    ["truthTable", ["a | b", "lukasiewicz"]],
    ["truthTable", ["!(a & b)", "bochvar"]],
    ["truthTable", ["a", "kleene"]],
    ["truthTable", ["1", "kleene"]],
    ["truthTable", ["a & b & c", "kleene"]],
    ["truthTable", ["a & b & c & d & e & f & g & h & i & j & k", "kleene"]],
    ["truthTable", ["a &", "kleene"]],
    ["truthTable", ["a", "bogus"]],
    // equivalent
    ["equivalent", ["!(a & b)", "!a | !b", "kleene"]],
    ["equivalent", ["a & b", "a | b", "kleene"]],
    ["equivalent", ["a => b", "!a | b", "kleene"]],
    ["equivalent", ["a <=> b", "(a => b) & (b => a)", "kleene"]],
    ["equivalent", ["a | b", "b | a", "kleene"]],
    ["equivalent", ["a | b", "b | a", "lukasiewicz"]],
    ["equivalent", ["a | b", "b | a", "bochvar"]],
    ["equivalent", ["a", "a & b", "kleene"]],
    ["equivalent", ["a <=> b", "(a => b) & (b => a)", "lukasiewicz"]],
    ["equivalent", ["a &", "a", "kleene"]],
    ["equivalent", ["a", "a &", "kleene"]],
    ["equivalent", ["a", "a", "bogus"]],
    // belnapEval
    ["belnapEval", ["a & b", "a=N,b=B,c=T"]],
    ["belnapEval", ["a | b", "a=N,b=B"]],
    ["belnapEval", ["a & !a", "a=B"]],
    ["belnapEval", ["a | !a", "a=N"]],
    ["belnapEval", ["a => b", "a=T,b=F"]],
    ["belnapEval", ["a & b", "a=T"]],
    ["belnapEval", ["a & b", "a=Z"]],
    ["belnapEval", ["a &", "a=T"]],
    // belnapTable
    ["belnapTable", ["a & b"]],
    ["belnapTable", ["a | !a"]],
    ["belnapTable", ["a & b & c"]],
    ["belnapTable", ["a & b & c & d & e & f & g"]],
    ["belnapTable", ["a &"]],
    // belnapEquiv
    ["belnapEquiv", ["!(a & b)", "!a | !b"]],
    ["belnapEquiv", ["a & b", "b & a"]],
    ["belnapEquiv", ["a | b", "b | a"]],
    ["belnapEquiv", ["a & b", "a | b"]],
    ["belnapEquiv", ["a & !a", "0"]],
    ["belnapEquiv", ["a <=> b", "(a => b) & (b => a)"]],
    ["belnapEquiv", ["a & b & c & d & e & f & g & h & i", "0"]],
    ["belnapEquiv", ["a &", "a"]],
    ["belnapEquiv", ["a", "a &"]],
    // atpg
    ["atpg", [andNetlist, "kleene"]],
    ["atpg", [andNetlist, "lukasiewicz"]],
    ["atpg", [andNetlist, "bochvar"]],
    ["atpg", ["input a\noutput y\nbogus a y\n", "kleene"]],
    ["atpg", [elevenInputs, "kleene"]],
  ].map(([op, args], index) => ({
    id: `curated/${String(index).padStart(2, "0")}/${op}`,
    op,
    args,
  }));
}

function generatedCases() {
  const rng = makeRng(0x7a11ce);
  const cases = [];
  for (let index = 0; index < 16; index += 1) {
    cases.push({
      id: `generated/eval/${index}`,
      op: "evalExpr",
      args: [
        randomExpr(rng, 3),
        ternaryAssignment(rng, 1 + (index % 3)),
        TERNARY_ALGEBRAS[index % TERNARY_ALGEBRAS.length],
      ],
    });
  }
  for (let index = 0; index < 8; index += 1) {
    cases.push({
      id: `generated/belnap-eval/${index}`,
      op: "belnapEval",
      args: [randomExpr(rng, 2), belnapAssignment(rng, 1 + (index % 3))],
    });
  }
  for (let index = 0; index < 6; index += 1) {
    cases.push({
      id: `generated/table/${index}`,
      op: "truthTable",
      args: [randomExpr(rng, 2), TERNARY_ALGEBRAS[index % TERNARY_ALGEBRAS.length]],
    });
  }
  for (let index = 0; index < 6; index += 1) {
    const expr = randomExpr(rng, 2);
    cases.push({
      id: `generated/equiv/${index}`,
      op: "equivalent",
      args: [
        index % 2 === 0 ? expr : `!!(${expr})`,
        index % 2 === 0 ? `!!(${expr})` : randomExpr(rng, 2),
        TERNARY_ALGEBRAS[index % TERNARY_ALGEBRAS.length],
      ],
    });
  }
  for (let index = 0; index < 4; index += 1) {
    cases.push({
      id: `generated/belnap-table/${index}`,
      op: "belnapTable",
      args: [randomExpr(rng, 2)],
    });
  }
  for (let index = 0; index < 4; index += 1) {
    const expr = randomExpr(rng, 2);
    cases.push({
      id: `generated/belnap-equiv/${index}`,
      op: "belnapEquiv",
      args: [
        index % 2 === 0 ? expr : `!!(${expr})`,
        index % 2 === 0 ? `!!(${expr})` : randomExpr(rng, 2),
      ],
    });
  }
  return cases;
}

export function buildCorpus() {
  return [...curatedCases(), ...generatedCases()];
}