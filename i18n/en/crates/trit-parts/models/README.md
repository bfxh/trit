# models/ — delivered weights

`parts_id8118.tpm` is the current part-plane header delivery package (`TPM1`, 13 layers, 466,272 ternary weights, head pruned to 16 channels):

| Item | Value |
|---|---|
| File / size | `parts_id8118.tpm` / 466,272 ternary weights (head pruned to 16 channels) |
| SHA-256 | `7716ba9e819f57bc3ad0312c41f5f4bf970142e995ebe3b5f49319b600611bea` |
| Training source | This repo's `parts-train`, 12 distances (2.0–4.2) × 150 frames, 384², Adam, about 88k samples |
| Holdout (r3.6 / r3.9, 60 frames each) | id **0.8118 / 0.7653**, part IoU **0.6609 / 0.6142** |
| 3D (GT depth back-projection, 10 mm voxels) | per-part IoU **0.6397**, centroid error 30.0 mm |
| Applicability boundary | Only valid for trained assembly poses; new assemblies need retraining, and ids must be densely numbered along structure (see `docs/reference/MODEL-CARD.md`) |
| Framing band | `parts_id8118.framing` (TPF1, acceptance intervals for two statistics) |
| ⚠️ Out-of-domain behavior | On **any** image it marks 96–99% pixels as parts (in-domain only 1.7%), **no OOD rejection**; production must attach a "is this the object" gate |
| ⚠️ Rejection | **None**. Out-of-domain images get marked 96–99% parts (see model card §4c), the pipeline must add its own detection threshold |

Usage (one command: gate → part id map → optional point cloud):

```bash
# 一条命令：闸门 + id 图 (+ 点云)
parts-cli pipeline --model crates/trit-parts/models/parts_id8118.tpm   --manifest parts.json --bank crates/trit-parts/models/parts_id8118.ood   --framing crates/trit-parts/models/parts_id8118.framing   --image photo.png --out out/ [--depth d.npy --meta m.json]
#   域外 ⇒ 退出码 4；取景不可用 ⇒ 退出码 5；两者都不写输出（--force 可强制）

# 只做域外闸门（域外返回退出码 4）
parts-ood check --model crates/trit-parts/models/parts_id8118.tpm   --manifest parts.json --bank crates/trit-parts/models/parts_id8118.ood --image photo.png

# 单帧 id 图
parts-cli run --model crates/trit-parts/models/parts_id8118.tpm --image rgb.png \
              --manifest parts.json --out out/

# 部件点云（深度由外部提供；本模型不预测深度）
parts-3d infer --model crates/trit-parts/models/parts_id8118.tpm --scene <dir> --frame 0 \
               --manifest parts.json --out parts.ply
```

Metric conventions and negative results in repo root `docs/reference/MODEL-CARD.md`.