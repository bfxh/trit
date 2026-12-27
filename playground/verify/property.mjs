// 状态机/属性测试的纯逻辑：固定种子交互序列 + 页面级 LTL 不变量。
export const RANDOM_SEEDS = [0x5eed0010, 0x5eed0021, 0x5eed002d];
export const SEQUENCE_LENGTH = 9;

export const MODE_DEFAULTS = {
  ternary: {
    exprA: "a & (b | c)",
    exprB: "(a & b) | (a & c)",
    assign: "a=1,b=X,c=0",
  },
  belnap: {
    exprA: "a & b",
    exprB: "b & a",
    assign: "a=N,b=B,c=T",
  },
};

const TERNARY_ALGEBRAS = ["kleene", "lukasiewicz", "bochvar"];
const ERROR_PREFIXES = [
  "解析失败：",
  "左式解析失败：",
  "右式解析失败：",
  "赋值应为 name=value",
  "未知取值",
  "未知四值",
  "未知语义",
  "四值真值表最多 6 个变量",
  "Belnap 等价最多 8 个变量",
  "ATPG 最多 10 个主输入",
  "WASM 加载失败：",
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

export function isErrorStatus(status) {
  const text = String(status ?? "");
  if (/^第 \d+ 行：/.test(text)) return true;
  if (text.includes("超过 10")) return true;
  return ERROR_PREFIXES.some((prefix) => text.startsWith(prefix));
}

export function generateActions(seed, length = SEQUENCE_LENGTH) {
  const rng = makeRng(seed);
  const actions = [];
  let plannedMode = "ternary";
  for (let index = 0; index < length; index += 1) {
    const kind = rng();
    if (kind < 0.24) {
      const wanted = rng() < 0.5 ? "ternary" : "belnap";
      // 随机交互专门覆盖真实模式切换；当前页签重选的幂等性由 tab-activation-semantics 场景覆盖。
      const mode = wanted === plannedMode
        ? (plannedMode === "ternary" ? "belnap" : "ternary")
        : wanted;
      plannedMode = mode;
      actions.push({ kind: "switch", mode });
    } else if (kind < 0.46) {
      actions.push({
        kind: "eval",
        valid: rng() < 0.72,
        variant: Math.floor(rng() * 3),
        algebra: pick(rng, TERNARY_ALGEBRAS),
      });
    } else if (kind < 0.60) {
      actions.push({
        kind: "table",
        valid: rng() < 0.72,
        variant: Math.floor(rng() * 3),
      });
    } else if (kind < 0.74) {
      actions.push({
        kind: "equiv",
        valid: rng() < 0.72,
        variant: Math.floor(rng() * 3),
      });
    } else if (kind < 0.88) {
      actions.push({
        kind: "atpg",
        valid: rng() < 0.72,
        variant: Math.floor(rng() * 2),
        algebra: pick(rng, TERNARY_ALGEBRAS),
      });
    } else {
      actions.push({
        kind: "ctrl-enter",
        variant: Math.floor(rng() * 3),
        algebra: pick(rng, TERNARY_ALGEBRAS),
      });
    }
  }
  return actions;
}

export function checkInvariants(snap) {
  const violations = [];
  const modes = ["ternary", "belnap"];
  if (!modes.includes(snap.bodyMode)) violations.push(`body[data-mode]=${snap.bodyMode}`);
  if (snap.bodyMode === "ternary") {
    if (snap.tab3Selected !== "true" || snap.tab4Selected !== "false") {
      violations.push("三值页签 aria-selected 与模式不一致");
    }
    if (snap.algebraDisabled !== false) violations.push("三值模式语义下拉框被禁用");
  } else if (snap.bodyMode === "belnap") {
    if (snap.tab3Selected !== "false" || snap.tab4Selected !== "true") {
      violations.push("Belnap 页签 aria-selected 与模式不一致");
    }
    if (snap.algebraDisabled !== true) violations.push("Belnap 模式语义下拉框未禁用");
  }
  if (snap.bodyWasm !== "ready") violations.push(`body[data-wasm]=${snap.bodyWasm}`);
  if (!Array.isArray(snap.buttonsDisabled) || snap.buttonsDisabled.length !== 4
    || snap.buttonsDisabled.some(Boolean)) {
    violations.push("四个运行按钮应全部可用");
  }
  if (snap.statusRole !== "status") violations.push("status 缺少 role=status");
  if (snap.statusLive !== "polite") violations.push("status 缺少 aria-live=polite");
  if (!snap.seq || !/^\d+$/.test(snap.seq) || Number(snap.seq) < 1) {
    violations.push(`body[data-seq] 非法：${snap.seq}`);
  }
  if (!snap.status) violations.push("status 为空");
  if (!["ok", "bad"].includes(snap.statusClass)) {
    violations.push(`statusClass 非法：${snap.statusClass}`);
  }
  const error = isErrorStatus(snap.status);
  const bad = error || snap.status === "不等价";
  if (bad && snap.statusClass !== "bad") violations.push(`状态 ${snap.status} 应为 bad 样式`);
  if (!bad && snap.status && ["求值完成", "真值表", "等价", "ATPG 完成"].includes(snap.status)
    && snap.statusClass !== "ok") {
    violations.push(`状态 ${snap.status} 应为 ok 样式`);
  }
  const meta = String(snap.meta ?? "");
  const result = String(snap.result ?? "");
  if (snap.status === "求值完成") {
    if (!["kleene", "lukasiewicz", "bochvar", "belnap"].includes(meta)) {
      violations.push(`求值 meta 非语义：${meta}`);
    }
    if (!/\n  = [01XTFBN]$/.test(result)) violations.push("求值结果格式不符");
  } else if (snap.status === "真值表") {
    if (!/^\d+ 行$/.test(meta)) violations.push(`真值表 meta 非法：${meta}`);
    if (!result) violations.push("真值表结果为空");
  } else if (snap.status === "等价" || snap.status === "不等价") {
    if (!/^\d+ 个变量$/.test(meta)) violations.push(`等价 meta 非法：${meta}`);
    if (snap.status === "等价" && !result.startsWith("A ≡ B 在 ")) {
      violations.push("等价结果格式不符");
    }
    if (snap.status === "不等价" && !result.startsWith("反例：")) {
      violations.push("不等价反例格式不符");
    }
  } else if (snap.status === "ATPG 完成") {
    if (!/^覆盖 .+ · \d+ 个向量 · (kleene|lukasiewicz|bochvar)$/.test(meta)) {
      violations.push(`ATPG meta 非法：${meta}`);
    }
    if (!result.startsWith("覆盖 ")) violations.push("ATPG 结果格式不符");
  }
  return violations;
}

export function describeAction(action) {
  return JSON.stringify(action);
}