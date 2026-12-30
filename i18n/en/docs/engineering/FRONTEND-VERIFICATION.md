# Browser Frontend Verification (playground / trit-wasm)

> Bottom line first: frontend verification is hard not because assertions are hard to write, but because **there are many layers, waits are flaky, oracles are fake, and shared state is dirty**.
> This repo's solution splits frontend verification into four layers — pure Rust API, real-browser WASM differential (including 600 fixed-seed fuzz cases),
> real DOM scenarios, and a reverse mutation gate — plus a multi-browser matrix, all run by a single `node playground/verify/cli.mjs`, with zero npm dependencies.

## 1. Why it was hard to use before

`playground/` is a static page plus the browser surface of the `trit-wasm` artifact. Previously there were only host unit tests,
`wasm32` only ran `cargo build`, and nothing had run in a real browser:

- Page, JS glue, WASM exports, DOM copy, error messages, and async loading states had no end-to-end coverage;
- Fixed `sleep` waits for async work jitter on slow machines and waste time on fast machines;
- Recomputing expected values in the browser is "examining yourself", so a wrong core semantics would be wrong on both sides;
- Page state cross-talk (mode-switch defaults, leftover previous results) is hard to spot by eye;
- No reverse validation: all-green tests do not prove the tests can find a broken frontend.

## 2. How the papers and techniques land in this repo

| Source | Key takeaway | Landing in `playground/verify/` |
|---|---|---|
| Watt, *Mechanising and Verifying the WebAssembly Specification*, CPP 2018. <https://doi.org/10.1145/3167082> | The Wasm core has mechanised semantics, a type soundness proof, and an executable interpreter; but the proof boundary is not the browser host. | Do not rebuild semantics proofs in the frontend; at the browser boundary, diff "the same pure Rust API + the real WASM artifact", proving the host/glue/artifact have not drifted. |
| Zhou et al., *WADIFF: A Differential Testing Framework for WebAssembly Runtimes*, ASE 2023. <https://doi.org/10.1109/ASE56229.2023.00188> | Feeding the same cases to multiple Wasm runtimes and comparing results found 417 inconsistent instructions and 21 bugs across 7 runtimes. | `oracle.mjs` runs `trit_wasm::api` / `api_belnap` on the native target; `driver.apiBatch` runs the same 111 corpus cases and 600 fixed-seed fuzz cases in the browser, comparing JSON and error copy case by case. |
| O'Connor & Wickström, *Quickstrom: property-based acceptance testing with LTL specifications*, PLDI 2022. <https://doi.org/10.1145/3519939.3523728> (preprint <https://arxiv.org/abs/2203.11532>) | Start from user-visible behaviour and acceptance-test with randomly generated interactions and temporal properties; found bugs in nearly half of TodoMVC implementations. | `property.mjs` uses 3 fixed seeds to generate 9-step random interactions each (eval/truth table/equivalent/ATPG/mode switch/Ctrl+Enter, including valid and invalid input); `checkInvariants` checks LTL-style invariants for mode/tab/disabled state/status and meta/result shapes, errors keeping old results, etc.; on failure `shrink.mjs` uses ddmin to shrink to a minimal action counterexample. |
| Ravi et al., *SPINACH: Inferring Properties of Web Applications for Property-Based Testing*, SpecOps 2026. <https://doi.org/10.1145/3842652.3843198> | The bottleneck of property-based testing is often "where do properties come from"; SPINACH uses spec inference + Bombadil and plans mutation testing to evaluate property quality. | The single-page app interaction surface is small, so use in-code property assertions first and check property quality with 59 single-point mutations and 2 oracle tampering controls (one each for the preset corpus / fuzz corpus); no LLM inference dependency is introduced. |
| Liu et al., *WEFix: Intelligent Automatic Generation of Explicit Waits for Efficient Web End-to-End Flaky Tests*, WWW 2024. <https://doi.org/10.1145/3589334.3645628> | The common root cause of flaky UI tests is nondeterministic execution order between test code and the frontend under test; fixed waits can cost up to 36×, while explicit waits reduce overhead from 3.7× to 1.25× and fix 98% of flaky cases. | `driver.mjs` has no business fixed sleeps; all synchronisation uses `waitFor(条件)` watching DOM state (the page marks the operation-complete sequence with `body[data-seq]`); the page re-navigates each time, `Network.setCacheDisabled` disables cache; each round records failed requests and uncaught exceptions. |
| wasm-bindgen-test guide <https://wasm-bindgen.github.io/wasm-bindgen/wasm-bindgen-test/index.html> | `#[wasm_bindgen_test]` is suitable for testing Rust exported functions in a browser/Node. | It cannot test DOM events, keyboard shortcuts, copy, and load-failure states; so this repo drives real Edge/Chrome via zero-dependency Node 22 + Chrome DevTools Protocol (<https://chromedevtools.github.io/devtools-protocol/>), while keeping host unit tests. |
| W3C, *Web Content Accessibility Guidelines (WCAG) 2.2*, 1.4.3 Contrast (Minimum) / 1.4.11 Non-text Contrast. <https://www.w3.org/TR/WCAG22/> | Normal text contrast at least 4.5:1 (large text 3:1), non-text visual information such as focus indicators at least 3:1; contrast depends on final rendered colours and alpha compositing, not just DOM attributes. | `visual.mjs` composites effective foreground colour (including alpha and ancestor opacity) and effective background colour in the browser, audits all visible text and `#result::before` generated content in the ready/error/Belnap states, and checks 11 focus-outline colour contrasts in real Tab order; uses CDP screenshots + zero-dependency PNG decoding to verify desktop/mobile pixels are non-empty and the success→error state-area pixel difference. |

## 3. Four-layer structure + browser matrix

1. **Pure Rust API (L0)**: `crates/trit-wasm/src/api.rs` owns three-valued eval/truth table/equivalent/ATPG,
   `api_belnap.rs` owns four-valued eval/truth table/equivalent, and both share argument parsing in `js_args.rs`;
   `exports.rs`'s `#[wasm_bindgen]` is only a thin wrapper, `lib.rs` only declares modules and re-exports,
   and `examples/frontend_oracle.rs` reuses the same API directly.
   The native oracle and browser WASM therefore align word for word even on error strings, with no second implementation.
2. **Browser WASM differential (L1)**: `corpus.mjs` has 111 cases (67 hand-written boundaries + 44 fixed-seed generated),
   covering three-semantics eval/truth table/equivalent, Belnap eval/truth table/equivalent (including counterexamples and variable limits), ATPG, JSON shapes, error paths, and variable-count limits;
   the browser makes one batch call through the real WASM glue (`playground/pkg/` artifact `trit_wasm.js`), matching the native oracle case by case.
   `fuzz.mjs` additionally uses fixed seeds `0x5eedf001` / `0x5eedf002` to generate 600 fuzz cases (default `--fuzz 600`,
   `--fuzz 0` disables), covering seven operations `evalExpr` / `truthTable` / `equivalent` / `belnapEval` / `belnapTable` /
   `belnapEquiv` / `atpg`, of which 77 deliberately inject bad syntax, bad assignments, bad semantics, over-limit variable counts, or bad netlists;
   the `api-fuzz` scenario compares success output or error copy case by case with the native oracle, and first uses 35 corpus cases to self-check the generator's determinism,
   seed sensitivity, operation/three-semantics coverage, and valid/malformed mix.
3. **Real DOM scenarios (L2)**: `suites.mjs` drives the page with real CDP mouse/keyboard events (not direct DOM edits):
   load-ready, three-semantics eval, truth table, equivalence/counterexample, Ctrl+Enter, ternary↔Belnap switch and state restore,
   Belnap equivalence/counterexample, netlist ATPG (coverage/vector rendering, semantics switching, invalid netlists and the 11-input limit),
   invalid-input error messages without polluting old results, refresh reset, zero off-site requests, zero uncaught exceptions.
   There are also sixteen specialised scenarios:
   - `random-sequence`: 3 fixed seeds (`0x5eed0010` / `0x5eed0021` / `0x5eed002d`) each generate 9 steps of
     real interaction; every step checks tab/mode consistency, Belnap disabling the semantics dropdown, all four buttons enabled, status styles and
     meta/result shapes, errors keeping old results, and fields restoring mode defaults after a switch (random switching always switches to the other mode;
     current-tab reselect idempotence is covered by `tab-activation-semantics`); on failure, ddmin automatically shrinks to a minimal counterexample;
   - `accessibility-keyboard`: audits `lang`/`main`/`h1`/`h2`/label/button names and `type=button`/tab
     `aria-controls`/`role=tabpanel`/`status` live region, checks `:focus-visible` visible outlines in the real Tab order of 11 interactive controls
     (unselected tabs are not in the Tab sequence under roving tabindex), and activates the current tab with Enter,
     checking focus retention, selected tab `tabindex=0`, unselected tab `tabindex=-1`, and panel `aria-labelledby`;
   - `accessibility-tree`: reads the real browser accessibility tree via CDP `Accessibility.getFullAXTree` (not a DOM
     attribute self-check), validating RootWebArea, main/tablist/tabpanel, h1/h2 levels and names, unique accessible names among
     4 buttons/4 text boxes/2 dropdowns of the same role, tab selected/controls, status (live=polite) text, and verifying live-region text updates after syntax errors
     and tabpanel name, tab selected, and dropdown disabled state after switching to Belnap;
   - `keyboard-workflow`: uses only real CDP keyboard events (Tab/Shift, arrow keys, Home/End, Space, Enter, Ctrl+A,
     `Input.insertText`, Ctrl+Enter), without mouse clicks or directly filling values. Verifies the WAI-ARIA tabs keyboard pattern:
     ArrowRight/ArrowLeft/Home/End auto-activate and move focus, wrap at ends, roving tabindex (selected 0/unselected -1),
     `aria-selected`/`aria-labelledby`/disabled dropdown sync; verifies a pure-keyboard end-to-end flow: Tab skips unselected tabs into the form,
     Ctrl+A replaces the expression and assignment, ArrowDown switches to Łukasiewicz, Space activates eval to get `a => b = 1`, Enter
     activates the 9-row truth table, Space activates equivalence checking, Ctrl+Enter triggers a parse error while focus stays in the expression input, and after fixing it eval recovers;
   - `responsive-layout`: uses CDP `Emulation.setDeviceMetricsOverride` at 6 viewports
     (1280×900, 768×900, 561×900, 560×900, 375×812, 320×640, including both sides of the 560px breakpoint) to check no horizontal scroll,
     all 12 visible interactive controls are in the viewport, control content is not clipped, no two control rectangles overlap, and `.row` stays
     2 columns above 560px and collapses to 1 column at ≤560px with the 6 form controls filling the single-column content width;
   - `visual-and-contrast`: audits effective foreground/background contrast by the WCAG relative-luminance formula, covering the ready, error, and Belnap states
     each with 24 visible text items and 1 empty-result generated content `#result::before` (before the fix `#5d6673` was only 3.13:1, after the fix `#7b8796`
     is 4.97:1, meeting 4.5:1 for normal text); checks 11 focus outlines in real Tab order (2px solid, accent colour 10:1 against page background ≥ 3:1);
     checks selected vs unselected tab background/text colours are distinguishable, success and error state colours differ, and the disabled ternary-semantics dropdown under Belnap
     is 0.7 opacity + `not-allowed` cursor while the netlist-semantics dropdown keeps the enabled style; uses `Page.captureScreenshot` to capture
     1280×900 and 375×812 full pages and the `.out-head` status area, decodes PNG with zero dependencies to verify non-blank (desktop 489 quantised colours,
     bright-pixel ratio 0.009; mobile 413, 0.0287) and the success→error status-area crop has 1473 changed pixels (max channel diff 221);
   - `slow-wasm-load`: the local server holds the `.wasm` response behind an explicit gate (`holdWasm` + `wasmRequested` / `releaseWasm`,
     no fixed sleep); during the loading window it checks `body[data-wasm="loading"]`, status shows "Loading WASM…" without
     ok/bad styling, all four run buttons disabled, result area empty; presses real Ctrl+Enter and waits two rAF to confirm `data-seq` does not advance,
     status is not rewritten, no result is written, and no uncaught exception leaks; while loading, switches with the real mouse to the Belnap tab and edits `exprA` to `a | b`,
     still keeping loading state and disabled buttons; once the response is released, navigation completes, ready is entered, all buttons enabled, and the first auto-eval keeps the Belnap mode switched to during loading and the edited expression (result `a | b = T`, meta=`belnap`);
   - `wasm-load-failure`: injects a `.wasm` 404 through the local server, verifying the page enters `body[data-wasm="error"]`,
     status shows "WASM load failed: …", all four run buttons stay disabled, and no uncaught exception leaks;
   - `glue-load-failure`: injects a `pkg/trit_wasm.js` 404 through the local server, verifying the page enters `body[data-wasm="error"]`,
     status shows "JS glue load failed: …", all four run buttons stay disabled, no uncaught exception leaks, and confirms no `.wasm` binary is requested after the failure;
   - `text-spacing-reflow`: per WCAG 1.4.12 injects `* { line-height: 1.5 !important; letter-spacing: 0.12em !important;
     word-spacing: 0.16em !important; } p { margin-bottom: 2em !important; }`, first asserts computed letter-spacing/line-height/word-spacing/
     paragraph spacing take effect, then audits five states: 320×640 ready, 320 ATPG long status bar, 320 long error copy, 1280 long error copy, 375 Belnap:
     page and body have no horizontal scroll, all 12 visible controls are in the viewport and non-overlapping, no text is clipped by its own or ancestor
     `overflow:hidden/clip`, `#status`/`#meta` do not overlap and both stay inside `.out-head`; on its first run this scenario caught a real defect where
     320px long error copy overflowed horizontally to 341px; the page fix adds `gap: 4px 12px` to `.out-head` and `min-width: 0; overflow-wrap: anywhere` to
     `#status, #meta`;
   - `untrusted-content`: writes HTML/script payloads into the `assign` or netlist input, verifying error copy is rendered as plain text only:
     the raw text appears in `textContent`, `innerHTML` contains escaped entities, status/result have no child elements, old results are kept, main has no
     `img/svg/script/iframe/object/embed`, `window.__xss` is unset, and there are no uncaught exceptions; covers img-tag, script-tag, and
     HTML-entity double-escape payload classes, then fills a valid assignment to confirm eval recovers;
   - `ime-composition-guard`: uses CDP `Input.imeSetComposition` on the four inputs `exprA`, `exprB`, `assign`, `netlist`
     to create a real IME composition state (listening to `compositionstart`/`compositionupdate`/`compositionend` and capture-phase keydown);
     during composition it presses real Ctrl+Enter and waits two rAF, asserting `data-seq`/status/meta/result are unchanged,
     keydown carries real `isComposing=true`, focus and intermediate composition text are neither committed nor cleared, and composition does not end early; cancelling composition restores the original value,
     then it verifies Ctrl+Enter after composition end evaluates `a | b = 1` normally and advances `data-seq` only once. On its first run this scenario caught a real defect:
     before the fix, Ctrl+Enter during composition immediately evaluated the intermediate text `a | b`, pushing `data-seq` from 1 to 2 and overwriting the old result;
     the page fix makes the global keydown return immediately when `event.isComposing || event.keyCode === 229`;
   - `print-media-readability`: uses CDP `Emulation.setEmulatedMedia({media:"print"})` to switch to real print media and checks at the
     794×1123 (A4 96dpi) viewport: print media matches and screen does not; body/output area/inputs/buttons are white background with dark text,
     selected and unselected tabs are distinguishable; `pageVisualAudit` audits that all visible text contrast in ready and error states is ≥ 4.5;
     the `Page.captureScreenshot` print screenshot has mean luminance 0.9771, bright-pixel ratio 0.9797, luminance stddev 0.1364, 423 colours;
     `Page.printToPDF({printBackground:false})` produces a valid 91328-byte PDF; long error copy has no horizontal scroll at A4 width,
     and a 247-character long result wraps inside `#result` (scrollWidth=clientWidth=792); the scenario finally resets media and viewport and asserts the screen dark theme is restored.
     Before the fix, the dark theme stayed light-text-on-dark in print, so printing on white became light text on white and unreadable; added an `@media print` white-background dark-text theme,
     selected-tab/input/button overrides, and `pre` wrapping rules;
   - `forced-colors-readability`: uses CDP `Emulation.setEmulatedMedia({features:[{name:"forced-colors",value:"active"}]})`
     to enter real forced-colors (Windows high contrast) media; first, while the `.wasm` load gate is paused, it checks the four disabled run buttons have
     `opacity=1` and `border-style=dashed` (removing opacity dimming, adding a non-colour disabled cue); after release it enters ready:
     asserts body contrast 21:1, selected/unselected tabs both CanvasText/Canvas 21:1, inputs/buttons ≥4.5:1,
     and the selected tab also has bold `700`, a ≥2px solid border, and underline as non-colour cues; `pageVisualAudit` audits all visible text across ready/error states
     with minimum 13.99:1; after focusing the selected tab with real Tab, the focus outline is 2px solid Highlight, 15.13:1 against page background, with a rendered pixel diff of
     447 pixels (4.95% of the tab area); after switching tabs the tab-area screenshot diff is 1497 pixels (16.58%, max channel diff 255), showing the selected state moved clearly; the error state is
     bold 700 + underline non-colour cues; finally it clears media emulation and asserts the screen dark theme is restored. Before the fix, in forced-colors mode the selected tab
     relied only on border colour difference (tab strip diff only 280 pixels, 0.86%); now an `@media (forced-colors: active)` system-colour theme and
     non-colour state cues are added;
   - `accessible-error-fields`: verifies field-level error semantics (`aria-invalid`/`aria-describedby`) in the real DOM and the CDP accessibility tree.
     Initially all four fields have no error attributes, AX `textbox` all `invalid=false` and no description; assignment syntax/value errors mark only
     `#assign` with `description` equal to the error status copy, and old results remain; expression A parse errors mark only `#exprA`;
     equivalence left/right parse errors mark only `#exprA`/`#exprB` respectively; ATPG unknown gate and 11-input over-limit mark only `#netlist`;
     after each successful fix-and-rerun or switch to Belnap, all four field attributes and AX `invalid=false`/empty description recover;
   - `tab-activation-semantics`: verifies two tab activation semantics. Re-selecting the currently selected tab (real mouse click, Enter, Space)
     stays idempotent: keeps expressions/assignment/semantics/netlist draft, status, meta, result, `data-seq`, and tab attributes unchanged; in the error state re-selection still keeps
     parse-error copy, `#exprA`'s `aria-invalid`/`aria-describedby`, and old results; a real mode switch (clicking Belnap,
     ArrowLeft back to ternary) resets that mode's default fields, clears old meta and results, writes the status "Switched to four-valued Belnap mode"/
     "Switched to three-valued mode", clears field error markers, and does not advance `data-seq`; after switching back, re-selection still keeps the new draft;
   - `result-live-region`: verifies the result area as a named live region tied to semantic context in the real DOM and the CDP accessibility tree.
     From initial ready it asserts `#result` has `role=region`, `aria-label=求值结果`, `aria-live=polite`,
     `aria-atomic=true`, `aria-describedby=meta`, and AX `region` has `live=polite`/`atomic=true` with
     `description` equal to `#meta` (`kleene`); after evaluating `a & b = 1` and the truth table (9 rows), AX region text contains the full result and
     `description` follows `#meta` (`kleene`/"9 rows"); after a parse error, old result/meta are kept, AX region remains an atomic polite
     live region with `description=9 行`, while the `status` live region stays `live=polite` and updates to parse-failure copy; switching to Belnap
     clears results and the region text becomes empty with empty `description`; after Belnap eval `a & b = F`, `description=belnap`;
   - `performance-budget`: checks `window.__tritReadyMs` and 7 WASM operation timings (eval, 6-variable ternary/four-valued
     truth tables, equivalence, Belnap equivalence, ATPG) against generous regression budgets as upper bounds, and writes them into the report `metrics`.
   Each scenario navigates fresh once and never reuses a dirty page.
4. **Reverse proof / mutation gate (L3)**: `mutants.mjs` first runs the original site as a positive control, then injects 59 single-point defects one by one
   (default semantics, table values, equivalence branches, swallowed errors, Belnap defaults, Belnap equivalence mistakenly using ternary/mislabeling, shortcuts,
   WASM failure copy, glue failure copy, button disabling, ATPG semantics/results, mode markers, exprB mode default, keyboard focus outline,
   main content `aria-hidden`, narrow-screen media query failure, low-contrast empty-result placeholder, low-contrast error status text,
   low-contrast focus ring, disabled dropdown pretending to be enabled, full-screen same-background overlay erasing rendered pixels, tab ArrowRight failure,
   tab Home failure, tab not updating roving tabindex, moving keyboard focus on error, initial state falsely reporting ready while loading,
   Ctrl+Enter ungated before ready, declaring ready early before WASM returns, fixed-height status bar clipping wrapped text,
   status copy forced no-wrap truncation, status copy switched to `innerHTML` injection, exception message switched to direct `innerHTML` output,
   Ctrl+Enter unguarded during IME composition, composition guard only intercepting `Process` keys, composition guard only applying to `exprA`,
   print theme rule failure, print result not wrapping, print button dark background, print selected tab insufficient contrast,
   forced-colors selected tab degrading to the same system colour as unselected, forced-colors selected tab distinguished by colour only, forced-colors focus outline disappearing,
   forced-colors disabled buttons still dimmed by opacity, error field not setting `aria-invalid`, error field not linked to `aria-describedby`,
   assignment error marked on expression A, old `aria-invalid` not cleared before a successful rerun, re-selecting current tab resetting user draft,
   re-selecting current tab still clearing field error markers, old results lingering after mode switch, old meta lingering after mode switch,
   result area missing `aria-live`, result live region turned off (`aria-live=off`), result area missing `aria-atomic`,
   result area no longer linked to meta, result area losing its accessible name, result area no longer the region role),
   requiring every mutation to be killed by a **designated check**;
   among them the exprB default mutation is caught only after random interaction shrinks to a 1-step counterexample, `aria-hidden-main` is caught only by the accessibility-tree check
   (DOM focus/label audits are still green), and `mobile-row-no-stack` is caught only by the responsive-layout scenario; when 5 visual mutations run in isolation,
   each is likewise caught only by the `visual-and-contrast` scenario (the first four do not change DOM/AX/geometry, and the overlay mutation only changes rendered pixels while
   computed-style audits stay green); when 4 keyboard mutations run in isolation, each can likewise only be caught by the `keyboard-workflow` scenario; 3 slow-load mutations
   run in isolation are each caught only by `slow-wasm-load`; the glue-failure-copy mutation `glue-failure-status-ready`
   run in isolation is caught only by `glue-load-failure`; 2 status-bar clipping mutations run in isolation are each caught only by
   `text-spacing-reflow`; 2 `innerHTML` injection mutations run in isolation are each caught only by `untrusted-content`;
   3 IME mutations run in isolation are each caught only by `ime-composition-guard`; 4 print mutations run in isolation are each caught only by
   `print-media-readability`; 4 forced-colors mutations run in isolation are each caught only by `forced-colors-readability`;
   4 field-error-semantics mutations run in isolation are each caught only by `accessible-error-fields`;
   4 tab-activation mutations run in isolation are each caught only by `tab-activation-semantics`;
   6 result-live-region mutations run in isolation are each caught only by `result-live-region`;
   then one original-corpus oracle result and one fuzz-corpus oracle result are tampered with respectively, requiring the API differential and FUZZ differential to each report an error;
   finally the original site is restored and rerun, requiring a return to all green.
   `glue-load-failure`, `wasm-load-failure`, and `slow-wasm-load` cover the three load-path segments: glue 404 verifies
   "JS glue load failed: …" error state and no further `.wasm` request, `.wasm` 404 verifies "WASM load failed: …" error state,
   both require entering `body[data-wasm="error"]`, buttons disabled, and no uncaught exceptions; slow-load pauses the response to verify loading state and pre-ready interaction gating.
5. **Multi-browser matrix**: `discoverBrowsers` enumerates all local Edge/Chrome executables (deduplicated by family, chromium used only as a fallback when no
   Edge/Chrome exists; `--browser` can be passed repeatedly to specify multiple executables), and each browser runs the full core suite;
   auto-discovered browsers that fail to launch are recorded in `skippedBrowsers` and skipped, while an explicitly specified browser that fails to launch is an immediate error;
   Linux headless verification uniformly passes `--no-sandbox` (with a temporary profile), avoiding CI image SUID sandbox helper
   permission restrictions blocking Edge/Chromium startup;
   the mutation gate runs on the primary browser (the first browser that launches successfully); the report records each `browsers[]` product/UA/round/metrics,
   and aggregates each round into `runs[]`.

## 4. Verifiability changes to the frontend itself

- Explicit `body` state: `data-wasm=loading|ready|error`, `data-mode=ternary|belnap`, `data-seq` (operation-complete sequence, for explicit waits);
- All four run buttons start `disabled` and are enabled only after WASM is ready; load failure keeps them disabled; all buttons have `type="button"`;
- Initially `#status` shows "Loading WASM…" rather than "Ready"; `guard` uses the `wasmReady` gate, so before WASM is ready
  Ctrl+Enter and other entries return immediately (no export call, no `data-seq` advance, no status rewrite), and the ready flag is set only after `await init()` succeeds;
- The global Ctrl+Enter shortcut returns immediately when `event.isComposing || event.keyCode === 229`, neither intercepting nor evaluating,
  avoiding accidentally evaluating intermediate text during IME composition (covering both modern `isComposing` and legacy `keyCode=229` paths);
- Added `@media print` theme: switches to white background with dark text in print media (overriding body/output area/inputs/buttons/primary button/selected tab/
  status colours/empty-result placeholder); `pre` uses `white-space: pre-wrap; overflow-wrap: anywhere` to wrap within paper width;
- Added `@media (forced-colors: active)` high-contrast theme: everything switches to Canvas/CanvasText/Highlight/HighlightText/
  ButtonFace/ButtonText/Field/FieldText/LinkText/GrayText system colours; selected tab Canvas background + CanvasText text +
  bold 700 + 2px solid border + underline; focus outline 2px solid Highlight; disabled buttons/inputs use GrayText + dashed border + `opacity: 1`;
  success status weight 600, error status CanvasText + bold 700 + underline, avoiding conveying state by colour alone;
- Field-level error semantics: clear old field error markers before every operation, and on error set only the corresponding input's
  `aria-invalid="true"` and `aria-describedby="status"` according to the operation and error copy (assignment error→`#assign`, expression/truth-table parse error→`#exprA`,
  equivalence left/right→`#exprA`/`#exprB`, ATPG netlist error→`#netlist`); clear all markers on successful rerun or mode switch;
- Tab activation semantics: `setMode` returns immediately when re-activating the currently selected tab (mouse reselect or Enter/Space neither resets draft nor
  clears error state nor advances seq); a real mode switch resets that mode's default fields, clears old meta/results, and writes the mode-switch status;
  switching while loading only updates mode and fields, preserving loading state until WASM is ready;
- Tabs gained `aria-controls="mainGrid"`, the main panel `role="tabpanel"`, and `aria-labelledby` updated with mode;
- Tabs use WAI-ARIA tabs roving tabindex: `setMode` syncs selected tab `tabindex=0`, unselected tabs
  `tabindex=-1`; `.tabs` handles ArrowLeft/ArrowRight/Home/End with auto-activation, focus move, and wrap-around;
- The two semantics dropdown labels changed from the duplicate "Semantics" to "Ternary semantics"/"Netlist semantics", making the two combobox names unique in the accessibility tree;
- Narrow-screen media query (≤560px): reduces page horizontal padding, allows header/tabs to wrap, collapses `.row` from two columns to one,
  and lets `.actions` buttons flex, avoiding the assignment input being squeezed to 70px and clipping content at 320px narrow screens;
- Empty-result placeholder text colour changed from `#5d6673` to `#7b8796`, raising contrast on the panel background `#12161b` from 3.13:1 to 4.97:1;
- Disabled dropdowns explicitly set `opacity: .7` and `cursor: not-allowed`, ensuring consistent visual and cursor feedback for the disabled state across Chromium versions;
- `:focus-visible` unified to a 2px accent outline, removing the previous `outline: none` on inputs;
- After the initial auto-eval completes, records `window.__tritReadyMs` and `performance.mark("trit:ready")` for the performance budget to read;
- The glue module `./pkg/trit_wasm.js` switched to dynamic `import()` with a separate `try/catch`: a 404 or missing `init` export writes
  "JS glue load failed: …"; `init()` failure writes "WASM load failed: …" (previously a static import failure stayed on
  "Loading WASM…" forever, and an `init()` failure only produced an unhandled rejection + fake "Ready");
- `#status` has `role="status" aria-live="polite"`, and tests watch this status node directly; `#result` is upgraded to a named live-region landmark
  (`role="region" aria-label="求值结果" aria-live="polite" aria-atomic="true" aria-describedby="meta"`),
  so the whole result update enters the accessibility tree and its description links to the current semantics/row-count context; all status, meta, and result text
  is written via `textContent`, so HTML in input/error copy is rendered only as plain text and never injected into the DOM;
- `.out-head` allows wrapping with `gap: 4px 12px`, and `#status`/`#meta` use `min-width: 0; overflow-wrap: anywhere`
  and wrap on narrow screens, ensuring WCAG text-spacing enlargement causes no horizontal scroll or clipping at 320px;
- Inline empty favicon, avoiding an unrelated 404 interfering with the zero-failed-requests check;
- Four-valued panel wired to Belnap equivalence: `belnapEquiv` shares the `{ equivalent, variable_count, counterexample }`
  shape with ternary `equivalent`, with counterexamples giving a B4 assignment (such as `a=F，b=N`); variable limit 8 matches `trit belnap equiv`;
- Added netlist ATPG panel: default AND netlist, selectable three semantics, showing coverage, test vectors, and fault IDs;
  invalid netlists and the 11-input limit go through the unified error state without overwriting the previous result;
- `trit-wasm` split out `api_belnap.rs` to host the four-valued pure Rust API, `exports.rs` gathers `#[wasm_bindgen]` thin wrappers,
  and `lib.rs` keeps only module declarations and re-exports, avoiding a single file exceeding the module budget.

## 5. How to run

Prerequisites: Node ≥ 22 (with built-in `WebSocket` / `fetch`), `wasm-pack`, `wasm32-unknown-unknown` target,
and a local Edge or Chrome (by default all executables are auto-discovered; `TRIT_BROWSER` / repeatable `--browser` are also supported).

```bash
# 一行：构建 WASM + 跑完整套件 + 反向变异门（自动浏览器矩阵）
node playground/verify/cli.mjs --build --repeat 2 --mutation

# 已经构建过 playground/pkg 时
node playground/verify/cli.mjs --repeat 2 --mutation --report frontend-report.json

# 指定模糊规模（默认 600；0 关闭）
node playground/verify/cli.mjs --repeat 2 --fuzz 600 --mutation

# 指定单个浏览器或显式传入多个组成矩阵
node playground/verify/cli.mjs --browser /path/to/chrome --repeat 2
node playground/verify/cli.mjs --browser /path/to/edge --browser /path/to/chrome

# 验证别的站点目录（CI / 变异调试）
node playground/verify/cli.mjs --site playground

# 临时 profile / 变异目录默认在仓库内 .frontend-verify-tmp/，也可显式指定
node playground/verify/cli.mjs --work-dir ../frontend-tmp
```

Exit codes: `0` pass, `1` verification failure, `2` usage/environment error. CI builds and runs `--repeat 2 --mutation` in the wasm job of `.github/workflows/ci.yml`.

On Windows, if the rustup toolchain lacks `rust-lld`, complete the toolchain first; temporarily you can also point the environment variable
`CARGO_TARGET_WASM32_UNKNOWN_UNKNOWN_LINKER` at an available `rust-lld.exe` before running `--build`.

## 6. Current evidence and boundaries

Local measurement (2026-12-21, Edge 159 headless + Windows; 1 browser auto-discovered locally):

- Differential corpus 111 cases + fixed-seed fuzz 600 cases (2 seeds; 523 successes, 77 deliberately malformed inputs, all aligned with the native oracle;
  operation distribution: `evalExpr` 133, `truthTable` 85, `equivalent` 135, `belnapEval` 102, `belnapTable` 34,
  `belnapEquiv` 69, `atpg` 42); core suite 2767 checks × 2 rounds all green (29 scenarios, including 27-step random interaction,
  11 Tab-order items, 111 visible AX node audits, tab arrow/Home/End keys and pure-keyboard end-to-end workflow, slow-load gate and
  pre-ready interaction race, 6 responsive viewports, 5 WCAG text-spacing states, 3 untrusted-content payload classes, IME composition on 4 inputs,
  1 A4 print-media state and PDF output, 1 forced-colors high-contrast state, 1 field-level error semantics and AX description state,
  1 tab-activation idempotence and switch-clears-output state, 1 result named live region and AX context-link state, 1 JS glue 404 and
  1 WASM 404 error state, 3 visual audit states and 8 performance budgets);
- 59/59 single-point mutations all killed by expected checks; among them `exprb-mode-default` is caught by random interaction and automatically shrunk to
  a 1-step minimal counterexample, `aria-hidden-main` is caught by the accessibility-tree check, and `mobile-row-no-stack` is caught by the responsive-layout check;
  5 visual mutations (low-contrast placeholder, low-contrast error state, low-contrast focus ring, disabled dropdown pretending to be enabled, full-screen overlay erasing pixels)
  run in isolation are each caught only by the `visual-and-contrast` scenario; 4 keyboard mutations (ArrowRight failure, Home failure,
  roving tabindex not updating, moving focus on error) run in isolation are each caught only by the `keyboard-workflow` scenario; 3 slow-load mutations
  (initial state falsely reporting ready, pre-ready shortcut ungated, declaring ready early) run in isolation are each caught only by the `slow-wasm-load` scenario;
  `glue-failure-status-ready` run in isolation is caught only by the `glue-load-failure` scenario;
  2 status-bar clipping mutations (fixed-height clipping, forced no-wrap truncation) run in isolation are each caught only by the `text-spacing-reflow` scenario;
  2 `innerHTML` injection mutations (status copy direct output, error message direct output) run in isolation are each caught only by the `untrusted-content` scenario;
  3 IME mutations (no composition guard, intercepting only `Process` keys, only guarding `exprA`) run in isolation are each caught only by the `ime-composition-guard` scenario;
  4 print mutations (theme rule failure, result not wrapping, button dark background, selected tab keeping dark background) run in isolation are each caught only by
  the `print-media-readability` scenario; 4 forced-colors mutations (selected tab degrading to unselected, selected tab distinguished by colour only,
  focus outline disappearing, disabled buttons dimmed by opacity) run in isolation are each caught only by the `forced-colors-readability` scenario;
  4 field-error-semantics mutations (not setting `aria-invalid`, not setting `aria-describedby`, marking the wrong field for assignment errors, not clearing old markers before a successful rerun)
  run in isolation are each caught only by the `accessible-error-fields` scenario; 4 tab-activation mutations (re-selecting current tab resets draft,
  re-selecting current tab clears field error markers, old results linger after mode switch, old meta lingers after mode switch) run in isolation are each caught only by
  the `tab-activation-semantics` scenario; 6 result-live-region mutations (missing `aria-live`, `aria-live=off`,
  missing `aria-atomic`, not linked to meta, missing accessible name, role changed to group) run in isolation are each caught only by
  the `result-live-region` scenario;
  both controls — tampering the original-corpus oracle and tampering the fuzz-corpus oracle — are caught; restoring the original site makes 2767 checks green again;
- Forced-colors measurement (Edge 159 emulating Windows high-contrast default system colours): Canvas `#ffffff`/CanvasText `#000000`,
  LinkText `#00009f`, Highlight `#37006e`; body contrast 21:1, selected/unselected tabs 21:1,
  inputs/buttons 21:1, primary button 13.99:1; 25 visible text items in ready state minimum 13.99:1, error state minimum 13.99:1;
  selected tab bold 700 + 2px solid border + underline; 4 disabled buttons while loading `opacity=1` + dashed border; when Tab focuses the selected tab,
  the focus outline is 2px solid Highlight, 15.13:1 against page background, and focused/blurred tab-area screenshot diff is 447 pixels (4.95%);
  tab3→tab4 selected-tab switch tab-area screenshot diff is 1497 pixels (16.58%, max channel diff 255); error state bold 700 + underline;
  all system-colour contrasts for buttons/inputs/selected tab/focus outline are ≥ 4.5 (focus outline as non-text ≥ 3);
- Field-error-semantics measurement: the four inputs initially have no `aria-invalid`/`aria-describedby`, AX `textbox` all `invalid=false`
  with empty description; assignment errors mark only `#assign` with `aria-invalid=true` and `aria-describedby=status`, AX `invalid=true`
  and description equal word for word to the error status copy, old results not overwritten; expression A parse errors mark only `#exprA`, equivalence left/right parse errors mark only
  `#exprA`/`#exprB`, ATPG unknown gate and 11-input over-limit mark only `#netlist`; after a successful fix-and-rerun all four field attributes are cleared and AX recovers
  `invalid=false`/empty description, and switching to Belnap also clears old error markers;
- Tab-activation measurement: after mouse reselect, Enter, or Space on the current ternary tab, draft (expressions A/B, assignment, ternary semantics, netlist, netlist semantics),
  status, meta, result, `data-seq`, and tab attributes are all unchanged; in error state mouse reselect still keeps parse-error copy, `#exprA`'s
  `aria-invalid`/`aria-describedby`, and old results; after clicking to Belnap and keyboard ArrowLeft back to ternary, fields restore mode defaults,
  old meta/results are cleared, status is respectively "Switched to four-valued Belnap mode"/"Switched to three-valued mode", error attributes all cleared,
  `data-seq` unchanged; after switching back to ternary, reselect still keeps the new draft `!a`;
- Result-live-region measurement: `#result`'s `role=region`/`aria-label=求值结果`/`aria-live=polite`/`aria-atomic=true`/
  `aria-describedby=meta` stay unchanged across the six states ready, eval, truth table, error, switch, Belnap eval; AX region
  always has `live=polite`、`atomic=true`, `description` is in order `kleene`, `kleene`, "9 rows", "9 rows", empty, `belnap`,
  and text synchronously contains the eval result `= 1`, truth table `| 值`, the old table kept on error, the empty content after switch clearing, and Belnap `= F`;
  `#status` stays `live=polite` in all states and its AX text follows the status copy;
- Print-media measurement (794×1123 A4 96dpi): ready state 25 visible text items minimum contrast 7.46:1, error state status text 8.31:1,
  all text minimum 7.46:1; print screenshot mean luminance 0.9771, bright-pixel ratio 0.9797, luminance stddev 0.1364, 423 quantised colours;
  `Page.printToPDF({printBackground:false})` produces a valid 91328-byte PDF; long error copy has no horizontal scroll at A4 width,
  and the 247-character long result `#result` has scrollWidth=clientWidth=792 and wraps successfully; resetting media/viewport restores the screen dark theme;
- IME measurement: each of the four inputs `exprA`/`exprB`/`assign`/`netlist` enters composition via CDP `Input.imeSetComposition`,
  keydown carries real `isComposing=true`; during composition, Ctrl+Enter followed by two rAF leaves `data-seq`/status/meta/result unchanged,
  focus and composition text retained, no compositionend; cancelling composition restores the original value, and after composition ends Ctrl+Enter evaluates `a | b = 1` normally
  and advances `data-seq` only once; before the fix this operation immediately evaluated the intermediate text and pushed `data-seq` from 1 to 2;
- Text-spacing measurement: after injecting the WCAG overrides, computed letter-spacing 1.8px, line-height 22.5px, word-spacing 2.4px, `.lede` paragraph spacing 28px;
  320×640 ready/ATPG long status bar/long error copy, 1280 long error copy, 375 Belnap five states all have no horizontal scroll, all controls in the
  viewport and non-overlapping, no text clipped by itself or an ancestor; before the fix, the 320px long error copy document/body width of 341px horizontal overflow was
  caught by this scenario and fixed;
- Untrusted-content measurement: img-tag, script-tag, and HTML-entity double-escape payload classes all put the raw text into `textContent` with `innerHTML`
  containing escaped entities, status/result child elements 0, injected elements inside main 0, `window.__xss` stays null, no uncaught exceptions,
  then a valid assignment `a=1,b=0,c=0` restores eval to `a & (b | c) = 0`;
- Slow-load measurement: while the `.wasm` response is paused, status is "Loading WASM…", all four buttons disabled, result empty; Ctrl+Enter followed by
  two rAF still leaves `data-seq` unchanged, status and result unchanged, uncaught exceptions 0; switching to Belnap while loading and editing `exprA` to `a | b`,
  after release `body[data-wasm=ready]`, all four buttons enabled, first eval result `a | b = T` (meta=`belnap`);
- JS glue failure measurement: after injecting a `pkg/trit_wasm.js` 404, `body[data-wasm=error]`, status is "JS glue load failed: …"
  with `bad` styling, all four buttons disabled, uncaught exceptions 0; the server records the page request and glue 404, and there is no `.wasm` request;
  before the fix the static-import page timed out after 10s in `glue-load-failure` (caught by reverse proof), and it passes after the fix;
  the `glue-failure-status-ready` mutation is caught only by this scenario; restoring the original site makes 2767 checks green again;
- Visual contrast measurement: ready, error, Belnap states each have 24 visible text items with minimum 5.99:1 at `#meta`, empty-result placeholder
  `#result::before` is 4.97:1, 11 focus outlines are all 10:1 against adjacent backgrounds; desktop 1280×900 screenshot has 489 quantised colours,
  bright-pixel ratio 0.009, luminance stddev 0.0474; mobile 375×812 screenshot has 413, bright-pixel ratio 0.0287, stddev 0.0825;
  success→error status-area crop has 1473/31608 changed pixels (4.66%, max channel diff 221);
- Performance-budget measurement: WASM ready about 13–22ms, mean of 50 evals <0.01ms, 6-variable ternary truth table about 4ms,
  6-variable four-valued truth table about 9–10ms, equivalence/Belnap equivalence <1ms, ATPG about 3ms (budgets in `suites.mjs`, as regression upper bounds);
- Off-site requests 0, failed requests 0, uncaught exceptions 0, browser error logs 0 (normal path);
- Browser matrix mechanism (`cli.mjs --browser` repeatable) enumerates multiple Edge/Chrome and runs the full suite on each; this machine only has Edge, so the matrix measured 1 entry,
  and the report field `browsers[]` records product, UA, rounds, and metrics; multi-browser installs can extend the matrix entries directly.
- 2026-12-21 additional Linux cloud-host measurement (Chromium 146 headless): `--repeat 2` full suite 2767 checks × 2 rounds all green;
  `--repeat 1 --fuzz 0 --mutation` baseline 1558 checks pass, 59/59 mutations killed, and after restoring the original site 1558 checks green again;
  the new mutation `glue-failure-status-ready` hits only `[glue-load-failure]`, and `glue-load-failure` metrics record
  `bodyWasm=error`/`statusPrefix=JS 胶水加载失败：`/four buttons disabled/`requestedWasm=false`;
  before the fix the static-import site timed out waiting 10s in the new scenario (caught by reverse proof).

**What this does not prove**: it does not prove the browser engine or WASM core semantics sound (those are owned by browser/Wasm specs and the repo's Lean/Verus
anchors respectively); it does not do cross-platform pixel baseline comparison, nor cover real screen-reader software, colour-vision-deficiency simulation, the full WCAG ruleset,
high-concurrency races, or cross-browser engines (Gecko/WebKit) (accessibility-tree audits cover only the browser-generated AX semantic tree,
keyboard workflow covers only Chromium CDP real key events and the roving tabindex contract, not screen-reader speech;
IME composition input only simulates composition events and the Ctrl+Enter race through CDP `Input.imeSetComposition`, not real Chinese/Japanese
IME candidate windows, input engines, or OS IME composition differences; slow load only pauses the `.wasm` response via a local loopback server to create a deterministic window,
not real bandwidth/packet loss, slow JS glue loading, offline cache, or multi-tab races; responsive layout covers only geometric invariants at 6 discrete viewports;
text spacing only checks geometry and clipping in 5 states under the four WCAG 1.4.12 override rules, not browser user-style extensions or arbitrary font scaling; untrusted content covers only three classes of HTML/script payloads
plain-text rendering and DOM injection checks, not a full XSS filter/rich-text sanitisation audit; print media only verifies print styles, contrast, A4-width wrapping and valid PDF via CDP media emulation and `Page.printToPDF`,
not real printer drivers, paging/header-footer details, cross-engine print layout, or paper colour differences;
the forced-colors layer only verifies system-colour mapping, non-colour state cues, focus and screenshot pixel diffs via CDP `Emulation.setEmulatedMedia` `forced-colors: active` simulation,
not real Windows high-contrast theme switching, user custom palettes, macOS Increase Contrast, or other engines' forced-colors implementations;
field error semantics only verify error-field targeting, description linking, and clearing via DOM attributes and CDP `Accessibility.getPartialAXTree` `invalid`/`description`,
not real screen-reader reading order, error summaries, or announcement latency;
the tab-activation layer only covers mouse and Enter/Space/arrow reselect on the two ternary/Belnap tabs, switch output clearing, and error-state idempotence,
not multi-tab overflow/drag sorting, dynamic tabs, or unsaved-draft leave confirmation;
the result-live-region layer only verifies the named region, `live`/`atomic`, and `description` following meta via DOM attributes and CDP `Accessibility.getFullAXTree`,
not real screen-reader whole-block reading behaviour, announcement interruption/queueing, or speech output;
the visual layer only covers effective colour contrast, state-style distinguishability, and screenshot non-blankness/state diff);
the fuzz layer is fixed-seed grammar generation (default 600 cases), not coverage-guided or unbounded fuzzing; performance budgets are only generous upper bounds against catastrophic regressions,
not benchmarks; the mutation gate runs only on the primary browser.
What it proves is: **under the same input batch, the browser artifact matches the native implementation; the page interaction state machine and error contract hold under real event sequences;
keyboard focus, accessibility-tree semantics, tab keyboard interaction and the pure-keyboard end-to-end workflow, slow-load state and pre-ready interaction gating, responsive geometric invariants,
no overflow/clipping under WCAG text spacing, plain-text rendering of untrusted content, shortcuts not misfiring during IME composition, print media white-background dark-text readability and A4-width wrapping,
forced-colors system-colour readability and non-colour state cues, field-level error targeting and accessible-description linking,
tab reselect idempotence and no lingering output after switch, result named live region and semantic-context linking,
text/focus contrast, rendered-pixel presence, and performance budgets do not regress;
the tests themselves turn red on typical bad changes.**