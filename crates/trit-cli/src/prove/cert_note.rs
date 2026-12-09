//! `--cert-digest` 落到整数证书上的提醒。
//!
//! 整数证书（`kind=expansion`）必须落完整系数表才可复核，摘要在这一步没有意义；
//! 给开关就给一行警告，别让它像第十六件那样被悄悄丢掉。

use super::ProveArgs;

pub(super) fn digest_ignored(opts: &ProveArgs) {
    if opts.cert_digest {
        eprintln!("警告：整数证书必须落完整系数表，--cert-digest 已忽略");
    }
}
