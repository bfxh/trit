# Training materials inventory (2026-11-01, accessibility actually tested)

> Policy: **only calls that actually ran are written as "verified"**; anything needing registration/login/manual approval is written as "unverified", never copying others' claims.
> Local disks: `D:` 23.7 GB free, `E:` 4.4 GB (99% full), `C:` 15.2 GB.
> ⚠️ **E: is nearly full — datasets always go under `D:/KF/trit-data/`**; before bulk runs check the disk precheck in `scripts/fetch_textures.py` (stops below 5 GB).

## A0. Text / security classification (directly usable by ternary QAT)

| Dataset | Size | License | Access (verified) | Notes |
|---|---|---|---|---|
| **UCI SMS Spam Collection** | 5,574 SMS (747 spam) | CC BY-SA 3.0 | `curl -o smsspam.zip https://archive.ics.uci.edu/static/public/228/sms+spam+collection.zip` → unzip to get `SMSSpamCollection` (`ham/spam<TAB>text`) | ✅ Actually downloaded + training readings in `docs/security/WSP-SPAM-QAT.md`; stored on the data disk at `trit-data/sms-spam/` |
| **DGA_domains_dataset** (Netlab 360 + Alexa) | 674,898 domains (25 DGA families ×13,500 + benign) | Research use (cite Cucchiarelli et al. 2021) | `curl -o dga_domains_full.csv https://raw.githubusercontent.com/chrmor/DGA_domains_dataset/master/dga_domains_full.csv` (`label,family,domain`) | ✅ Actually downloaded + training readings in `docs/research/WSP-DGA-QAT.md`; stored on the data disk at `trit-data/dga/` |

## A. Materials / textures (directly usable by N5)

| Site | Content | License | Access (verified) | Notes |
|---|---|---|---|---|
| **ambientCG** | **2,037 PBR materials** | **CC0** | `GET https://ambientcg.com/api/v2/full_json?type=Material&limit=N&include=downloadData` → `foundAssets[i].downloadFolders...fullDownloadPath`, e.g. `https://ambientcg.com/get?file=Fabric086_1K-JPG.zip` (7.7 MB) | ✅ Actually listed + got direct download links |
| **Poly Haven** | **869 textures / 521 models / 997 HDRI** | **CC0** | `GET https://api.polyhaven.com/assets?t=textures|models|hdris` (**with UA**; Python urllib's default UA gets 403) | ✅ Actually counted; for bulk download use `files/<asset_id>` to get the file table |

## B. 3D objects (geometry and appearance for S2/S3/S4)

| Dataset | Size | License | Access | Status |
|---|---|---|---|---|
| **Objaverse-XL** | **10M+ objects** (HF `size_categories: 10M<n<100M`) | ODC-By (per-object licenses vary) | HF API metadata works: `GET https://huggingface.co/api/datasets/allenai/objaverse-xl`; actual objects require official scripts (HF stores only indexes/manifests) | ✅ Metadata verified; **object-level download unverified** |
| Objaverse 1.0 | 800K+ annotated | Per-object (`license` in metadata) | `scripts/fetch_objaverse.py`: `metadata/<shard>.json.gz` + `glbs/<shard>/<uid>.glb` (HF resolve direct links) | ✅ **Object-level download verified** (20/20 + manifest); HF links are intermittently unreachable, see section F |
| Thingi10K | 10k meshes | Per-model (CC family) | GitHub `Thingi10K/Thingi10K` | Unverified |

## C. Real-scene RGB-D (prerequisite for S5 real domain)

| Dataset | Size | License | Status |
|---|---|---|---|
| ScanNet | 1,513 scans / 707 scenes | Requires registration/consent (research use) | **Unverified** (no account on this machine) |
| ARKitScenes | 5,048 sequences / 1,661 scenes (LiDAR) | Apple research license | **Unverified** |
| Hypersim | Synthetic indoor (77K frames) | Research use | **Unverified** |
| Replica | 18 high-quality scenes | Research use | **Unverified** |

## D. Route usable right now (already landed)

1. **ambientCG subset**: take a few per category (fabric/wood/metal/stone/tiles), 1K-JPG, about 8 MB/material;
   `scripts/fetch_textures.py` already has: disk precheck (stops below 5 GB), keep only Color maps, retry on failure.
2. Convert to 256² grayscale PNG (`scripts/prep_textures.py`), feed `parts-3d tex-prior --data` / `tex-gen --data`.
3. Scale accounting: full 2,037 × 8 MB ≈ **16 GB** (D: currently has 23.7 GB free, barely enough but will squeeze other data);
   suggest first taking **200 images** (≈1.6 GB) as the N5 training set, and decide whether to expand to full after verifying gains.

## E. Licenses and compliance

- ambientCG / Poly Haven are both **CC0**, commercially usable, redistributable, no attribution required (still recommended to record sources in the data manifest).
- Objaverse-XL as a whole is ODC-By, but **individual object licenses vary** (some CC-BY-NC/custom) ⇒ only take the commercially allowed subset,
  and keep each object's `license` field in the manifest.
- ScanNet/ARKitScenes/Hypersim/Replica are all **research use + registration**, and cannot go directly into commercial pipelines.

## F. Measurements: wired in and working (since 2026-10-31, retested 2026-11-01)

- **Scripts**: `scripts/fetch_textures.py` (ambientCG subset: with UA, retries, only Color, stops when disk <5 GB),
  `scripts/prep_textures.py` (convert to 256²/128² grayscale PNG, skips existing).
  Two measured pitfalls: listing with `limit=1300` gave an 8.4 MB single response and >120 s transfer ⇒ changed to **100-item paging + disk cache**;
  some assets' `downloads` field is a dict not a list ⇒ normalize before indexing (otherwise the script exits mid-way with TypeError).
  ⚠️ `fetch_textures.sh` (curl version) in the same directory is **deprecated**: under Git Bash, curl with Windows path/CRLF combinations
  silently produced 0 bytes (measured 0/8 all failed); after switching to Python 8/8, 14/14 succeeded.
- **Throughput (measured)**: single-thread about 12/min; **8 threads concurrent 149 in about 2.5 minutes** (`JOBS` parameter).
  Keeping only Color per material ≈ **1 MB**; **149 = 159 MB** raw + 8 MB PNG. **300 ≈ 320 MB** raw + 17 MB PNG (256² grayscale);
  **1,299 ≈ 1.4 GB** raw + 50 MB PNG. Under server congestion about 5–20/min; with listing cached, a rerun once saw **298/min**.
- **Trained** (128² grayscale, hid 64, lr 0.01, **fixed holdout of the first 2 images**, take first N of 300 for training):

  | Training images | 3×3 @60k | 7×7 @60k | 3×3 @100k | 7×7 @100k |
  |---|---|---|---|---|
  | 17 | 26.91 | 26.62 | — | — |
  | 147 | 28.25 | 28.33 | — | 30.32 |
  | 298 | 28.65 | 29.20 | 28.73 | **30.59** |

  ⇒ More data still helps but has flattened (3×3 from 17→298 images +1.74 dB, 147→298 only +0.40); **7×7 overtakes 3×3 from ~147 images**,
  leading by 0.55 (60k)/1.86 (100k) at 298 images. 7×7 collapses to 3.6–10.5 dB under a small-budget config (64² / hid 32 / lr 0.03 / 30k),
  where 3×3 is 27.3/27.9 at the same budget — it loses on optimization budget, not expressiveness.
- ⚠️ **Old readings are not comparable (corrected 2026-11-01)**: the earlier "149 images 29.04 / 19 images 27.74 ⇒ +1.3 dB" used the **last 2 images** as holdout,
  so the eval set changed with data volume. The current policy is a fixed holdout of the first 2 images + `--train-imgs`; only the table above counts across scales;
  after expanding the dataset new filenames may sort first, so official reruns must use `--holdout-names` to pin the eval set by filename.
- **Expanded to 1,297 images: PSNR flat** (64², patch 7, hid 64, lr 0.003, 120k steps, two seeds, pinned holdout):
  298 images **29.30** / 598 **29.23** / 981 **29.25** / 1,069 **29.38** / 1,297 **29.28**.
  On the same dataset, 240k steps → **30.25 (+1.0)**, hid 128 is ineffective ⇒ **the bottleneck is steps/depth, not data volume**.
  Also: lr 0.01 collapsed across seeds at 598 images (26.38/11.20/23.63) ⇒ use 0.003 above 300 images.
  See `GENERAL-PLAN.md` §6.22 for details.
- **Full accounting**: ambientCG 2,037 materials × 1 MB(Color) ≈ 2 GB (not 16 GB — the earlier estimate used zip size and was too high).
- `parts-3d tex-prior --data <png目录>` and `tex-gen --data <png目录>` are both wired to real materials.
  `tex-gen --data` is currently a **negative result**: it converges at 20k steps, but samples collapse into flat images (std 0.001–0.002, mean 0.15–0.20 below real),
  see `GENERAL-PLAN.md` §6.21.

## G. Objaverse object-level download (2026-11-01)

- Script: `scripts/fetch_objaverse.py [OUT] [COUNT] [SHARD] [LICENSES]`.
  Directly fetch `metadata/<shard>.json.gz` (5000 entries, about 3.6 MB) + `glbs/<shard>/<uid>.glb`,
  filter by `license` in metadata (default `cc0,by,by-sa`), verify GLB magic, write `manifest.json`.
- Measured: shard `000-000` **20/20 downloads succeeded** (4 MB total), manifest has uid/name/license/size.
- Two pitfalls:
  1. Sampling by **ascending** size grabs all ~3 KB empty-shell GLBs (valid magic, near-empty geometry) ⇒ changed to
     **skip <200 KB, take largest-first within the 15 MB cap**;
  2. When fetching large objects again **HF was entirely unreachable**: DNS returned `185.45.6.103`, both `huggingface.co` root and resolve direct links
     timed out at 15–25 s (curl 000). This is network-side, not the script; retry at another time slot, or pin a working IP with `curl --resolve`.