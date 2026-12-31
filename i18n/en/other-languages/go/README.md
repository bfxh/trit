# Go ternary reference implementation

This is the Go **reference implementation** of `trit`, not a port of the Rust workspace, not a stable API, and not part of the default build.

## Scope

- Balanced ternary integers: `EncodeInt64` / `DecodeInt64` / `Add` / `Negate` (with overflow checks).
- Kleene K3: `KAnd` / `KOr` / `Kleene.Not`, `KAll`.
- Dependency admission table: `KGate(required, verified)` — when `required=Unknown`, even if prerequisite is `True` it stays `Unknown`.
- 5 trits/byte: `Pack5` / `Unpack5` (`3^5 = 243`, 13 codepoints unused).
- Demos: `cmd/demo/main.go`.

## Non-goals

- Not a full port: no SAT/BDD, netlist, ATPG, STA, WASM bindings, scheduler, training/inference.
- Not an official promise of a balanced ternary integer library: the Rust `trit` is positioned as a three-valued **logic** toolbox; the integer part here is teaching material.
- Not a cross-process protocol: `Pack5` is only a local wire format example, no version header, length, byte order or checksum. Cross-language exchange must define a protocol explicitly.
- Not in the default build: not in the Cargo workspace, not depended on by any Rust crate, not in default CI/release.

## Mapping to Rust semantics

| Go | Rust / docs | Note |
|---|---|---|
| `Kleene` / `KAnd` / `KOr` | `trit-core::Ternary`, K3 algebra | Same K3 strong conjunction/disjunction |
| `KGate` | Dependency admission table in orchestration research docs (not in this repo) | Not K3 implication; `required=U, verified=T` is still `U` |
| `Trit` / `EncodeInt64` / `Add` | `trit-codec` balanced ternary/5 trits/byte | Teaching slice; Rust side is not an integer library |
| `Pack5` | `trit-codec` 5 trits/byte | Local format, not a protocol |

## Run

```bash
cd other-languages/go
gofmt -l .
go vet ./...
go test ./...
go run ./cmd/demo
```

> `go test ./...` also runs `conformance_test.go`: reads `../../interop/vectors` `k3` / `kgate` / `pack5`, doesn't copy expected values.

> This directory is not in default CI; when modifying the Go reference implementation, run the commands above manually.

Local readings (2026-11-07, Go 1.27.3): `go test ./...` passes, library package coverage 91.0% (`cmd/demo` is demo only, not counted in coverage).

## License

Same as the repo: MIT or Apache-2.0.