// Odd row strides have no implicit pad. Gather only existing words; zero fill the rest.
@group(0) @binding(0) var<storage,read> ap:array<u32>;
@group(0) @binding(1) var<storage,read> an:array<u32>;
@group(0) @binding(2) var<storage,read> bp:array<u32>;
@group(0) @binding(3) var<storage,read> bn:array<u32>;
fn qa(line:u32,q:u32)->Rails{
    var pos=vec4u(0u);var sg=vec4u(0u);let w=q*4u;let base=line*p.words;
    for(var j=0u;j<4u;j++){if(w+j<p.words){pos[j]=ap[base+w+j];sg[j]=an[base+w+j];}}
    return Rails(pos^sg,sg);
}
fn qb(line:u32,q:u32)->Rails{
    var pos=vec4u(0u);var sg=vec4u(0u);let w=q*4u;let base=line*p.words;
    for(var j=0u;j<4u;j++){if(w+j<p.words){pos[j]=bp[base+w+j];sg[j]=bn[base+w+j];}}
    return Rails(pos^sg,sg);
}
