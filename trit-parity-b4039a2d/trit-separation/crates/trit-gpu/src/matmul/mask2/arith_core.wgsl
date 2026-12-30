// The same KW32 geometry for all four arithmetic experiments. Rust appends
// exactly one arith_plane(), one arith_dot(), and a named compute entry point.
// mask2.wgsl supplies the bindings, four shared planes, slot(), four(),
// store_row(), and Acc. Nothing here repacks an input storage buffer.
fn products4(ap0: u32, an0: u32, bp4: vec4u, bn4: vec4u) -> vec4i {
    let x = vec4u(ap0); let y = vec4u(an0);
    let pp = x & bp4; let nn = y & bn4;
    let pn = x & bn4; let np = y & bp4;
    return vec4i(countOneBits(pp)) + vec4i(countOneBits(nn))
         - vec4i(countOneBits(pn)) - vec4i(countOneBits(np));
}
fn unions2(ap0: u32, an0: u32, bp4: vec4u, bn4: vec4u) -> vec4i {
    let x = vec4u(ap0); let y = vec4u(an0);
    let pp = x & bp4; let nn = y & bn4;
    let pn = x & bn4; let np = y & bp4;
    return vec4i(countOneBits(pp | nn)) - vec4i(countOneBits(pn | np));
}

fn stage_b_arith(tile_col: u32, line: u32, w: u32, lo: u32) {
    var pos = 0u; var neg = 0u;
    if (tile_col + line < p.n && lo + w < p.words) {
        let t = (tile_col + line) * p.words + lo + w;
        pos = bp[t]; neg = bn[t];
    }
    let addr = slot(line, w);
    bmask[addr] = arith_plane(pos, neg); bsign[addr] = neg;
}

fn run_arith(wg: vec3u, id: vec3u) {
    let row0 = wg.y * 16u; let col0 = wg.x * 32u;
    let tid = id.y * 8u + id.x; let lane_word = tid & 31u;
    var s: Acc;
    for (var lo = 0u; lo < p.words; lo += 32u) {
        for (var line = tid >> 5u; line < 16u; line += 2u) {
            var pos = 0u; var neg = 0u;
            if (row0 + line < p.m && lo + lane_word < p.words) {
                let t = (row0 + line) * p.words + lo + lane_word;
                pos = ap[t]; neg = an[t];
            }
            let addr = slot(line, lane_word);
            amask[addr] = arith_plane(pos, neg); asign[addr] = neg;
            stage_b_arith(col0, line, lane_word, lo);
            stage_b_arith(col0, line + 16u, lane_word, lo);
        }
        workgroupBarrier();
        let live = min(p.words - lo, 32u);
        for (var w = 0u; w < live; w++) {
            let a = slot(id.y, w); let b = slot(id.x, w);
            let b0 = vec4u(bmask[b], bmask[b ^ ROW8], bmask[b ^ ROW16], bmask[b ^ ROW24]);
            let b1 = vec4u(bsign[b], bsign[b ^ ROW8], bsign[b ^ ROW16], bsign[b ^ ROW24]);
            s.r0 += arith_dot(amask[a], asign[a], b0, b1);
            s.r8 += arith_dot(amask[a ^ ROW8], asign[a ^ ROW8], b0, b1);
        }
        if (p.words - lo > 32u) { workgroupBarrier(); }
    }
    let r = row0 + id.y; let c = col0 + id.x;
    store_row(r, c, s.r0); store_row(r + 8u, c, s.r8);
}
