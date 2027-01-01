struct Camera {
    view_proj: mat4x4<f32>,
    light: vec4<f32>,
};

@group(0) @binding(0) var<uniform> camera: Camera;

struct VertexInput {
    @location(0) position: vec3f,
    @location(1) normal: vec3f,
    @location(2) m0: vec4f,
    @location(3) m1: vec4f,
    @location(4) m2: vec4f,
    @location(5) m3: vec4f,
    @location(6) color: vec4f,
};

struct VertexOutput {
    @builtin(position) clip: vec4f,
    @location(0) normal: vec3f,
    @location(1) color: vec4f,
};

fn normal_matrix(model: mat4x4<f32>) -> mat3x3<f32> {
    let a = mat3x3<f32>(model[0].xyz, model[1].xyz, model[2].xyz);
    let c0 = cross(a[1], a[2]);
    let det = dot(a[0], c0);
    if abs(det) < 1e-8 {
        return mat3x3<f32>(vec3f(1.0, 0.0, 0.0),
                           vec3f(0.0, 1.0, 0.0),
                           vec3f(0.0, 0.0, 1.0));
    }
    let inv = 1.0 / det;
    return mat3x3<f32>(c0 * inv,
                       cross(a[2], a[0]) * inv,
                       cross(a[0], a[1]) * inv);
}

@vertex
fn vs_main(input: VertexInput) -> VertexOutput {
    let model = mat4x4<f32>(input.m0, input.m1, input.m2, input.m3);
    let world = model * vec4f(input.position, 1.0);
    var out: VertexOutput;
    out.clip = camera.view_proj * world;
    out.normal = normal_matrix(model) * input.normal;
    out.color = input.color;
    return out;
}

@fragment
fn fs_main(input: VertexOutput) -> @location(0) vec4f {
    let length_sq = dot(input.normal, input.normal);
    let safe_length = max(sqrt(length_sq), 1e-12);
    let n = select(vec3f(0.0, 1.0, 0.0), input.normal / safe_length, length_sq > 1e-12);
    let l = normalize(camera.light.xyz);
    let diffuse = max(dot(n, l), 0.0);
    let ambient = clamp(camera.light.w, 0.0, 1.0);
    let lit = ambient + (1.0 - ambient) * diffuse;
    return vec4f(input.color.rgb * lit, input.color.a);
}
