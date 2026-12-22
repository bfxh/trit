//! 第五十三轮红队 R212–R216：apply_patch 参数先于克隆、MCP DARE/缩放参数前置与 HTTP 生命周期。

use std::alloc::{GlobalAlloc, Layout, System};
use std::cell::Cell;

use serde_json::{Value, json};
use trit_wspace::mcp::Mcp;
use trit_wspace::{Layer, Net, Patch, ops, to_wsp};

thread_local! {
    static TRACKING: Cell<bool> = const { Cell::new(false) };
    static BYTES: Cell<usize> = const { Cell::new(0) };
}

struct CountingAlloc;

fn count(size: usize) {
    TRACKING.with(|tracking| {
        if tracking.get() {
            BYTES.with(|bytes| bytes.set(bytes.get().saturating_add(size)));
        }
    });
}

unsafe impl GlobalAlloc for CountingAlloc {
    unsafe fn alloc(&self, layout: Layout) -> *mut u8 {
        let ptr = unsafe { System.alloc(layout) };
        if !ptr.is_null() {
            count(layout.size());
        }
        ptr
    }

    unsafe fn dealloc(&self, ptr: *mut u8, layout: Layout) {
        unsafe { System.dealloc(ptr, layout) };
    }

    unsafe fn alloc_zeroed(&self, layout: Layout) -> *mut u8 {
        let ptr = unsafe { System.alloc_zeroed(layout) };
        if !ptr.is_null() {
            count(layout.size());
        }
        ptr
    }

    unsafe fn realloc(&self, ptr: *mut u8, layout: Layout, new_size: usize) -> *mut u8 {
        let out = unsafe { System.realloc(ptr, layout, new_size) };
        if !out.is_null() {
            count(new_size.saturating_sub(layout.size()));
        }
        out
    }
}

#[global_allocator]
static ALLOCATOR: CountingAlloc = CountingAlloc;

pub(super) fn measure<T>(run: impl FnOnce() -> T) -> (T, usize) {
    BYTES.with(|bytes| bytes.set(0));
    TRACKING.with(|tracking| tracking.set(true));
    let out = run();
    TRACKING.with(|tracking| tracking.set(false));
    (out, BYTES.with(Cell::get))
}

fn call(server: &Mcp, name: &str, args: Value) -> Value {
    let request = json!({
        "jsonrpc": "2.0", "id": 53, "method": "tools/call",
        "params": {"name": name, "arguments": args},
    });
    let response = server.dispatch(&request).expect("response");
    response["result"].clone()
}

fn text(result: &Value) -> String {
    result["content"][0]["text"]
        .as_str()
        .expect("text content")
        .to_string()
}

#[test]
fn r212_apply_patch_checks_require_oracle_before_clone() {
    let net = Net::new(vec![Layer::zeros(2000, 2000).expect("large layer")]).expect("net");
    for (before, after) in [(true, false), (false, true)] {
        let (result, bytes) = measure(|| ops::apply_patch(&net, Patch::default(), None, before, after));
        let error = result.expect_err("require 无 oracle 应拒绝");
        assert!(
            error
                .to_string()
                .contains("require_before/require_after 需要 oracle"),
            "{error}"
        );
        assert!(
            bytes < 64 * 1024,
            "require 校验前不应克隆整网，实际分配 {bytes} 字节"
        );
    }
}

#[test]
fn r215_mcp_dare_validates_selectors_and_oracle_before_loading() {
    let server = Mcp::new();
    let small = to_wsp(&Net::zeros(&[2, 2]).expect("small"));
    let conflict = call(
        &server,
        "wsp_dare_drop",
        json!({
            "artifact": "w:missing",
            "tuned": small,
            "rate": 0.5,
            "by_row": true,
            "by_layer": true,
        }),
    );
    assert_eq!(conflict["isError"], json!(true));
    let message = text(&conflict);
    assert!(message.contains("by_row / by_layer / block 只能给一个"), "{message}");

    let require = call(
        &server,
        "wsp_dare_drop",
        json!({
            "artifact": small,
            "tuned": "w:missing",
            "rate": 0.5,
            "require_before": true,
        }),
    );
    assert_eq!(require["isError"], json!(true));
    let message = text(&require);
    assert!(
        message.contains("require_before/require_after 需要 oracle"),
        "{message}"
    );
}

#[test]
fn r216_mcp_task_scale_validates_options_before_loading_tuned() {
    let server = Mcp::new();
    let small = to_wsp(&Net::zeros(&[2, 2]).expect("small"));
    let conflict = call(
        &server,
        "wsp_task_scale",
        json!({
            "base": small,
            "tuned": "w:missing",
            "lambda": 1.0,
            "row_lambdas_map": {},
            "block_lambdas_map": {},
            "block_size": 1,
        }),
    );
    assert_eq!(conflict["isError"], json!(true));
    let message = text(&conflict);
    assert!(
        message.contains("选择器只能给一个"),
        "{message}"
    );

    let missing_block = call(
        &server,
        "wsp_task_scale",
        json!({
            "base": small,
            "tuned": "w:missing",
            "block_lambdas": [1.0],
        }),
    );
    assert_eq!(missing_block["isError"], json!(true));
    let message = text(&missing_block);
    assert!(message.contains("block_size 需要正整数"), "{message}");

}