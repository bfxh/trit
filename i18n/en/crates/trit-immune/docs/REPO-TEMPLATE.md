# Repository Anti-Clutter Template (Formatting and Philosophy Discipline)

> Root cause definition: a repository's "clutter" is not boxes stacked messily, but —
> ①**word-swap duplication**: the same design re-released under a new word (common disease of papers, libraries, projects);
> ②**philosophy contamination**: features outside the positioning stuffed in, philosophies fighting each other;
> ③**formatting disorder**: no subheadings, no tables, no sources, readers cannot recompute.
> This template + concept ledger (`src/vocab.rs`) address these.

## I. Directory Skeleton (One Repo One Domain; Open a New Repo Beyond the Boundary)

```text
<repo>/
├── spec/        # decisions and ledgers: ROADMAP (vision ledger), ROUNDLOG (per-round evidence)
├── docs/        # external explanation (for readers, formatting preferred)
├── src|crates/  # code (one file one responsibility; > 2000 lines must split)
├── tests/       # behavioral cross-checks (at least one test per public promise)
├── examples/    # recomputable examples
└── scripts/     # one-off scripts (not in main logic, deletable after use)
```

- For a new directory/new top-level file first ask: **does this belong to this repo's one-sentence positioning?** Not belonging = contamination, open a new repo.
- Temporary experiments do not enter the repo: either promote (with tests, docs) or delete.

## II. Document Formatting Spec (Good Formatting, Readers Can Recompute)

1. Each: **title → one-sentence positioning → sectioned body (each section has a subheading) → conclusion**;
2. Tables over long paragraphs; assertions must carry sources (test name / paper / measured numbers);
3. Code examples must be recomputable (commands complete, numbers from test output);
4. **No undefined new words**: coinings first go through the concept ledger (see below); existing concepts must not get synonyms —
   fold aliases into canonical names, do not create new words;
5. Chinese-facing (consistent with ADV language-ledger conclusion), give original term on first appearance.

## III. Philosophy Discipline

- **One repo one-sentence positioning**; features outside positioning = philosophy contamination, reject or open a new repo;
- Three questions for library selection (borrowed from ADV): philosophy fit > version frontier > token saving;
- PR discipline (borrowed from ADV): one PR one feature, problems found during the process open a separate PR citing the source, no hitchhiking;
- **Operator libraries belong to trit** (bfxh/trit's domain: ternary dot product/propagation and other numeric and logic operators) — the kernel only consumes
  operators, does not hoard its own operator library; platform operators similarly hang under their own domains.

## IV. Ledger Process (Four Steps for a New Design)

1. Check ledger: run `Vocabulary::explain` on every known alias of the concept — hit = **add alias, do not create a new word**;
2. Register → `Duplicate` (attribute isomorphic) = **new word same design, reject**, cite the source;
3. Register → `Overlap` (partial overlap) = suspend, human adjudication citing the source;
4. Register → `Accepted` = enter ledger, canonical name + aliases + design attributes written all at once (entries with empty attributes
   do not participate in isomorphism judgment).

## V. Minimal Checklist (Go Through Before Commit)

- [ ] Does the one-sentence positioning still hold?
- [ ] Have new words been checked against the ledger? (word swap = contamination)
- [ ] Do assertions have sources? (test/paper/measured numbers)
- [ ] Formatting: subheadings, tables, recomputable examples?
- [ ] Are build artifacts out of the repo? (outside `harvest` whitelist should not be hand-stuffed either)
- [ ] No hitchhiking features outside positioning?