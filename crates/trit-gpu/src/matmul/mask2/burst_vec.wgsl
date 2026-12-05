// Same four underlying storage buffers, viewed as groups of four packed words.
// Host dispatches this module only if words % 4 == 0 (row bases aligned).
@group(0) @binding(0) var<storage,read> ap:array<vec4u>;
@group(0) @binding(1) var<storage,read> an:array<vec4u>;
@group(0) @binding(2) var<storage,read> bp:array<vec4u>;
@group(0) @binding(3) var<storage,read> bn:array<vec4u>;
fn qa(line:u32,q:u32)->Rails{let i=line*(p.words>>2u)+q;let sg=an[i];return Rails(ap[i]^sg,sg);}
fn qb(line:u32,q:u32)->Rails{let i=line*(p.words>>2u)+q;let sg=bn[i];return Rails(bp[i]^sg,sg);}
