# Design Decision Production Line: Review Decisions, Not Code

> Root cause: if every PR is a design question, the problem is not PR review but design decisions
> **having no front-loaded step, no codification, no ownership**. The PR becomes the scene of design debates,
> equivalent to bearing whole-system architecture governance through "reviewing code ticket by ticket" — it will inevitably collapse.

## I. Classify First: Real Design Questions vs Pseudo Design Questions

| Class | Essence | Handling |
|----|------|------|
| Repetitive design debates | Missing principle / contract / architecture test | Solve once, codify as a rule, judge automatically next time |
| Executing existing decisions | Design settled long ago; PR is only implementation | Fast lane, only check whether it deviates from the contract |
| Truly new decisions | Touches public interfaces / data model / security boundary / cross-team contracts / irreversible migration | The only class worth human design review — look at the decision itself, not line-by-line diff |

Code anchor: `design::classify` — mandatory PR template fields (is it a new decision? which ADR?)
If not filled and it touches a design boundary, **it does not enter code review; return it to the design queue**. PRs carry only already-decided implementations.

## II. Grade by Reversibility × Impact Scope

| Tier | Condition | Handling |
|----|------|------|
| `LocalReversible` | Locally reversible | Default principles + after-the-fact record, no upfront review |
| `LightReview` | Locally irreversible / cross-module | Lightweight design note, one owner looks, **time-limited default approval** |
| `FormalRfc` | Cross-team / security boundary / irreversible migration | Formal RFC, stakeholder review |

Key mechanism: **decision owner + SLA + time-limited default approval + objection escalation** (`DesignQueue`:
`approve` authority is non-delegable; SLA hits 0 → `DefaultApproved` or `Escalated`).
Otherwise design review becomes the new bottleneck.

## III. Case Law → Statute Law

Each time a repetitive debate is resolved, ask: can this conclusion become a rule checked automatically next time?
If yes → codify as a `Statute`: architecture principle / interface contract / architecture test / pattern examples and counterexamples.
`Statutes::arch_test` runs machine-checkable rules on the DAG (such as `MaxFanIn`).
**Design review volume falls as rules accumulate, instead of exploding linearly with PR count.**

## IV. What AI Can Do and Cannot Do

- Can: check whether a PR deviates from recorded ADRs/contracts; analyze dependency impact surface (`propagate`/`coupling`);
  generate ADR drafts and rollback hints; recognize "this is the same pattern as an earlier debate" (`vocab` isomorphism detection);
- Cannot replace: decision ownership (`approve` authority is non-delegable), cross-team tradeoffs,
  final call on irreversible migration.
- One line: AI **classifies, deduplicates, adds context** to design questions, compressing human attention onto genuinely new decisions.

## V. Starting Actions (Mapped to Implementation)

1. Define design-sensitive paths → `DesignArea`;
2. Mandatory PR template fields → `PrIntake` (new decision? linked ADR? impact surface? rollback plan?);
3. Sensitive PR without a linked decision → `classify` returns it to the design queue;
4. Queue grades by reversibility×impact scope, owner + SLA + default approval → `DesignQueue::tick`;
5. Each resolved repetitive debate → `Statutes::codify`, automatically blocked by `arch_test`;
6. Massive ordinary PRs → fast lane + sampled audit (ticket-by-ticket manual review does not scale).

One line: if every PR is a design question, what you lack is not stronger review but a layer of
**design decision production line**. Strip design out of PRs, and PRs become PRs again;
codify repetitive decisions into rules, and design review volume comes down.