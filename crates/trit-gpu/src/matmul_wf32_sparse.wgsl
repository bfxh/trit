// 只遍历双位平面中的非零位置。最低位优先，保持 Scalar 的累加次序。
struct Params { m:u32, n:u32, k:u32, words:u32 }
@group(0) @binding(0) var<storage,read> pos:array<u32>;
@group(0) @binding(1) var<storage,read> neg:array<u32>;
@group(0) @binding(2) var<storage,read> b:array<f32>;
@group(0) @binding(3) var<storage,read_write> out:array<f32>;
@group(0) @binding(4) var<uniform> p:Params;

@compute @workgroup_size(64)
fn main(@builtin(global_invocation_id) id:vec3u){
    let i=id.x;
    if i>=p.m*p.n {return;}
    let a0=(i/p.n)*p.words;
    let b0=(i%p.n)*p.words*32u;
    var sum=0.0;
    for(var w=0u;w<p.words;w++){
        let plus=pos[a0+w];
        var bits=plus|neg[a0+w];
        while bits!=0u {
            let bit=firstTrailingBit(bits);
            let j=w*32u+bit;
            if j>=p.k {break;}
            let x=b[b0+j];
            sum+=select(-x,x,(plus&(1u<<bit))!=0u);
            bits=bits&(bits-1u);
        }
    }
    out[i]=sum;
}
