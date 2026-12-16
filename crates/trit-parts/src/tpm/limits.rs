//! TPM1 头部声明的上界：层数与通道/卷积核，必须在分配 `Vec` 之前拒绝。

const MAX_LAYERS: usize = 1024;
const MAX_CH: u32 = 4096;
const MAX_KK: u32 = 15;

pub(super) fn layers(n: usize) -> Result<(), String> {
    if n == 0 {
        return Err("TPM1 层数为 0".into());
    }
    if n > MAX_LAYERS {
        return Err(format!("TPM1 层数 {n} 超过上限 {MAX_LAYERS}"));
    }
    Ok(())
}

pub(super) fn dims(cin: u32, cout: u32, kk: u32) -> Result<(), String> {
    if cin == 0 || cin > MAX_CH {
        return Err(format!("TPM1 cin={cin} 越界（1..={MAX_CH}）"));
    }
    if cout == 0 || cout > MAX_CH {
        return Err(format!("TPM1 cout={cout} 越界（1..={MAX_CH}）"));
    }
    if kk == 0 || kk > MAX_KK {
        return Err(format!("TPM1 kk={kk} 越界（1..={MAX_KK}）"));
    }
    Ok(())
}
