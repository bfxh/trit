@group(0) @binding(0) var<uniform> viewport: u32;

struct Vertex {
    @builtin(position) position: vec4f,
    @location(0) @interpolate(flat) rect: vec4i,
    @location(1) @interpolate(flat) clip: vec4i,
    @location(2) @interpolate(flat) shape: vec4u,
    @location(3) @interpolate(flat) color: vec4f,
}

fn halves(word: u32) -> vec2i {
    return vec2i(i32(word % 65536u), i32(word / 65536u));
}

@vertex
fn vs_main(@builtin(vertex_index) index: u32,
           @location(0) a: vec4u, @location(1) b: vec3u) -> Vertex {
    let corners = array(vec2i(0,0), vec2i(1,0), vec2i(0,1),
                        vec2i(0,1), vec2i(1,0), vec2i(1,1));
    let origin = vec2i(i32(a.x % 40000u), i32(a.x / 40000u % 40000u)) - vec2i(20000);
    let size = vec2i(i32(a.y % 4096u), i32(a.y / 4096u % 4096u));
    let kind = a.x / 40000u / 40000u;
    let radius = a.y / 4096u / 4096u;
    let rgba = vec4u(a.z % 256u, a.z / 256u % 256u, a.z / 65536u % 256u, a.z / 16777216u);
    let color = vec4f(rgba) / 255.0;
    let pixel = origin + corners[index] * size;
    let ndc = vec2f(pixel) / vec2f(halves(viewport)) * vec2f(2.0, -2.0) + vec2f(-1.0, 1.0);
    var out: Vertex;
    out.position = vec4f(ndc, 0.0, 1.0);
    out.rect = vec4i(origin, size);
    out.clip = vec4i(halves(b.y) - vec2i(32768), halves(b.z));
    out.shape = vec4u(radius, kind, a.w, b.x);
    out.color = vec4f(color.rgb * color.a, color.a);
    return out;
}

@fragment
fn fs_main(v: Vertex) -> @location(0) vec4f {
    let pixel = vec2i(v.position.xy);
    let delta = pixel - v.clip.xy;
    if any(delta < vec2i(0)) || any(delta >= v.clip.zw) { discard; }
    let size = v.rect.zw;
    let p = 2 * (pixel - v.rect.xy) + vec2i(1);
    let r = min(i32(2u * v.shape.x), min(size.x, size.y));
    let d = max(abs(p - size) - (size - vec2i(r)), vec2i(0));
    if d.x * d.x + d.y * d.y > r * r { discard; }
    if v.shape.y == 1u {
        let cell = p * vec2i(3, 5) / (2 * size);
        let bit = u32(cell.y * 3 + cell.x);
        if ((v.shape.z >> bit) & 1u) == 0u { discard; }
    }
    return v.color;
}
