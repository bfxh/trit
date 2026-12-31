# trit-graph: ternary structural foundation layer (M6)

Provides the groundwork for later ternary graph/tree/hypergraph models (TriMPNN, Tri-TreeOracle, Tri-TD-GNN…).
**No training, no inference**; only minimal semantics and bit-operation primitives for "structure + ternary".

M6 adds **end-to-end ternary node classification** on top of M5 (TriMPNN M0): one message-passing layer + ternary head,
soft-relaxation training, hard three-vote inference; the council rule is extracted into shared `tally`, used by hyperedges, bags, and graph neighbors.

## Data structures

```rust
TritGraph
├── 节点：pos / neg 两个位集（都 0 = Unknown），另有 critical 掩码
└── 边  ：pos / neg / valid 三个位集
          valid=0 → 不存在；valid=1 且 pos/neg 都 0 → 中立
```

- Node states: `+1` support, `0` unknown, `-1` oppose (default `0`).
- Edge states: `Some(+1)` support, `Some(-1)` oppose, `Some(0)` neutral, `None` absent.
- Two adjacency representations:
  - **Dense bitset** `TritGraph`: `n × ceil(n/64)` `u64` words, one copy for each of the three node states;
  - **Sparse CSR** `TritCsr`: `n + nnz`, edge table stores target and ternary state; memory grows linearly when edges are few.
- `TritHypergraph`: ternary hyperedge = member bitset + its own ternary state + critical bit;
- `TreeDecomposition`: bags (node bitsets) + bag tree (parent pointers), with coverage/running-intersection validation.

## API

| Method | Purpose | Complexity |
|---|---|---|
| `new(n)` / `set_node` / `node` | Build graph and node ternary states | O(1) |
| `set_edge(u, v, Option<Ternary>)` / `edge` | The four edge states | O(1) |
| `set_critical(node, bool)` | Critical node (a negative vote can trigger strong veto) | O(1) |
| `for_each_out(u, f)` | Iterate existing out-edges of `u` (with states) | O(n/64 + out-degree) |
| `out_degree` / `out_counts` | Out-degree / counts of the three edge states | O(n/64) |
| `topological_order` / `is_dag` | Kahn topological order; returns `None` on cycles | O(n²/64 + E) |
| `dfs_tree(root)` | DFS spanning tree (parent pointers + preorder) | Same as above |
| `council(u)` | Ternary council: neighbor votes combine into one verdict | O(out-degree) |
| `TritCsr::from_dense` | Dense → sparse (preserves node ternary states and critical bits) | O(n + E) |
| `TritCsr::neighbors` | CSR neighbor iteration | O(out-degree) |
| `wl_refine(view)` | Ternary 1-WL color refinement | O(rounds × (n + E)) |
| `TritHypergraph::add_hyperedge` / `incident` / `verdict` | Hyperedges, incidence queries, hyperedge council | add edge O(members); incidence O(hyperedges) |
| `TreeDecomposition::validate` | Node coverage / edge coverage / running intersection | O(n + E + Σbags) |
| `TreeDecomposition::bag_verdict` | In-bag ternary council | O(bag size) |
| `tri_pagerank(view, seeds, d, iters, tol)` | Three-channel random walk / PageRank | O(rounds × (n + E)) |
| `wl_subtree_kernel(a, b, rounds)` | WL subtree kernel (joint color numbering) | O(rounds × (n + E)) |
| `path_kernel(a, b, max_len)` | Labeled directed path kernel | number of paths (`max_len ≤ 4`) |
| `normalized(k, kaa, kbb)` | Normalize kernel to `[0,1]` | O(1) |
| `TransitionTable::identity` / `vote` / `fit_step` | 3×3 learnable transition table (hard vote + STE fitting) | 9 parameters |
| `TriMpnn::step` / `run` | One-layer/multi-round ternary message passing (in-edge vote + council) | O(rounds × (n + E)) |
| `TernaryClassifier::fit` / `predict` | End-to-end ternary node classification (soft train + hard inference) | O(samples × in-degree × rounds) |

## Ternary council (M0 rule)

- A support edge votes the neighbor node's state; an oppose edge votes its **negation**; a neutral edge abstains.
- A critical node casting an oppose vote ⇒ **strong veto**, directly `-1`.
- Otherwise majority: more `+` gives `+`, more `-` gives `-`, ties/all abstentions give `0`.

This rule is the "one layer" of TriMPNN later; M1 will replace it with a learnable ternary transition table.

## Example

```rust
use trit_core::value::Ternary;
use trit_graph::{TritGraph, council};

let mut g = TritGraph::new(3);
g.set_node(1, Ternary::True);
g.set_node(2, Ternary::False);
g.set_edge(0, 1, Some(Ternary::True));   // 支持边 → 投 +1
g.set_edge(0, 2, Some(Ternary::True));   // 支持边 → 投 -1
assert_eq!(council(&g, 0).outcome, Ternary::Unknown); // 平票悬置

assert!(g.is_dag());
let tree = g.dfs_tree(0);
assert_eq!(tree.roots().collect::<Vec<_>>(), vec![0]);
```

## Hypergraph (M0 container)

- Hyperedge has its own ternary state and critical bit; `verdict(id)` opens a council over **member nodes** (a critical node's oppose vote strongly vetoes).
- The hyperedge's own ternary state does not participate in this verdict — it is for later pooling/inter-hyperedge propagation.
- M0 does not provide hypergraph→graph expansion, nor dependency structure between hyperedges; those belong to Tri-HyperGNN.

## Tree decomposition (container + validation)

- Container only: bags are node bitsets, and bags form a tree; **no decomposition algorithm is implemented**.
- `validate(graph)` checks three things:
  1. Every node is in at least one bag;
  2. Every edge is covered together by some bag;
  3. Running intersection: all bags containing the same node are connected in the bag tree.
- `bag_verdict(i, graph)` opens a council using node states inside the bag (usable as input for later bag-level verdicts).

## End-to-end ternary classification (M0)

- Task: given a graph and initial node ternary states, predict the state of the **target node (fixed node 0)**.
- Model: one message-passing layer + ternary head; training uses soft relaxation (`tanh(latent)` + one-hot/uniform neighbor states),
  inference uses hard three votes + council. Analytic gradients (`tanh → mean → 线性头 → softmax → CE`), not finite differences.
- Synthetic task measurement (300 samples, 300 rounds, lr=0.5): **final loss 0.368, accuracy 1.000**;
  the majority-vote baseline ignoring edge signs is only **0.357**. The learned table is close to the identity rule
  (support row ≈ `[+2.1, -0.2, -2.2]`, neutral row ≈ 0, oppose row ≈ `[-2.1, 0.1, 2.2]`).
- Gradients are cross-checked against finite differences (tolerance 1e-3).
- Still M0: single target node, single layer; graph-level pooling/multi-layer/edge features come later.

## TriMPNN (M0)

- The fixed-rule council is replaced by a **3×3 transition table**: `(边状态, 邻居节点状态) → 投票`.
- Forward uses hard three votes (abstain within dead zone `±0.5`); backward uses `trit_learn::Ste` to straight-through gradients to the 9 latent table entries.
- `fit_step` fits the table with `(边状态, 邻居状态, 目标票)` samples; `identity()` is the
  manual baseline "support copies / oppose negates / neutral abstains".
- `TriMpnn::step` collects **in-edge** messages into a council; nodes with no in-edges keep their original state.
- Still M0: no end-to-end training with whole-graph labels, no multi-head/multi-layer/edge features.

## Ternary graph kernels

- **WL subtree kernel**: the two graphs do WL refinement **jointly** (shared signature→color table), accumulating color-histogram dot products each round;
  edge states and node ternary states are both in the signature.
- **Path kernel**: enumerate labeled directed paths of length `0..=max_len` (node code + per-step edge code/endpoint code),
  count by signature and take the dot product; M0 goes only to 4 to avoid combinatorial explosion.
- After `normalized`, compare: isomorphic graphs = 1; differing edge signs/node states/structure < 1.
- Known limit: counts on two regular cycles (C3/C6) are proportional, so **both kernels normalize to 1** — they cannot distinguish them;
  this is a property of WL-type kernels, not a bug.

## Three-channel random walk / PageRank

- Each node carries three masses `(plus, minus, unknown)`; each out-edge splits the source node's mass equally.
- Edge state determines transport: `+` as-is, `-` swaps plus/minus, `0` **freezes** as unknown.
- Damping `d`: each round flows `(1-d)` back to the seed prior; total seed mass is conserved (measurable).
- Output `TriScore::state()`: unknown dominates or all three channels tie → pending; otherwise the majority channel.
- Semantics are **fixed rules** (not learned), with no edge weights; the learnable version is TriMPNN (later on the roadmap).

## Ternary 1-WL

Initial colors come from node ternary states; each round compresses `(当前颜色, 邻居的 (边状态, 颜色) 多重集)` into a new color,
stopping when the partition stabilizes. **Directed** version: look only at the current node's out-edges.

- Can distinguish: path vs star (5 colors vs 2 colors), differing edge signs (flipping one side of a diamond to oppose → 3 colors becomes 4).
- Cannot distinguish: regular graphs (C3 and C6 are both single-color) — a known 1-WL limit, not a bug.
- Color numbers are meaningful only within a single graph, not across graphs.

## Limitations (M2 still does not do)

- **No tree decomposition algorithm** (only validates a given bag tree); no hypergraph→graph expansion / inter-hyperedge message passing.
- Random walk uses fixed rules and has no edge weights; no learning of personalized vectors.
- TriMPNN only does one-layer propagation + table-level supervised fitting; end-to-end classification only reaches a **single target node**; graph-level pooling/multi-layer not done yet.
- Path kernel goes only to length 4; no higher-order kernels beyond subtree kernels (graphlet/Weisfeiler-Lehman O(1) variants).
- No weights, node features, or batching; dense graphs still use `n²` memory; CSR only has out-edges.
- The ternary council is a fixed rule table, not learnable; no STE/training.
- Topological order treats all existing edges as directed; ternary semantics do not participate in ordering.

## Tests

```bash
cargo test -p trit-graph     # 59 个：稠密/稀疏一致性、跨字边界、拓扑/环、DFS、议会、WL、超图、树分解、PageRank、图核、TriMPNN、端到端分类
```