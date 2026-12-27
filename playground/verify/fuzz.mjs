// 前端差分模糊语料：固定种子生成表达式、赋值、等价对与网表，覆盖成功输出与错误文案。
// 每条用例只声明「同一输入」；期望值由原生 oracle 计算，浏览器 WASM 只负责复现。

export const FUZZ_SEEDS = [0x5eedf001, 0x5eedf002];
export const DEFAULT_FUZZ_COUNT = 600;

const OPS = [
  "evalExpr",
  "truthTable",
  "equivalent",
  "belnapEval",
  "belnapTable",
  "belnapEquiv",
  "atpg",
];
const OP_WEIGHTS = [
  ["evalExpr", 24],
  ["truthTable", 14],
  ["equivalent", 20],
  ["belnapEval", 15],
  ["belnapTable", 7],
  ["belnapEquiv", 12],
  ["atpg", 8],
];
const TERNARY_ALGEBRAS = ["kleene", "lukasiewicz", "bochvar"];
const TERNARY_VALUES = ["0", "1", "X"];
const BELNAP_VALUES = ["T", "F", "B", "N"];
const BELNAP_ALIASES = ["0", "1", "?", "*"];
const VARS = ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k"];
const BAD_ALGEBRAS = ["bogus", "nope", ""];
const BAD_TERNARY_EXPRS = ["", "a &", "(a | b", "a ?? b", "a & & b", "!", "((a)"];
const BAD_TERNARY_ASSIGNS = ["bad", "a=", "=1", "a=1,b=Z", "a=1,b=22", "a=1,b="];
const BAD_BELNAP_ASSIGNS = ["bad", "a=", "=T", "a=T,b=Z", "a=T,b=BB", "a=T,b="];
const BAD_NETLISTS = [
  "input a\noutput y\nbogus a y",
  "input a\noutput y\nnot a nope",
  "input a\noutput y\ngate BOGUS a a y",
  "gate AND a b y\noutput y",
  "input a\noutput y\ngate AND a b y",
  "input a\ninput b\noutput y\ngate AND a",
];

function makeRng(seed) {
  let state = seed >>> 0;
  return () => {
    state = (state + 0x6d2b79f5) >>> 0;
    let value = Math.imul(state ^ (state >>> 15), 1 | state);
    value ^= value + Math.imul(value ^ (value >>> 7), 61 | value);
    return ((value ^ (value >>> 14)) >>> 0) / 4294967296;
  };
}

function pick(rng, items) {
  return items[Math.floor(rng() * items.length)];
}

function weightedOp(rng) {
  const total = OP_WEIGHTS.reduce((sum, [, weight]) => sum + weight, 0);
  let roll = rng() * total;
  for (const [op, weight] of OP_WEIGHTS) {
    roll -= weight;
    if (roll < 0) return op;
  }
  return OPS[0];
}

function randomExpr(rng, vars, depth, allowX) {
  if (depth <= 0 || rng() < 0.28) {
    const leaves = [...vars];
    if (allowX && rng() < 0.08) leaves.push("X");
    if (rng() < 0.08) leaves.push("0", "1");
    return pick(rng, leaves);
  }
  if (rng() < 0.22) return `!(${randomExpr(rng, vars, depth - 1, allowX)})`;
  const op = pick(rng, ["&", "|", "=>", "<=>"]);
  return `(${randomExpr(rng, vars, depth - 1, allowX)} ${op} ${randomExpr(rng, vars, depth - 1, allowX)})`;
}

function makeVars(rng, max = 4) {
  const count = 1 + Math.floor(rng() * max);
  return VARS.slice(0, count);
}

function makeAssignment(rng, vars, values) {
  const take = 1 + Math.floor(rng() * vars.length);
  const parts = vars.slice(0, take).map((name) => `${name}=${pick(rng, values)}`);
  if (rng() < 0.12) parts.pop();
  return parts.join(",");
}

function makeBelnapAssignment(rng, vars) {
  if (rng() < 0.18) {
    const take = 1 + Math.floor(rng() * vars.length);
    return vars.slice(0, take)
      .map((name) => `${name}=${pick(rng, [...BELNAP_VALUES, ...BELNAP_ALIASES])}`)
      .join(",");
  }
  return makeAssignment(rng, vars, BELNAP_VALUES);
}

function makePair(rng, vars, depth, allowX) {
  const left = randomExpr(rng, vars, depth, allowX);
  const mode = rng();
  if (mode < 0.32) return [left, left];
  if (mode < 0.52) return [left, `!!(${left})`];
  if (mode < 0.62) return [left, `(${left}) & (${left})`];
  return [left, randomExpr(rng, vars, depth, allowX)];
}

function makeNetlist(rng) {
  const inputCount = 2 + Math.floor(rng() * 3);
  const inputs = Array.from({ length: inputCount }, (_, index) => `i${index}`);
  const lines = inputs.map((name) => `input ${name}`);
  const signals = [...inputs];
  const binary = ["AND", "OR", "XOR", "XOR2", "NAND", "NOR"];
  const gateCount = 1 + Math.floor(rng() * 3);
  for (let index = 0; index < gateCount; index += 1) {
    const out = `t${index}`;
    const kind = rng();
    if (kind < 0.14) {
      lines.push(`not ${pick(rng, signals)} ${out}`);
    } else if (kind < 0.24) {
      lines.push(`buf ${pick(rng, signals)} ${out}`);
    } else if (kind < 0.32) {
      lines.push(`const ${pick(rng, TERNARY_VALUES)} ${out}`);
    } else {
      lines.push(`gate ${pick(rng, binary)} ${pick(rng, signals)} ${pick(rng, signals)} ${out}`);
    }
    signals.push(out);
  }
  lines.push(`output ${pick(rng, signals)}`);
  return lines.join("\n");
}

function makeCase(rng, op, index, seedHex) {
  const id = `fuzz/${seedHex}/${String(index).padStart(4, "0")}/${op}`;
  const malformed = rng() < 0.11;
  const algebra = TERNARY_ALGEBRAS[index % TERNARY_ALGEBRAS.length];
  let args;
  if (op === "evalExpr") {
    const vars = makeVars(rng);
    let expr = randomExpr(rng, vars, 3, true);
    let assign = makeAssignment(rng, vars, TERNARY_VALUES);
    let alg = algebra;
    if (malformed) {
      const kind = rng();
      if (kind < 0.4) expr = pick(rng, BAD_TERNARY_EXPRS);
      else if (kind < 0.8) assign = pick(rng, BAD_TERNARY_ASSIGNS);
      else alg = pick(rng, BAD_ALGEBRAS);
    }
    args = [expr, assign, alg];
  } else if (op === "truthTable") {
    let vars = makeVars(rng, 4);
    let expr = randomExpr(rng, vars, 2, true);
    let alg = algebra;
    if (malformed) {
      const kind = rng();
      if (kind < 0.35) expr = pick(rng, BAD_TERNARY_EXPRS);
      else if (kind < 0.65) expr = VARS.slice(0, 11).join(" & ");
      else alg = pick(rng, BAD_ALGEBRAS);
    }
    args = [expr, alg];
  } else if (op === "equivalent") {
    const vars = makeVars(rng, 3);
    let [left, right] = makePair(rng, vars, 2, true);
    let alg = algebra;
    if (malformed) {
      const kind = rng();
      if (kind < 0.35) left = pick(rng, BAD_TERNARY_EXPRS);
      else if (kind < 0.7) right = pick(rng, BAD_TERNARY_EXPRS);
      else alg = pick(rng, BAD_ALGEBRAS);
    }
    args = [left, right, alg];
  } else if (op === "belnapEval") {
    const vars = makeVars(rng, 3);
    let expr = randomExpr(rng, vars, 3, false);
    let assign = makeBelnapAssignment(rng, vars);
    if (malformed) {
      if (rng() < 0.5) expr = pick(rng, BAD_TERNARY_EXPRS);
      else assign = pick(rng, BAD_BELNAP_ASSIGNS);
    }
    args = [expr, assign];
  } else if (op === "belnapTable") {
    const vars = makeVars(rng, rng() < 0.18 ? 4 : 3);
    let expr = randomExpr(rng, vars, 2, false);
    if (malformed) {
      if (rng() < 0.4) expr = pick(rng, BAD_TERNARY_EXPRS);
      else expr = VARS.slice(0, 7).join(" & ");
    }
    args = [expr];
  } else if (op === "belnapEquiv") {
    const vars = makeVars(rng, 3);
    let [left, right] = makePair(rng, vars, 2, false);
    if (malformed) {
      if (rng() < 0.5) left = pick(rng, BAD_TERNARY_EXPRS);
      else right = pick(rng, BAD_TERNARY_EXPRS);
    }
    args = [left, right];
  } else {
    let netlist = makeNetlist(rng);
    let alg = algebra;
    if (malformed) {
      if (rng() < 0.55) netlist = pick(rng, BAD_NETLISTS);
      else alg = pick(rng, BAD_ALGEBRAS);
    }
    args = [netlist, alg];
  }
  return { id, op, args, malformed };
}

function casesForSeed(seed, count, offset) {
  const rng = makeRng(seed);
  const seedHex = seed.toString(16);
  const cases = [];
  for (let index = 0; index < count; index += 1) {
    const op = index < OPS.length ? OPS[index] : weightedOp(rng);
    cases.push(makeCase(rng, op, offset + index, seedHex));
  }
  return cases;
}

export function buildFuzzCorpus({ total = DEFAULT_FUZZ_COUNT, seeds = FUZZ_SEEDS } = {}) {
  if (!Number.isInteger(total) || total < 0) throw new Error("模糊用例数需要非负整数");
  if (!Array.isArray(seeds) || seeds.length === 0) throw new Error("模糊种子列表不能为空");
  const base = Math.floor(total / seeds.length);
  const remainder = total % seeds.length;
  const cases = [];
  let offset = 0;
  for (let index = 0; index < seeds.length; index += 1) {
    const count = base + (index < remainder ? 1 : 0);
    cases.push(...casesForSeed(seeds[index], count, offset));
    offset += count;
  }
  return cases;
}

export function fuzzSelfTest() {
  const first = buildFuzzCorpus({ total: 35, seeds: [0x5eedf001, 0x5eedf002] });
  const second = buildFuzzCorpus({ total: 35, seeds: [0x5eedf001, 0x5eedf002] });
  const other = buildFuzzCorpus({ total: 35, seeds: [0x5eedf003, 0x5eedf004] });
  const ops = new Set(first.map((item) => item.op));
  const malformed = first.filter((item) => item.malformed).length;
  const algebras = new Set();
  for (const item of first) {
    if (item.op === "evalExpr" || item.op === "equivalent") algebras.add(item.args[2]);
    if (item.op === "truthTable" || item.op === "atpg") algebras.add(item.args[1]);
  }
  const deterministic = JSON.stringify(first) === JSON.stringify(second);
  const seedSensitive = JSON.stringify(first) !== JSON.stringify(other);
  const opCovered = OPS.every((op) => ops.has(op));
  const algebraCovered = TERNARY_ALGEBRAS.every((name) => algebras.has(name));
  const mixed = malformed > 0 && malformed < first.length;
  return {
    ok: deterministic && seedSensitive && opCovered && algebraCovered && mixed,
    deterministic,
    seedSensitive,
    opCovered,
    algebraCovered,
    mixed,
    cases: first.length,
    malformed,
  };
}