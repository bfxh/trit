### trit-gpu O23 / SplitK：144 槽布局与切片算术安全包

在 `WgslO23` / `WgslSplitK` 已有数值正确性之上补齐源级安全定理：
- `o3Slot` 的界内（`s < 128 ⇒ o3Slot s < 144`）、单射与 `row * 9 + w` 读槽映射；
- `O23Safety` / `o23_safety` 打包基址算术、共享槽位、A/B 全局读、输出下标与 barrier 一致性；
- `SplitKSafety` / `splitk_safety` 额外证明 `sliceStart` / `sliceStart + wordsPerSlice` /
  `sliceEnd` / chunk 终点不回绕，并纳入四切片不交与覆盖 `[0, p.words)`。

边界：源级模型，不覆盖 `atomicAdd` 并发顺序、共享内存硬件内存序、Naga/驱动翻译与真实 GPU；
SplitK 算术前提为 `p.words + 7 < 2^32` 且 `z < 4`。
