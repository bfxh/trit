//! `mcp` 子命令配置面的测试：配置形状、路径规范化、根校验、HTTP url 形态。

#[test]
fn config_shape_is_stable() {
    // 只钉住键名与参数顺序：路径随机器变化，不在这里断言。
    let exe = "C:\\trit\\trit-wspace.exe";
    let config = super::config_value(exe, "C:\\models");
    let server = &config["mcpServers"]["trit-wspace"];
    assert_eq!(server["command"], exe);
    let args: Vec<&str> = server["args"]
        .as_array()
        .expect("args")
        .iter()
        .filter_map(|value| value.as_str())
        .collect();
    assert_eq!(args, ["mcp", "--root", "C:\\models", "--concurrency", "4"]);
}

#[test]
fn plain_path_strips_verbatim_prefix() {
    use std::path::Path;
    assert_eq!(super::plain_path(Path::new(r"\\?\C:\repo")), r"C:\repo");
    assert_eq!(
        super::plain_path(Path::new(r"\\?\UNC\host\share")),
        r"\\host\share"
    );
    assert_eq!(super::plain_path(Path::new("/repo")), "/repo");
}

#[test]
fn usable_root_rejects_wide_and_missing() {
    // 宽根：文件系统根一律拒绝，和 `set_root` 同口径。
    let wide = std::path::Path::new(std::path::MAIN_SEPARATOR_STR);
    assert!(super::usable_root(wide).is_err());
    // 不存在的目录也拒绝：配置里写一条打不开的根，客户端启动才发现。
    assert!(super::usable_root(std::path::Path::new("definitely/not/here")).is_err());
}

#[test]
fn url_config_is_loopback_only() {
    let config = super::url_config("127.0.0.1:8765").expect("url");
    assert_eq!(
        config["mcpServers"]["trit-wspace"]["url"],
        "http://127.0.0.1:8765/mcp"
    );
    assert!(
        super::url_config("0.0.0.0:8765").is_err(),
        "对外监听不给配置"
    );
    assert!(super::url_config("nope").is_err());
}
