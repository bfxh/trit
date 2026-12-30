//! DCN 模型加载：外部声明的通道/膨胀/输入构成先对账上限，再调用 `Conv::new`。

use crate::tconv::Conv;
use crate::tconv::io::{MAX_CH, MAX_DIL};

use super::DepthNet;

pub(super) fn load(path: &std::path::Path) -> Result<DepthNet, String> {
    let txt = std::fs::read_to_string(path).map_err(|e| format!("{}: {e}", path.display()))?;
    let mut it = txt.split_whitespace();
    let tag = it.next();
    if !matches!(
        tag,
        Some("DCN1") | Some("DCN2") | Some("DCN3") | Some("DCN4")
    ) {
        return Err(format!("{}: 不是 DCN1/DCN2/DCN3/DCN4", path.display()));
    }
    let med: f32 = it.next().and_then(|x| x.parse().ok()).ok_or("缺 med")?;
    let iqr: f32 = it.next().and_then(|x| x.parse().ok()).ok_or("缺 iqr")?;
    let tern: bool = it.next().and_then(|x| x.parse::<u8>().ok()).unwrap_or(1) != 0;
    let out_b: f32 = if matches!(tag, Some("DCN2") | Some("DCN3") | Some("DCN4")) {
        it.next().and_then(|x| x.parse().ok()).ok_or("缺 out_b")?
    } else {
        0.0
    };
    // DCN3 起存膨胀率：不存会让推理按 dil=1 跑，与训练（dil=2）不是同一个函数。
    let dil: usize = if matches!(tag, Some("DCN3") | Some("DCN4")) {
        it.next().and_then(|x| x.parse().ok()).ok_or("缺 dil")?
    } else {
        1
    };
    if !(1..=MAX_DIL).contains(&dil) {
        return Err(format!("dil {dil} 超出 1..={MAX_DIL}"));
    }
    // DCN4 起存输入构成；老格式按「多出来的通道都是 pyr」推。
    let (mut pyr, mut ppyr) = (0usize, 0usize);
    if tag == Some("DCN4") {
        pyr = it.next().and_then(|x| x.parse().ok()).ok_or("缺 pyr")?;
        ppyr = it.next().and_then(|x| x.parse().ok()).ok_or("缺 ppyr")?;
        if pyr > MAX_CH || ppyr > MAX_CH {
            return Err(format!("pyr/ppyr 超出上限 {MAX_CH}"));
        }
    }
    let mut convs = Vec::new();
    for _ in 0..3 {
        let cin: usize = it.next().ok_or("缺 cin")?.parse().map_err(|_| "cin")?;
        let cout: usize = it.next().ok_or("缺 cout")?.parse().map_err(|_| "cout")?;
        if !(1..=MAX_CH).contains(&cin) || !(1..=MAX_CH).contains(&cout) {
            return Err(format!("通道数超出 1..={MAX_CH}"));
        }
        let mut c = Conv::new(cin, cout, 1);
        for v in c.w.iter_mut() {
            *v = it.next().and_then(|x| x.parse().ok()).ok_or("缺 w")?;
        }
        for v in c.b.iter_mut() {
            *v = it.next().and_then(|x| x.parse().ok()).ok_or("缺 b")?;
        }
        for v in c.scale.iter_mut() {
            *v = it.next().and_then(|x| x.parse().ok()).ok_or("缺 scale")?;
        }
        convs.push(c);
    }
    let mut c1 = convs[0].clone();
    let mut c2 = convs[1].clone();
    c1.ternary = tern;
    c2.ternary = tern;
    let mut c3 = convs[2].clone();
    c3.ternary = false; // 与 new() 一致：输出层是线性 f32
    if tag != Some("DCN4") {
        // 老格式没有输入构成字段：多出来的通道按 pyr（局部低通）算。
        pyr = c1.cin.saturating_sub(3) / 3;
    }
    let mut net = DepthNet {
        c1,
        c2,
        c3,
        out_b,
        med,
        iqr,
        pyr,
        ppyr,
    };
    net.set_dilation(dil);
    Ok(net)
}
