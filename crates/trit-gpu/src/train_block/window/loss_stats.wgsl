@group(0) @binding(0) var<storage, read> loss: array<f32>;
@group(0) @binding(1) var<storage, read_write> acc: array<f32>;

// One thread folds the step loss written by mse into [sum, sum_sq, count, last].
@compute @workgroup_size(1)
fn acc_loss() {
    let l = loss[0];
    acc[0] = acc[0] + l;
    acc[1] = acc[1] + l * l;
    acc[2] = acc[2] + 1.0;
    acc[3] = l;
}