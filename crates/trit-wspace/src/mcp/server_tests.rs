//! `server` 的单元测试：只给内存传输，证明循环不认识 stdio。

use super::*;

/// 内存来源：按顺序吐出预置帧，吐完就 EOF。
struct MemorySource(Vec<Frame>);

impl FrameSource for MemorySource {
    fn read_frame(&mut self) -> io::Result<Frame> {
        if self.0.is_empty() {
            return Ok(Frame::Eof);
        }
        Ok(self.0.remove(0))
    }
}

/// 内存去向：把每帧原样收进 `Vec<String>`。
#[derive(Clone, Default)]
struct MemorySink(Arc<Mutex<Vec<String>>>);

impl FrameSink for MemorySink {
    fn write_frame(&mut self, payload: &[u8]) -> io::Result<()> {
        let text = String::from_utf8(payload.to_vec())
            .map_err(|error| io::Error::new(io::ErrorKind::InvalidData, error))?;
        self.0.lock().expect("sink").push(text);
        Ok(())
    }
}

impl MemorySink {
    fn frames(&self) -> Vec<Value> {
        let frames = self.0.lock().expect("sink");
        frames
            .iter()
            .map(|text| serde_json::from_str(text).expect("JSON-RPC 帧"))
            .collect()
    }
}

#[test]
fn serve_frames_only_needs_source_and_sink() {
    let source = MemorySource(vec![
        Frame::Data(r#"{"jsonrpc":"2.0","id":1,"method":"initialize"}"#.to_string()),
        Frame::Data(String::new()),
        Frame::Data(r#"{"jsonrpc":"2.0","id":2,"method":"tools/list"}"#.to_string()),
    ]);
    let sink = MemorySink::default();
    serve_frames(source, sink.clone()).expect("serve");

    let frames = sink.frames();
    assert_eq!(frames.len(), 2, "空行不产生响应");
    assert_eq!(frames[0]["id"], 1);
    assert_eq!(frames[1]["id"], 2);
    assert_eq!(
        frames[1]["result"]["tools"]
            .as_array()
            .expect("tools")
            .len(),
        22
    );
}

#[test]
fn concurrent_frames_keep_every_id() {
    let input: Vec<Frame> = (0..8)
        .map(|index| {
            Frame::Data(format!(
                r#"{{"jsonrpc":"2.0","id":{index},"method":"tools/list"}}"#
            ))
        })
        .collect();
    let sink = MemorySink::default();
    serve_frames_concurrent(MemorySource(input), sink.clone(), 4).expect("serve");

    let mut ids: Vec<i64> = sink
        .frames()
        .iter()
        .map(|frame| frame["id"].as_i64().expect("id"))
        .collect();
    ids.sort_unstable();
    assert_eq!(ids, (0..8).collect::<Vec<_>>());
}
