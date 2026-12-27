// 前端验证期望表、无障碍树摘要与名称排序辅助。

export const TERNARY_AND_ROWS = [
  ["0", "0", "0"], ["1", "0", "0"], ["X", "0", "0"],
  ["0", "1", "0"], ["1", "1", "1"], ["X", "1", "X"],
  ["0", "X", "0"], ["1", "X", "X"], ["X", "X", "X"],
];

export const BELNAP_AND_ROWS = [
  ["N", "N", "N"], ["F", "N", "F"], ["T", "N", "N"], ["B", "N", "F"],
  ["N", "F", "F"], ["F", "F", "F"], ["T", "F", "F"], ["B", "F", "F"],
  ["N", "T", "N"], ["F", "T", "F"], ["T", "T", "T"], ["B", "T", "B"],
  ["N", "B", "F"], ["F", "B", "F"], ["T", "B", "B"], ["B", "B", "B"],
];

export function expectedTable(rows) {
  return ["a b | 值", ...rows.map(([a, b, value]) => `${a} ${b} | ${value}`)].join("\n");
}

export function axSummary(tree) {
  const nodes = (tree.nodes || []).map((raw) => ({
    id: raw.nodeId,
    ignored: !!raw.ignored,
    role: raw.role?.value || "",
    name: (raw.name?.value || "").trim(),
    description: (raw.description?.value || "").trim(),
    props: Object.fromEntries((raw.properties || []).map((prop) => [prop.name, prop.value?.value])),
    childIds: raw.childIds || [],
  }));
  const byId = new Map(nodes.map((node) => [node.id, node]));
  const visible = nodes.filter((node) => !node.ignored);
  const textOf = (node, seen = new Set()) => {
    if (!node || seen.has(node.id)) return "";
    seen.add(node.id);
    const parts = [];
    if (node.name) parts.push(node.name);
    for (const childId of node.childIds) {
      const child = byId.get(childId);
      if (!child || child.ignored) continue;
      const text = textOf(child, seen);
      if (text) parts.push(text);
    }
    return parts.join(" ");
  };
  return { nodes, visible, byId, textOf };
}

export function sortedNames(nodes) {
  return nodes.map((node) => node.name).sort();
}
