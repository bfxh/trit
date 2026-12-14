//! accept 循环：串行（`serve_forever`）与有界并发（`serve_parallel`）。
//!
//! 为什么并发版要单独吃一把 `Mutex<Journal>`：账本是单写者（时钟在 `&mut self` 上），
//! 并发只能靠「读帧/回帧在网络线程、验签+合并+签名在锁内」摊开——网络 I/O 不占锁，
//! 一个半开的对端就不会把整台服务卡成串行。合并段仍然是串行的，这点不许含糊。

use super::*;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::Mutex;
use std::thread;

/// 串行接连接：`max == 0` 表示一直转到进程被中断，返回实际处理了多少个连接。
pub fn serve_forever(
    listener: &TcpListener,
    local: &mut Journal,
    mode: Mode<'_>,
    max: usize,
) -> io::Result<usize> {
    let mut done = 0usize;
    while max == 0 || done < max {
        let (mut stream, peer) = listener.accept()?;
        let outcome = handle_stream(&mut stream, local, mode)?;
        done += 1;
        println!("  ← {peer} 合并后 {} 条", outcome.canonical.len());
    }
    Ok(done)
}

/// 有界并发接连接：最多 `threads` 条连接同时在飞，合并段串行（账本单写者）。
///
/// 单条连接出错只记一行、不撂倒整台服务——运维端点被一个坏对端搞下线比不并发更糟。
pub fn serve_parallel(
    listener: &TcpListener,
    journal: &Mutex<Journal>,
    mode: Mode<'_>,
    max: usize,
    threads: usize,
) -> io::Result<usize> {
    let cap = threads.max(1);
    let done = AtomicUsize::new(0);
    let hits = &done;
    // `max` 卡的是**接进来的连接数**，不是合并成功数：并发下「成功数」要等线程跑完才知道，
    // 拿它当循环条件会让 accept 多堵一次（上一版就是这么挂住 60s 的）。
    let mut started = 0usize;
    thread::scope(|s| -> io::Result<()> {
        let mut live = Vec::with_capacity(cap);
        while max == 0 || started < max {
            let (mut stream, peer) = listener.accept()?;
            started += 1;
            live.push(s.spawn(move || handle_one(&mut stream, journal, mode, hits, peer)));
            if live.len() >= cap {
                join(live.remove(0));
            }
        }
        for h in live {
            join(h);
        }
        Ok(())
    })?;
    Ok(done.load(Ordering::Relaxed))
}

fn handle_one(
    stream: &mut TcpStream,
    journal: &Mutex<Journal>,
    mode: Mode<'_>,
    done: &AtomicUsize,
    peer: SocketAddr,
) -> io::Result<()> {
    stream.set_read_timeout(Some(std::time::Duration::from_secs(30)))?;
    stream.set_write_timeout(Some(std::time::Duration::from_secs(30)))?;
    let frame = read_frame(stream)?;
    let (out, reply) = {
        let mut local = journal
            .lock()
            .map_err(|_| io::Error::other("账本锁被毒化（上一个持有者 panic 了）"))?;
        merge_frame(&mut local, mode, &frame)?
    };
    write_frame(stream, &reply)?;
    done.fetch_add(1, Ordering::Relaxed);
    println!("  ← {peer} 合并后 {} 条", out.canonical.len());
    Ok(())
}

/// 线程收尾：panic 与 IO 错误都折成一行日志，不往上冒（一条连接不该带崩服务）。
fn join<T>(h: thread::ScopedJoinHandle<'_, io::Result<T>>) {
    match h.join() {
        Ok(Ok(_)) => {}
        Ok(Err(e)) => println!("  ! 连接失败：{e}"),
        Err(_) => println!("  ! 连接线程 panic"),
    }
}
