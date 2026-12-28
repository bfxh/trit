use super::Qkv;
use super::{Graph, bridges, direct, epilogue, fusion, gemm, ln2, o_ln2, w3_split};
use crate::block::Block;
use std::cell::RefCell;

impl Graph {
    pub(in crate::block::resident) fn new(b: &Block<'_>) -> Self {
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
        let direct = direct::DirectAttn::new(b);
        let ln2 = ln2::FusedLn2::new(b, &scales);
        let epi = epilogue::Epilogue::new(b, &scales);
        let w3_split = epi
            .as_ref()
            .and_then(|_| w3_split::W3Split::new(b, &scales));
        let o_ln2 = epi.as_ref().and_then(|_| o_ln2::OLn2::new(b, &scales));
        let qkv_epi = fusion::QkvEpi::new(b, &scales);
        let mut g = Self {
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
            #[cfg(not(target_arch = "wasm32"))]
            raw: None,
            full: std::cell::OnceCell::new(),
        };
        #[cfg(not(target_arch = "wasm32"))]
        {
            g.raw = super::raw::Raw::new(b, &g).map(RefCell::new);
        }
        g
    }
}
