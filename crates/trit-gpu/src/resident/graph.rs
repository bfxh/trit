//! 常驻前向图桥接：QKV 合并布局变换、残余/head bridge；`steps[i]` 分存写/弃 `saved` 绑定。
#[path = "graph_api.rs"]
mod api;
#[path = "bridges.rs"]
mod bridges;
#[path = "cache.rs"]
mod cache;
#[path = "direct.rs"]
mod direct;
#[path = "epilogue.rs"]
mod epilogue;
#[path = "fusion.rs"]
mod fusion;
#[path = "gemm.rs"]
mod gemm;
#[path = "ln2.rs"]
mod ln2;
#[path = "o_ln2.rs"]
mod o_ln2;
#[path = "plan.rs"]
mod plan;
#[path = "qkv.rs"]
mod qkv;
#[path = "w3_split.rs"]
mod w3_split;
use crate::block::Block;
use direct::DirectAttn;
use epilogue::Epilogue;
use ln2::FusedLn2;
use qkv::Qkv;
use std::cell::{OnceCell, RefCell};
use wgpu::Buffer;
pub(crate) struct Graph {
    pipe: wgpu::ComputePipeline,
    gemm: wgpu::ComputePipeline,
    epi: Option<Epilogue>,
    qkv_epi: Option<fusion::QkvEpi>,
    w3_split: Option<w3_split::W3Split>,
    o_ln2: Option<o_ln2::OLn2>,
    qkv: Qkv,
    steps: [(wgpu::BindGroup, wgpu::BindGroup, u32); 4],
    direct: Option<DirectAttn>,
    ln2: Option<FusedLn2>,
    scales: Vec<Buffer>,
    cached: RefCell<Vec<Vec<f32>>>,
    pub(super) full: OnceCell<Buffer>,
}
impl Graph {
    pub(super) fn new(b: &Block<'_>) -> Self {
        let dev = b.gpu.device();
        let scales: Vec<_> = b
            .proj
            .iter()
            .map(|s| {
                dev.create_buffer(&wgpu::BufferDescriptor {
                    label: Some("row-scale"),
                    size: (s.shape.0 * 4) as u64,
                    usage: wgpu::BufferUsages::STORAGE | wgpu::BufferUsages::COPY_DST,
                    mapped_at_creation: false,
                })
            })
            .collect();
        let qkv = Qkv::new(b, &scales);
        let (pipe, steps) = bridges::build(b, &scales);
        let direct = DirectAttn::new(b);
        let ln2 = FusedLn2::new(b, &scales);
        let epi = Epilogue::new(b, &scales);
        let w3_split = epi
            .as_ref()
            .and_then(|_| w3_split::W3Split::new(b, &scales));
        let o_ln2 = epi.as_ref().and_then(|_| o_ln2::OLn2::new(b, &scales));
        let qkv_epi = fusion::QkvEpi::new(b, &scales);
        Self {
            pipe,
            gemm: gemm::pipeline(b.gpu),
            epi,
            qkv_epi,
            w3_split,
            o_ln2,
            qkv,
            steps,
            direct,
            ln2,
            scales,
            cached: RefCell::new((0..10).map(|_| Vec::new()).collect()),
            full: OnceCell::new(),
        }
    }
}
