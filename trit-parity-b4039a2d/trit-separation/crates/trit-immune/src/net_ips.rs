//! IP 黑名单：环回 / 私网 / 链路本地 / 保留 / 组播 / 未指定，以及内嵌 v4 的隧道前缀。

use std::net::{IpAddr, Ipv4Addr};

pub(super) fn valid_port(port: &str) -> bool {
    !port.is_empty()
        && port.chars().all(|c| c.is_ascii_digit())
        && port.parse::<u16>().is_ok_and(|p| p != 0)
}

fn v4_from(hi: u16, lo: u16) -> Ipv4Addr {
    Ipv4Addr::new((hi >> 8) as u8, hi as u8, (lo >> 8) as u8, lo as u8)
}

fn forbidden_v4(v4: Ipv4Addr) -> bool {
    let o = v4.octets();
    o[0] == 0                                   // 0.0.0.0/8 未指定
        || o[0] == 10                           // 10/8 私网
        || o[0] == 127                          // 127/8 环回
        || (o[0] == 100 && (64..=127).contains(&o[1])) // 100.64/10 CGNAT
        || (o[0] == 169 && o[1] == 254)         // 169.254/16 链路本地
        || (o[0] == 172 && (16..=31).contains(&o[1])) // 172.16/12 私网
        || (o[0] == 192 && o[1] == 0 && o[2] == 0) // 192.0.0.0/24 保留
        || (o[0] == 192 && o[1] == 0 && o[2] == 2) // TEST-NET-1 192.0.2/24
        || (o[0] == 192 && o[1] == 88 && o[2] == 99) // 6to4 中继 192.88.99/24
        || (o[0] == 192 && o[1] == 168)         // 192.168/16 私网
        || (o[0] == 198 && o[1] == 51 && o[2] == 100) // TEST-NET-2
        || (o[0] == 203 && o[1] == 0 && o[2] == 113) // TEST-NET-3
        || (o[0] == 198 && (o[1] == 18 || o[1] == 19)) // 198.18/15 基准
        || o[0] >= 224 // 224/4 组播 + 240/4 保留 + 广播
}

/// 地址黑名单：环回 / 私网 / 链路本地 / 保留 / 组播 / 未指定 / v4 映射与
/// 内嵌 v4 的隧道前缀（6to4、NAT64、IPv4-compatible 等）中的上述地址。
pub fn is_forbidden_ip(ip: IpAddr) -> bool {
    match ip {
        IpAddr::V4(v4) => forbidden_v4(v4),
        IpAddr::V6(v6) => {
            let s = v6.segments();
            let embedded = |hi: u16, lo: u16| forbidden_v4(v4_from(hi, lo));
            v6.is_loopback()
                || v6.is_unspecified()
                || s[0..=5].iter().all(|&x| x == 0) // ::/96 IPv4-compatible
                || (s[0] == 0
                    && s[1] == 0
                    && s[2] == 0
                    && s[3] == 0
                    && s[4] == 0
                    && s[5] == 0xffff
                    && embedded(s[6], s[7])) // ::ffff:0:0/96 v4 映射
                || (s[0] == 0
                    && s[1] == 0
                    && s[2] == 0
                    && s[3] == 0
                    && s[4] == 0xffff
                    && s[5] == 0
                    && embedded(s[6], s[7])) // ::ffff:0:0:0/96 IPv4-translated
                || (s[0] & 0xfe00) == 0xfc00            // fc00::/7 ULA
                || (s[0] & 0xffc0) == 0xfe80            // fe80::/10 链路本地
                || (s[0] & 0xffc0) == 0xfec0            // fec0::/10 站点本地（废弃）
                || (s[0] & 0xff00) == 0xff00            // ff00::/8 组播
                || (s[0] == 0x0100 && s[1] == 0 && s[2] == 0 && s[3] == 0) // 100::/64 丢弃
                || (s[0] == 0x2001 && s[1] == 0x0000)   // 2001::/32 Teredo
                || (s[0] == 0x2001 && s[1] == 0x0002 && s[2] == 0) // 2001:2::/48 基准
                || (s[0] == 0x2001 && (s[1] & 0xfff0) == 0x0010) // 2001:10::/28 ORCHID
                || (s[0] == 0x2001 && (s[1] & 0xfff0) == 0x0020) // 2001:20::/28 ORCHIDv2
                || (s[0] == 0x2001 && s[1] == 0x0db8)   // 2001:db8::/32 文档
                || (s[0] == 0x2002 && embedded(s[1], s[2])) // 2002::/16 6to4
                || (s[0] == 0x0064
                    && s[1] == 0xff9b
                    && s[2] == 0
                    && s[3] == 0
                    && s[4] == 0
                    && s[5] == 0
                    && embedded(s[6], s[7])) // 64:ff9b::/96 NAT64
                || (s[0] == 0x0064 && s[1] == 0xff9b && s[2] == 0x0001) // 64:ff9b:1::/48 本地 NAT64
        }
    }
}
