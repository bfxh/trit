# Goal: From Accumulation to Convergence

## Root Cause (The Fate of Binary Systems)

| Disease | Mechanism |
|----|------|
| Concept ledger keeps growing | In a binary system every new word can "pass"; synonyms each get their own new word, nobody merges |
| More and more PRs | One finding one PR, fixing symptoms not root causes, only intake no output |
| Agents fix forever | No definition of done — one fixed, another pops up, open-ended loop |

Semi-automatic batching saves effort but does not work: **letting things through without evidence is an entry point for contamination**.

## Three Structural Prescriptions of Ternary

### 1. 0-State Residency (Fixing Turns from Loop into Queue)

Undecided things **freeze at 0**, without forcing agents to fix them. `suspects()` is a finite queue with human discretion,
always bottomed out. Agent labor changes from "infinite fix loop" to "consuming a finite queue".

### 2. Like-Term Folding (Ledger Volume Determined by Design Space, Not Workload)

- Concept ledger: **size upper bound = number of distinct designs**; aliases only raise folding rate, not volume
  (`vocab::absorption` measures); changing words not design → isomorphism detection rejects and cites the source;
- Log: stamp is identity, clone prefix dedupe; conflicts LWW merge and both histories stay (convergence not by deletion);
- Isolated subtrees: unreleased content excluded at export — contamination does not reach downstream.

### 3. Bounded Labor (Agent Loops Provably Terminate)

`Decision::Hold` must carry a **machine-executable action** (`Action`): `RunLayer(n)` /
`AddBaseline(b)` / `HumanReview` / `EnableAutoMerge`. Each action advances monotonic state by one step:

- `RunLayer(i)`: `layers[i]` from 0 → ±1, each layer changes at most once;
- `AddBaseline(b)`: baseline set ⊆ the fixed set required by policy;
- `HumanReview`: isolated count is finite, review either releases or confirms (confirm = terminal Block);
- `EnableAutoMerge`: one-time switch.

⇒ Agent loop iterations ≤ layers + baselines + isolated + 1, **termination with proof**
(test `agent_loop_terminates_within_bound` simulates the whole loop and asserts the step bound).

## Quality Stance

- Code quality: layered CI always running, any layer -1 blocks, all +1 and baselines complete before release;
- Design quality: mechanical criteria enforced by the system (`coupling` fan-in threshold → `design_smells` design-layer 0-state candidates,
  formatting and naming constrained by templates and ledgers) — **reduce noise until humans can see design**;
- Aesthetics not auto-judged: that is human 0-state sovereignty; the system's job is to make decisions needing human eyes few and accurate.

## Metrics (Only Allowed to Improve in One Direction)

| Metric | Meaning | Target |
|------|------|------|
| `ImmuneDag::convergence().ratio` | hardened / total — distance to the "all +1 fixed point" | monotonically approach 1.0; regressions must be explainable |
| `Vocabulary::absorption().ratio` | aliases / (concepts + aliases) — rate of words folding into concepts | higher is better; new words must bring new attributes |
| Agent loop steps | Hold count per PR decision | ≤ layers + baselines + isolated + 1 |