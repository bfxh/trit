//! CLI 帮助文本（从 `bin/trit.rs` 拆出，那支已顶到行数上限）。

pub(super) fn help_text() -> String {
    "trit —— journal 代替 git 的命令行（三进制免疫账本）

命令：
  init <dir> [title]        建新账本（<dir>/repo.tritj）
  log [-n N] [-f file]      HLC 全序 Delta 历史
  status [-f file]          收敛度量 + 尾门禁 + 可疑数
  branch <name> [-f file]   spawn 分支节点（DAG 天生分叉）
  commit -m <note> [-v -1|0|+1] [-n <node>] [-f file]
                            记录裁决事件（默认 0：未测不可信）
  merge <other> [-f file]   δ-CRDT 合并（无冲突，与顺序无关）
  checkout <node> [-f file] 时间旅行：重放到节点 N 的全图状态
  clone <src> <dst>         账本即工件，复制即克隆
  gate [-n node] [-f file]  三值门禁 + 打穿来源
  suspects [-f file]        0 态待办队列
  sync-git <repo> [-f file] [--open]   git 共存桥：提交历史入账（0 态+默认隔离）
  lock <Cargo.lock> [-f file] [--build X]   依赖坐标入账（幂等）
  sync pull|serve|delta <addr> [-f file] [--once] [--max N] [--threads N] [--psk-hex|--ring-file ...] (pull/delta 另有 [--retry N]) (delta 另有 [--watch [--interval N]])
                            帧认证 TCP 同步：pull 全量双向；delta 只拉不推（水位增量）；serve 常驻
  attest pq sign [-f file] --author A --product P --psk-hex H --seed-hex S
                [--pq-id NAME] [-o att.json] [-k vk.hex]
                            双签证词：HMAC-SHA256 + ML-DSA-65（后量子归档层）
  attest pq verify <att.json> (--vk-hex H | --vk-file F)
                            只凭公钥复核归档层，不碰 PSK
  help                      本帮助

默认账本：当前目录 repo.tritj（-f 可指定）。"
        .to_string()
}
