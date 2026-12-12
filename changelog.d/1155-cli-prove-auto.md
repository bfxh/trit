### Added（`prove` 默认走自动降级流水线）

- 不指定后端时不再是 GF(3)，而是：`Z/nZ`（模 `2^61-1`）预筛 → 模 `n` 下不等就直接
  证伪 → 相等再上 `Z[x]` 整数展开 → 整数溢出则降级成「模 `n` 下证成」。
- 为什么这个顺序是对的：`Z` 上成立蕴含 `Z/nZ` 上成立，所以预筛的**证伪**可以原样
  采信；反过来，模 `n` 下相等说明不了整数恒等，必须再走一次整数展开。整数路径溢出
  时结论不是丢掉，而是降级——`(x+1)^1000` 这类式子因此有了确定答案。
- 降级不是概率判断。漏判上界按 `d/p` 计，文案只写「模 `n` 下相等」，不写「几乎确定」，
  也不写「大概率」。
- 输出新增 `强度` 一行：`整数恒等` / `模 n`。JSON 对应 `"strength": "integer"` /
  `"modn"`，再加 `"route": "auto"` 标明这是流水线，不是用户点名要的单后端。
- 退出码保持 0 / 2 / 1：降级证成仍是 0，强度交给 `strength` 字段与文案，不额外发明
  第四种退出码——脚本里的三态判断不用改。
- 带除法的式子在预筛之前整条交给 `--int`：模展开不支持除法，硬走预筛只会报错。这条
  路径因此没有 `route: auto`，输出仍是「有理式（交叉相乘）」。
- `--gf3` 保留老三值后端，`--int` / `--gf2` / `--mod-n` 仍是显式单后端。CLI 里
  `GF(2^k)` 的两个参数搬进 `prove/gf2args.rs`，给 `--gf3` 腾出 `cli.rs` 的行数。
- 结构：新增 `prove/auto.rs`、`prove/gf2args.rs`；`modn.rs` 与 `int.rs` 各拆出一个
  `judge`，让流水线复用判定而不重复解析。

### Added（`--mod-n` 出证书）

- `--mod-n` 以前拒绝 `--cert`，理由是「模 n 下证成写成证书容易被读成整数恒等」。
  现在改成能出，但把这条区分做进结构：证书的 `kind` 是 `modn-expansion`，不是
  `expansion`——两者共用会让 `--check` 分不清一张系数表是模 `n` 的还是一次整数展开的。
- `--check` 新增 `modn` 分支，按证书里的 `modulus` 重算再比项表；复核输出必须带模数，
  形如 `复核通过：Z/5Z 模展开（不是整数恒等） / proven`。
- 内部一致性：模数在 `field` 和 `certificate` 各存一份，两处不一致直接拒。否则只改
  `certificate.modulus` 就能让 `--check` 去复核另一个命题。
- **边界写清楚**：把 `statement`、`modulus`、项表一起改掉，就是一个新命题的有效证书，
  `--check` 会通过。自包含证书不负责证明「这份证书是我当初发的那份」——那需要哈希或
  签名，不在这一层。这条有测试（`rewriting_the_whole_statement_is_out_of_scope`）。
- 新测试 7 条（`tests/prove_auto_cmd.rs`）+ 4 条 modn 证书测试：往返、篡改系数被拒、
  两份模数不一致被拒（`tests/prove_modn_cert_modulus_cmd.rs`）、整体改写落在范围外。
- 拆文件不是因为洁癖：`modn.rs` 原本 293 行、`int.rs` 227 行，`module_budget` 判红。
  现在 `modn.rs` 只留判定（`ModVerdict` / `ModJudged` / `judge`），渲染与复核分到
  `modn/run.rs`、`modn/cert.rs`；`check_z` 从 `int.rs` 搬到 `prove/zcheck.rs`，与
  `check.rs` 的另外两个后端复核并排。
