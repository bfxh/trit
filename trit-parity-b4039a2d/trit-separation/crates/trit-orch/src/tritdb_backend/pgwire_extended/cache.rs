//! 扩展查询缓存预算：限制 prepared statement / portal 数量与总字节。

use std::net::TcpStream;

use super::{Session, error_response};

const MAX_STATEMENTS: usize = 256;
const MAX_PORTALS: usize = 256;
const MAX_CACHE_BYTES: usize = 4 << 20;

fn cached_bytes(session: &Session) -> usize {
    let statements = session.statements.values().map(String::len).sum::<usize>();
    let portals = session
        .portals
        .values()
        .map(|portal| {
            portal.sql.len()
                + portal
                    .params
                    .iter()
                    .flatten()
                    .map(String::len)
                    .sum::<usize>()
        })
        .sum::<usize>();
    statements + portals
}

pub(super) fn admit_statement(
    session: &Session,
    name: &str,
    sql: &str,
    stream: &mut TcpStream,
) -> std::io::Result<()> {
    let replaced = session.statements.get(name).map_or(0, String::len);
    let total = cached_bytes(session) - replaced + sql.len();
    if (session.statements.len() >= MAX_STATEMENTS && !session.statements.contains_key(name))
        || total > MAX_CACHE_BYTES
    {
        error_response(stream, "54000", "prepared statement cache full")?;
        return Err(std::io::Error::other("prepared statement cache full"));
    }
    Ok(())
}

pub(super) fn admit_portal(
    session: &Session,
    name: &str,
    sql: &str,
    params: &[Option<String>],
    stream: &mut TcpStream,
) -> std::io::Result<()> {
    let replaced = session.portals.get(name).map_or(0, |portal| {
        portal.sql.len()
            + portal
                .params
                .iter()
                .flatten()
                .map(String::len)
                .sum::<usize>()
    });
    let new_size = sql.len() + params.iter().flatten().map(String::len).sum::<usize>();
    let total = cached_bytes(session) - replaced + new_size;
    if (session.portals.len() >= MAX_PORTALS && !session.portals.contains_key(name))
        || total > MAX_CACHE_BYTES
    {
        error_response(stream, "54000", "portal cache full")?;
        return Err(std::io::Error::other("portal cache full"));
    }
    Ok(())
}
