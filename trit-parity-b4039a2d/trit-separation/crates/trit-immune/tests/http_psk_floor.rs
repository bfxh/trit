#![cfg(feature = "full")]
//! 写端点 PSK 长度下限：空/短钥必须在绑定端口前被拒绝（Server 与 FleetServer）。

use std::net::SocketAddr;
use trit_immune::*;

#[test]
fn empty_or_short_psk_is_rejected_before_binding() {
    for (i, key) in [b"".as_slice(), b"k1".as_slice(), b"secret".as_slice()]
        .into_iter()
        .enumerate()
    {
        let path =
            std::env::temp_dir().join(format!("trit-psk-floor-{}-{i}.journal", std::process::id()));
        let _ = std::fs::remove_file(&path);
        let journal = Journal::create_as(&path, "main", 0).unwrap();
        let err = Server::new(journal)
            .with_psk(key)
            .serve("127.0.0.1:0".parse::<SocketAddr>().unwrap())
            .unwrap_err();
        assert_eq!(err.kind(), std::io::ErrorKind::InvalidInput);
        assert!(err.to_string().contains("PSK"), "{err}");
        let _ = std::fs::remove_file(&path);
    }

    for key in [b"".as_slice(), b"k1".as_slice(), b"fleet-psk".as_slice()] {
        let err = FleetServer::new(Fleet::new())
            .with_psk(key)
            .serve("127.0.0.1:0".parse::<SocketAddr>().unwrap())
            .unwrap_err();
        assert_eq!(err.kind(), std::io::ErrorKind::InvalidInput);
        assert!(err.to_string().contains("PSK"), "{err}");
    }
}
