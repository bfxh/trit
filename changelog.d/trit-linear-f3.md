### 任意非零权重 F₃ 线性式的精确查询分离

- 新增 `lean/TritFormal/TritLinear.lean`：证明任意全支撑 `a ∈ {1,2}^n` 的模三线性式在原生 F₃ 测量下 1 次、自适应 XOR 恰 `n+1` 次、固定 XOR 恰 `2n` 次；通过坐标缩放 involution 把查询与决策树搬运到无权模三和。
- 新增 `docs/research/TRIT-LINEAR.md`：覆盖 F₃ 线性校验行、线性草图与三元 Golay `[11,6,5]` 校验子下界实例，并明确 CPU 实现不会自动获得该红利。
