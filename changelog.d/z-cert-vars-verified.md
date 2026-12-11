### 整数证书的变量表与强度不再自说自话：`field.vars`/`certificate.vars`/`strength` 也复核

两张展开表的键只是指数向量，第几个槽对应哪个变量全靠变量表——表被逐项复核了、变量表却没
复核，读证书的人照样会把项读到别的变量上去：把 `y` 改名成 `w`、或把 `field.vars` 写成
`["x","y","z"]`，`trit prove --check` 原先都退 0。现在复核器按 `int/judge.rs` 同一套办法
重算变量表（两侧交叉相乘后出现过的变量、按名字排序），要求 `field.vars` 与
`certificate.vars` 都与它逐字一致；`strength` 必须是 `integer`——Z 上没有模数可弱化，写
`modn`／`none` 不是更保守，是没有意义的说法。

Lean 侧 `ProveCert.lean` 的锚点同样对账：`field.vars` 与 `certificate.vars` 必须相等、
`strength` 必须是 `integer`、变量表里每个变量都得在一侧展开中真的出现（多写的变量等于给
指数槽乱贴名字）。正例 14 份整数/有理 + 4 份整数证伪全部照旧逐字一致，反证逐条报因。
