# trit-ui

`trit-ui` is an experimental retained-mode GUI framework (an L2 algorithm library, `publish = false`). The default runtime uses only the Rust standard library and forbids unsafe. The host owns windows, system events and the frame loop. The tree, input, layout and painting can all be used offline.

## Start from one button

```rust
use trit_ui::{EventKind, Input, Node, Style, Ui, gpu, rasterize};

let root = Node::panel("menu").style(Style::new().padding(4));
let mut ui = Ui::new(120, 40, root);
let id = ui.add(ui.root(), Node::button("RUN"));
ui.dispatch(Input::Down(10, 10));
let events = ui.dispatch(Input::Up(10, 10));
assert!(events.iter().any(|e| e.target == id && e.kind == EventKind::Click));

let frame = ui.frame();
let stream = gpu::encode(&frame)?;
let back = gpu::decode(&stream)?;
assert_eq!(frame, back);
assert_eq!(rasterize(&frame)?, rasterize(&back)?);
# Ok::<(), Box<dyn std::error::Error>>(())
```

Run the following commands from the repository root. The PPM file must not exist yet, so an existing output is not overwritten.

```sh
cargo run -p trit-ui --example headless
cargo run -p trit-ui --example headless -- radix.ppm
cargo test -p trit-ui
cargo clippy -p trit-ui --all-targets -- -D warnings
cargo tree -p trit-ui -e normal
```

The example displays 42 in several numeral systems at once. Hover and click STEP +1 with the mouse, then activate STEP +3 with Tab and Enter. The final value is 46. The terminal prints events, the accessibility tree expanded in preorder, coordinates in decimal / balanced ternary / hexadecimal, and the FNV-1a checksum of premultiplied RGBA8. The 720×440 sample contains 160 quads, and the instance section takes 1,120 words.

## How data flows

1. `Ui` stores nodes in a contiguous table, and a `NodeId` is stable within one tree. The root is a Panel filling the viewport, and only a Panel can receive children. Label, Button and Spacer handle text, interaction and spacing respectively. A node's `style` replaces the entire style. Use `ui.style(id)` to read the original style and then modify it in a chain, preserving the other settings.
2. `layout` first measures in reverse order, then assigns boxes in preorder. Width and height include border and padding; margin is accounted for separately. Along the main axis, child base lengths, margins and gaps are subtracted first, then the non-negative remainder is split by grow ratios rounded down, with the remaining pixels given one each in descending remainder order. Ties favor the earlier sibling. With no grow weights, justify is used. Cross-axis Stretch only affects auto sizes. Oversized content does not shrink and can be clipped by an ancestor.
3. Adding a node, changing a label or style, or changing the viewport invalidates layout for the whole tree. Reading coordinates, event dispatch, export and painting relayout on demand; `layout()` returns whether it recomputed. Writing the same value and input state changes reuse the cache. Hidden nodes and their descendants disappear from layout, hit testing, painting and the accessibility tree.
4. `dispatch` updates hover first, then emits move, press or release events. Press focuses, release goes to the original button, and Click is produced only if the release point still hits it. Tab and Shift+Tab cycle in tree order, Enter and Space activate, and Escape clears focus. A button whose clipped box is completely empty cannot be focused. The accessibility list reconstructs hierarchy from id and parent, keeping the original label and the unclipped border box.
5. `frame` produces an independent `Frame` in painter order. Each `Quad` in it contains the original rectangle, inherited clip, straight RGBA8 color, radius, kind and 64-bit mask. Both CPU and GPU start from this representation and do not need to read the UI tree again.

## Numeral systems and precision

`number::System` provides `digits`, `from_digits`, `format`, `parse`. Digit sequences are most significant first and support the whole i128 range. Format errors, invalid radix, invalid digits, sign conflicts and overflow are all reported as Result. `Node::number` and `Node::fixed` directly produce measurable, accessible numeric labels.

| Representation | Convention | Example |
| --- | --- | --- |
| Base | 2 to 36, output uses uppercase letters, parsing is case-insensitive | 255 in hexadecimal is FF |
| Balanced | minus one, zero and plus one are written as `-`, `0`, `+`; there is no separate sign bit | 8 is written as `+0-` |
| Negative | any i32 less than or equal to -2, Euclidean remainder. When the absolute value of the radix is greater than 36, decimal fields are separated by colons | -13 in negabinary is 110111 |
| Mixed | radix list most significant first, output padded to at least the table width, and when longer the first radix repeats on the left | 3661 in 24:60:60 is 01:01:01 |
| Factoradic | weights from right to left are 0!, 1!, 2!, etc.; the last digit is always zero | 463 is written as 341010 |
| Zeckendorf | weights from right to left are 1, 2, 3, 5, etc.; two consecutive 1s are forbidden | 100 is written as 1000010100 |
| Bijective | 2 to 35, digits from 1 to the radix itself, and a single 0 represents zero | 13 in radix 3 is 111 |

Except for Balanced and Negative, negative numbers use a separate minus sign. Mixed is suitable for displaying extendable numbers, and fixed-range time fields can use `pack_word(&[秒, 分, 时], &[60, 60, 24])`. Fields inside a word are **low bits first**. Radixes must all be at least 2, the product of all capacities is at most 2³², and unpacking rejects nonzero leftover high bits.

`Q16(raw)` represents raw / 65536. Formatting supports fractional numbers with radix b from 2 to 36 and digit count p from 0 to 4096. The remainder after long division determines a single rounding, and carry chains can cross the radix point. Parsing computes the integer part of the fractional part multiplied by 131072 from right to left, preserving the half-unit criterion for arbitrary input length. Both directions round to nearest with ties away from zero. The absolute formatting error is at most 1/(2bᵖ), and parsing adds at most 1/131072 more. Thus when bᵖ ≥ 65536, round trips are exact, for example binary 16 digits, hexadecimal 4 digits or ternary 11 digits. Low precision can round the maximum value to 32768, and re-parsing reports overflow.

## Seven-word instance stream

`gpu::encode` and `gpu::decode` are available by default. `Stream.viewport` stores width and height separately, with radixes 65536 and 65536. Each instance is exactly 7 little-endian u32s with no extra padding. The fields in the table below are ordered from low to high, and the encoding formula is `d0 + b0 * (d1 + b1 * d2)`, with more fields following the same pattern. WGSL extracts digits with `%` and removes them with `/` in order.

| Word index | Field | Radix | Range and meaning |
| --- | --- | --- | --- |
| 0 | x + 20000, y + 20000, kind | 40000, 40000, 2 | Both coordinates range from -20000 to 19999; solid is 0 and glyph is 1. Word values ≥ 3200000000 are rejected |
| 1 | width, height, radius | 4096, 4096, 256 | width and height 0 to 4095, radius 0 to 255 |
| 2 | R, G, B, A | 256, 256, 256, 256 | Unpremultiplied channels |
| 3 | mask low half-word | 2³² | bits 0 to 31 |
| 4 | mask high half-word | 2³² | bits 32 to 63 |
| 5 | clip.x + 32768, clip.y + 32768 | 65536, 65536 | Both coordinates range from -32768 to 32767 |
| 6 | clip width, clip height | 65536, 65536 | 0 to 65535 |

Out-of-range values return the instance index and field name, and a trailing section shorter than seven words returns a length error. Even though rendering only uses the low 15 bits of the mask, the full 64 bits participate in the round trip. Any valid frame within the table should satisfy `decode(encode(frame)) == frame`, and the CPU output of the two frames is byte-for-byte equal.

## Pixels and device

Rectangles are closed at the top-left and open at the bottom-right. Sampling points are pixel centers; the rounded-corner SDF sign uses doubled integer coordinates, and the radius is clamped to half the shorter side. Glyphs are normalized to 3 columns by 5 rows over the original rectangle, with row-major bit 0 at the top-left. Clipping only limits the sampling range and does not change glyph proportions. The border is the rounded base layer, the inner background is inset by the border width, and a transparent background reveals the base layer. Subtree clipping uses the rectangle inside the border.

CPU output is transparent-based, row-major premultiplied RGBA8. Each channel rounds only once after compositing, using the integer formula `(src * a + dst * (255 - a) + 127) / 255`, with src fixed at 255 for the alpha channel. WGSL outputs `(rgb * a, a)`. The device uses single-sample linear Rgba8Unorm, a transparent clear, and premultiplied source-over, with One as both color and alpha source factors and OneMinusSrcAlpha as both destination factors. Driver floating-point versus fixed-point rounding may differ, so byte-for-byte equality on arbitrary devices cannot be derived losslessly from the instance stream.

The `gpu` feature enables the wgpu pipeline. The host creates a `gpu::Renderer` once and calls `draw` each frame on a render pass of the same size. Vertex stepping is per instance, with two attributes Uint32x4 and Uint32x3, offsets 0 and 16 bytes, and stride 28 bytes. Bind group 0 binding 0 is the viewport uniform. Each instance uses 6 vertices. Default tests use the Naga dev-dependency to parse and validate WGSL and entry points offline, and the pollster dev-dependency is only used by the device example.

```sh
cargo run -p trit-ui --features gpu --example gpu_check
```

This example requires an available graphics adapter. It first reads back two sets of 128×64 pixels, requiring opaque samples to match exactly and semi-transparent samples to have a maximum channel difference of at most 1. It then reuses the headless example's UI and input, strips row-end alignment padding from each readback row, and checks that the RGBA8 of all seven frames—the initial state and after six inputs—match exactly. Without an adapter the command returns an error.

## Verification and boundaries

```sh
lean -DwarningAsError=true lean/TritFormal/UiStream.lean
lean -DwarningAsError=true lean/TritFormal/UiFlex.lean
lean -DwarningAsError=true lean/TritFormal/UiFixed.lean
python scripts/mutation_check.py --pkg trit-ui
```

The three independent proofs live in `lean/TritFormal/` and are compiled by `lake build`; they use the repository-pinned Lean 4.37.1 and Init, and each module contains positive theorems, counterexamples and correctness theorems with preconditions.

- `UiStream` proves round trip of mixed-radix words, capacity bounds, round trip of seven-word instance sequences of any length, viewport and coordinate bias for valid fields. It also gives counterexamples for out-of-range collisions and reserved codes. Rust's `seven_word_lean_fixture` checks the same set of seven-word vectors.
- `UiFlex` builds candidates from a weight list, sorted by remainder descending and index ascending. It proves that at any cut-off the selected candidates have priority no lower than the unselected ones, and that as long as the weight sum is positive, the extra pixels distributed to all children equal exactly the remainder. Rust's `hamilton_ties_are_stable_and_weights_are_not_rounded_early` checks the implementation.
- `UiFixed` proves, over the absolute value of a number, the fractional carry algorithm, the half-unit error bound of round-to-nearest and exact round trips when bᵖ ≥ 65536. Rust's `fixed_resolution_threshold` covers a full cycle of 65,536 fixed-point remainders and reproduces the counterexample for insufficient precision.

The proofs target the mathematical model. Rust parser syntax and bounds checks, the compiler, WGSL execution and device blending are the responsibility of other tests or the host.

Currently only single-line ASCII bitmaps are supported; lowercase maps to uppercase, and missing glyphs show a question mark. There is no system font, automatic line breaking, window or platform accessibility bridge. Layout does not wrap lines or support flex-shrink. The auto-allocated CPU output limit is 64 Mi pixels; larger images can use `rasterize_into` with a caller-provided buffer. Some geometry representable by the CPU exceeds the instance range, so encoding errors should be handled before converting to GPU.
