### Docs（M4.4：Creusot 评估，结论不接必跑）

M4 的第四个引擎只做评估。结论是**不接**：不加 `--engine creusot`、不加 CI job、
不引入 `creusot-std` 依赖。

- 上游只覆盖 Linux x86_64 / macOS arm64（CI 矩阵与 nix flake 两处都是），没有
  Windows；安装链是 cargo + opam + Why3 + why3find + 四个 SMT 求解器。
- 本机实测（Ubuntu 22.04 / 2 vCPU / 4 GB）：装好 opam、OCaml、z3 后，
  `./INSTALL --external z3` 报 `Opam has not been initialised`；`opam init` 180 秒
  超时，`ocaml-system` switch 不可用。约 35 分钟没跑到第一条证明。
- 与现有三层重叠：同一批 `Ternary` 算子已有 Verus 188 条、Kani 三条 harness、
  proptest 18 条定律；Creusot 证的是同一组命题。
- 新增 `docs/engineering/CREUSOT.md` 记录评估与复评触发条件；`VERIFICATION.md`
  的 M4 段与索引同步。
