### trit-gpu：默认测试中用 Naga 无 GPU 解析校验 `matmul.wgsl`

新增 `crates/trit-gpu/tests/wgsl_naga.rs`（默认测试运行，不启用 `gpu` feature、不创建
adapter/device）：用 Naga 30 解析并校验完整 `crates/trit-gpu/src/matmul.wgsl`，同时钉住
全部 `@compute` 入口的名称、workgroup 尺寸、builtin 参数签名，以及模块的资源绑定布局。
之前 `wgsl_lean_align.py` 只保证冻结源文本不漂移；现在语法或入口签名改坏会在无 GPU 的
CI 普通测试里直接红。边界：只覆盖 Naga 前端解析/校验，不等于 SPIR-V 翻译或真实 GPU 执行正确。
