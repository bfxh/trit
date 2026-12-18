//! 合并 target：存储格式、量化格式与 artifact/shard/wire 回归。

#[path = "../artifact_shard.rs"]
mod artifact_shard;
#[path = "../block_index.rs"]
mod block_index;
#[path = "../gguf_audit.rs"]
mod gguf_audit;
#[path = "../gguf_cli.rs"]
mod gguf_cli;
#[path = "../gptq.rs"]
mod gptq;
#[path = "../gptq_bits.rs"]
mod gptq_bits;
#[path = "../gptq_group.rs"]
mod gptq_group;
#[path = "../join_artifact_path.rs"]
mod join_artifact_path;
#[path = "../safetensors.rs"]
mod safetensors;
#[path = "../safetensors_bias.rs"]
mod safetensors_bias;
#[path = "../shard.rs"]
mod shard;
#[path = "../wire.rs"]
mod wire;
#[path = "../wsp2.rs"]
mod wsp2;
#[path = "../wsp2_extra.rs"]
mod wsp2_extra;
#[path = "../wsp2_index_geom.rs"]
mod wsp2_index_geom;
