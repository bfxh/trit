// 固定种子随机交互的执行器：真实 CDP 输入 + 页面状态机/LTL 不变量检查。
import {
  MODE_DEFAULTS,
  checkInvariants,
  describeAction,
  isErrorStatus,
} from "./property.mjs";

async function waitNextSeq(page, previous) {
  await page.waitFor(
    (prev) => Number(document.body?.dataset.seq || 0) > Number(prev),
    { description: `操作序号推进（> ${previous}）`, args: [previous] },
  );
}

function pickVariant(list, variant) {
  return list[variant % list.length];
}

async function prepareEval(page, action, before) {
  const ternary = before.bodyMode === "ternary";
  if (ternary) await page.select("#algebra", action.algebra);
  let expr;
  let assign;
  if (action.valid) {
    const [e, a] = pickVariant(ternary
      ? [["a & b", "a=1,b=X"], ["a | b", "a=0,b=X"], ["a => b", "a=X,b=X"]]
      : [["a & b", "a=N,b=B"], ["a | b", "a=T,b=F"], ["!a", "a=B"]], action.variant);
    expr = e;
    assign = a;
  } else {
    const [e, a] = pickVariant(ternary
      ? [["a &", "a=1"], ["a & b", "bad"], ["a & b", "a=1,Z"]]
      : [["a &", "a=T"], ["a", "a=Z"], ["a & b", "a=T,b=Q"]], action.variant);
    expr = e;
    assign = a;
  }
  await page.fill("#exprA", expr);
  await page.fill("#assign", assign);
  return { expr, assign, meta: ternary ? action.algebra : "belnap" };
}

async function performAction(page, action, before) {
  const pending = () => waitNextSeq(page, before.seq);
  if (action.kind === "switch") {
    await page.click(action.mode === "ternary" ? "#tab3" : "#tab4");
    await page.waitFor(
      (mode) => document.body?.dataset.mode === mode,
      { description: `切到 ${action.mode}`, args: [action.mode] },
    );
    return { expect: { switchTo: action.mode } };
  }
  if (action.kind === "eval") {
    const prepared = await prepareEval(page, action, before);
    await page.click("#btn-eval");
    await pending();
    return {
      expect: {
        success: action.valid,
        status: "求值完成",
        meta: prepared.meta,
        expr: prepared.expr,
        values: before.bodyMode === "ternary" ? ["0", "1", "X"] : ["T", "F", "B", "N"],
      },
    };
  }
  if (action.kind === "table") {
    const ternary = before.bodyMode === "ternary";
    const expr = action.valid
      ? pickVariant(ternary ? ["a & b", "a | b", "!a"] : ["a & b", "a | b", "!a"], action.variant)
      : pickVariant(ternary ? ["a &", "a |", "a & b & c & d & e & f & g & h & i & j & k"]
        : ["a &", "a |", "a & b & c & d & e & f & g"], action.variant);
    await page.fill("#exprA", expr);
    await page.click("#btn-table");
    await pending();
    return { expect: { success: action.valid, status: "真值表" } };
  }
  if (action.kind === "equiv") {
    const ternary = before.bodyMode === "ternary";
    const [left, right] = action.valid
      ? pickVariant(ternary
        ? [["!(a & b)", "!a | !b"], ["a & b", "a | b"], ["a => b", "!a | b"]]
        : [["b & a", "a & b"], ["a & b", "a | b"], ["!a", "!a"]], action.variant)
      : pickVariant([["a &", "a"], ["a", "b &"], ["a & b", "a |"]], action.variant);
    await page.fill("#exprA", left);
    await page.fill("#exprB", right);
    await page.click("#btn-equiv");
    await pending();
    return { expect: { success: action.valid, status: "等价或不等价" } };
  }
  if (action.kind === "atpg") {
    const netlist = action.valid
      ? pickVariant([
        "input a\ninput b\noutput y\ngate AND a b y",
        "input a\ninput b\noutput y\ngate OR a b y",
      ], action.variant)
      : pickVariant([
        "input a\noutput y\nbogus a y",
        `${Array.from({ length: 11 }, (_, i) => `input i${i}`).join("\n")}\noutput y\ngate AND i0 i1 y`,
      ], action.variant);
    await page.fill("#netlist", netlist);
    await page.select("#atpg-algebra", action.algebra);
    await page.click("#btn-atpg");
    await pending();
    return { expect: { success: action.valid, status: "ATPG 完成", metaSuffix: ` · ${action.algebra}` } };
  }
  if (action.kind === "ctrl-enter") {
    const prepared = await prepareEval(page, { ...action, valid: true }, before);
    await page.pressCtrlEnter();
    await pending();
    return {
      expect: {
        success: true,
        status: "求值完成",
        meta: prepared.meta,
        expr: prepared.expr,
        values: before.bodyMode === "ternary" ? ["0", "1", "X"] : ["T", "F", "B", "N"],
      },
    };
  }
  throw new Error(`未知随机动作：${describeAction(action)}`);
}

function validateStep(action, before, after, expect) {
  const failures = checkInvariants(after);
  if (expect.switchTo) {
    if (after.bodyMode !== expect.switchTo) {
      failures.push(`模式应为 ${expect.switchTo}，实际 ${after.bodyMode}`);
    }
    const defaults = MODE_DEFAULTS[expect.switchTo];
    for (const field of ["exprA", "exprB", "assign"]) {
      if (after[field] !== defaults[field]) {
        failures.push(`默认值 ${field} 不符：期望 ${JSON.stringify(defaults[field])}，实际 ${JSON.stringify(after[field])}`);
      }
    }
    return failures;
  }
  const error = isErrorStatus(after.status);
  if (expect.success) {
    if (error) failures.push(`预期成功却报错：${after.status}`);
    if (expect.status === "等价或不等价") {
      if (after.status !== "等价" && after.status !== "不等价") {
        failures.push(`等价状态异常：${after.status}`);
      }
    } else if (expect.status && after.status !== expect.status) {
      failures.push(`状态应为 ${expect.status}，实际 ${after.status}`);
    }
    if (expect.meta && after.meta !== expect.meta) {
      failures.push(`meta 应为 ${expect.meta}，实际 ${after.meta}`);
    }
    if (expect.metaSuffix && !String(after.meta).endsWith(expect.metaSuffix)) {
      failures.push(`meta 应以 ${expect.metaSuffix} 结尾，实际 ${after.meta}`);
    }
    if (expect.expr && !String(after.result).startsWith(`${expect.expr}\n  = `)) {
      failures.push(`结果应以输入表达式开头：${after.result}`);
    }
    if (expect.values && !expect.values.includes(String(after.result).trim().slice(-1))) {
      failures.push(`结果值不在 ${expect.values.join("/")}：${after.result}`);
    }
  } else {
    if (!error) failures.push(`预期报错却成功：${after.status}`);
    if (after.result !== before.result) failures.push("错误覆盖了旧结果");
    if (after.meta !== before.meta) failures.push("错误覆盖了旧 meta");
  }
  return failures;
}

// 从全新页面重放一段动作；返回是否通过、检查数与首个失败；不抛出（供收缩器复用）。
export async function replayActions(page, reset, actions) {
  await reset();
  let current = null;
  try {
    for (let index = 0; index < actions.length; index += 1) {
      current = actions[index];
      const before = await page.snapshot();
      const { expect } = await performAction(page, current, before);
      const after = await page.snapshot();
      const failures = validateStep(current, before, after, expect);
      if (failures.length > 0) {
        return {
          ok: false,
          checks: (index + 1) * 2,
          step: index,
          action: current,
          failure: `第 ${index + 1} 步 ${describeAction(current)}：${failures.join("；")}`,
        };
      }
    }
    return { ok: true, checks: actions.length * 2 };
  } catch (error) {
    const step = current ? actions.indexOf(current) : 0;
    return {
      ok: false,
      checks: (step + 1) * 2,
      step,
      action: current,
      failure: `第 ${step + 1} 步执行异常 ${describeAction(current)}：${error.message || error}`,
    };
  }
}