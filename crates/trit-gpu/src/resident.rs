use super::{Block, Params};
use wgpu::{Buffer, CommandEncoder};
#[path = "resident/graph.rs"]
mod graph;
#[path = "resident/infer.rs"]
mod infer;
#[path = "resident/io.rs"]
mod io;
#[path = "resident/poll.rs"]
mod poll;
pub(crate) use graph::Graph;
impl Block<'_> {
    pub fn infer(&self, x: &[f32], p: &Params) -> Vec<f32> {
        self.resident(x, p, false)
            .map(|mut v| v.pop().unwrap())
            .unwrap_or_else(|| self.forward_impl(x, p, None).y)
    }
    fn resident(&self, x: &[f32], p: &Params, tape: bool) -> Option<Vec<Vec<f32>>> {
        self.resident_into(x, p, tape, None)
    }
    pub(super) fn graph_scales(&self) -> &[Buffer] {
        self.graph.get_or_init(|| Graph::new(self)).scales()
    }
    pub(super) fn encode_graph(
        &self,
        enc: &mut CommandEncoder,
        weights: [(&Buffer, &Buffer); 6],
        tape: bool,
        keep: bool,
    ) {
        let graph = self.graph.get_or_init(|| Graph::new(self));
        if !keep {
            graph.invalidate();
        }
        graph.encode_graph(enc, self, weights, tape);
        self.fresh.set(0b111111);
    }
}
