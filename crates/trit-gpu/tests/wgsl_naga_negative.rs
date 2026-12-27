//! 反例校验：损坏/类型错误的 WGSL 必须被 Naga 拒绝，避免校验测试空转。

use naga::valid::Capabilities;

#[test]
fn naga_rejects_broken_wgsl_not_vacuous() {
    assert!(naga::front::wgsl::parse_str("@compute @workgroup_size(1) fn main( {").is_err());
    let broken_type = "@compute @workgroup_size(1) fn main() { let x: u32 = true; }";
    let rejected = match naga::front::wgsl::parse_str(broken_type) {
        Ok(module) => {
            naga::valid::Validator::new(naga::valid::ValidationFlags::all(), Capabilities::empty())
                .validate(&module)
                .is_err()
        }
        Err(_) => true,
    };
    assert!(rejected, "类型错误的 WGSL 必须被 Naga 拒绝");
}
