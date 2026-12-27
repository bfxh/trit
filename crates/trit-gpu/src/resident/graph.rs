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
#[path = "graph_init.rs"]
mod init;
#[path = "ln2.rs"]
mod ln2;
#[path = "o_ln2.rs"]
mod o_ln2;
#[path = "plan.rs"]
mod plan;
#[path = "qkv.rs"]
mod qkv;
#[cfg(not(target_arch = "wasm32"))]
#[path = "raw.rs"]
mod raw;
#[path = "w3_split.rs"]
mod w3_split;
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
    #[cfg(not(target_arch = "wasm32"))]
    pub(super) raw: Option<RefCell<raw::Raw>>,
    pub(super) full: OnceCell<Buffer>,
}
