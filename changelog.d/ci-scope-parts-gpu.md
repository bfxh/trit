### Changed（CI：trit-parts 的 gpu 检查按反向依赖闭包门控）

- `scripts/ci_scope.py` 的 `FEATURE_GATES` 新增 `needs_parts_gpu: ("gpu", "trit-parts")`；全量分支与依赖图读取失败的兜底输出保持 `true`。`.github/workflows/ci.yml` 里的 `Check (trit-parts gpu feature, parts-3d bin)` 与 `Test (trit-parts gpu feature, look/style CSV)` 改挂这个输出，无关 crate 的 PR 不再在三平台各拉一遍 `wgpu/pollster/bytemuck` 的 `gpu` feature 组合。
- 自检新增四项：改 `trit-parts` 只亮 `needs_parts_gpu`、改其上游依赖时随闭包亮、改无关叶子不亮、全量兜底默认 true；并新增变异体「needs_parts_gpu 恒 false」由自检抓住。
