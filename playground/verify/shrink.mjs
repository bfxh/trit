// 反例收缩：ddmin 风格，保持动作顺序，删掉对失败没有贡献的步骤。
export async function shrinkSequence(actions, fails) {
  if (!Array.isArray(actions) || actions.length === 0) {
    throw new Error("收缩器需要非空动作序列");
  }
  if (!(await fails(actions))) {
    throw new Error("收缩失败：输入序列本身不触发失败");
  }
  let current = actions.slice();
  let granularity = 2;
  while (current.length > 1) {
    const chunk = Math.ceil(current.length / granularity);
    let reduced = false;
    for (let start = 0; start < current.length; start += chunk) {
      const candidate = [
        ...current.slice(0, start),
        ...current.slice(start + chunk),
      ];
      if (candidate.length === 0) continue;
      if (await fails(candidate)) {
        current = candidate;
        granularity = Math.max(2, granularity - 1);
        reduced = true;
        break;
      }
    }
    if (!reduced) {
      if (granularity >= current.length) break;
      granularity = Math.min(current.length, granularity * 2);
    }
  }
  return current;
}

// 不依赖浏览器的收缩器自检：两条合成性质各应收缩到唯一最小子序列。
export async function shrinkSelfTest() {
  const seq = ["noop", "switch-belnap", "noop", "eval-bad", "switch-ternary", "noop"];
  const shrunk = await shrinkSequence(seq, async (candidate) => {
    const belnap = candidate.indexOf("switch-belnap");
    const bad = candidate.indexOf("eval-bad");
    return belnap >= 0 && bad > belnap;
  });
  const single = await shrinkSequence(
    ["x", "y", "boom", "z"],
    async (candidate) => candidate.includes("boom"),
  );
  return {
    ok: JSON.stringify(shrunk) === JSON.stringify(["switch-belnap", "eval-bad"])
      && JSON.stringify(single) === JSON.stringify(["boom"]),
    shrunk,
    single,
  };
}