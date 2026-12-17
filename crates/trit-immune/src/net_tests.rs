use super::*;

fn resolve_ok(_: &str) -> io::Result<Vec<IpAddr>> {
    Ok(vec![IpAddr::from([93, 184, 216, 34])])
}

#[test]
fn forbidden_urls_are_rejected() {
    for url in [
        "http://127.0.0.1:8080/x",
        "http://localhost/api",
        "http://LOCALHOST:80/x",
        "http://localhost./x",
        "http://foo.localhost/x",
        "http://[::1]/x",
        "http://10.1.2.3/x",
        "http://172.16.0.9/x",
        "http://192.168.1.1/x",
        "http://169.254.1.1/x",
        "http://0.0.0.0/x",
        "http://100.64.0.1/x",
        "http://192.0.2.1/x",
        "http://192.88.99.1/x",
        "http://224.0.0.1/x",
        "http://[fe80::1]/x",
        "http://[fc00::1]/x",
        "http://[fec0::1]/x",
        "http://[::ffff:127.0.0.1]/x",
        "http://[::127.0.0.1]/x",
        "http://[::ffff:0:127.0.0.1]/x",
        "http://[64:ff9b::7f00:1]/x",
        "http://[64:ff9b:1::1]/x",
        "http://[2001:db8::1]/x",
        "http://[2002:7f00:1::]/x",
        "http://[2001::1]/x",
        "http://[100::1]/x",
    ] {
        assert!(check_url_with(url, &resolve_ok).is_err(), "{url} 应被拒绝");
    }
    // 非 http/https 与缺 scheme
    assert!(check_url_with("ftp://example.com", &resolve_ok).is_err());
    assert!(check_url_with("example.com/x", &resolve_ok).is_err());
    // 歧义 authority 与非法端口
    for url in [
        "http://user@example.com/x",
        "http://example.com@127.0.0.1/x",
        "http://example.com\\@127.0.0.1/x",
        "http://example.com:99999/x",
        "http://example.com:abc/x",
        "http://[::1/x",
    ] {
        assert!(check_url_with(url, &resolve_ok).is_err(), "{url} 应被拒绝");
    }
    // 域名解析到内网（DNS 重绑定）也要拦
    assert!(
        check_url_with("http://evil.example.com/x", &|_| Ok(vec![IpAddr::from([
            10, 0, 0, 1
        ])]))
        .is_err()
    );
    // 解析失败
    assert!(
        check_url_with("http://no-such-host.invalid/x", &|_| Err(io::Error::other(
            "dns"
        )))
        .is_err()
    );
}

#[test]
fn public_urls_pass() {
    assert!(check_url_with("https://example.com/x", &resolve_ok).is_ok());
    assert!(check_url_with("http://example.com:8080/a?b=c", &resolve_ok).is_ok());
    // 非保留公网 IP 字面量（v4 与 v6）
    assert!(check_url_with("http://93.184.216.34/", &resolve_ok).is_ok());
    assert!(check_url_with("http://[2001:4860:4860::8888]/x", &resolve_ok).is_ok());
}

#[test]
fn resolve_public_ips_returns_pinned_addresses() {
    let ips = resolve_public_ips_with("https://example.com/x", &resolve_ok).unwrap();
    assert_eq!(ips, vec![IpAddr::from([93, 184, 216, 34])]);
    let ips = resolve_public_ips_with("http://93.184.216.34/", &resolve_ok).unwrap();
    assert_eq!(ips, vec![IpAddr::from([93, 184, 216, 34])]);
    // 任一解析结果落在保留段就整体拒绝，不把允许的地址交给调用方。
    assert!(
        resolve_public_ips_with("https://example.com/x", &|_| Ok(vec![
            IpAddr::from([93, 184, 216, 34]),
            IpAddr::from([127, 0, 0, 1]),
        ]))
        .is_err()
    );
}
