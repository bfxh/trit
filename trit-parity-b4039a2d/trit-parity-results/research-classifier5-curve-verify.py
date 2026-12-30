import hashlib, json, re
from itertools import product
from pathlib import Path

tmp=Path("E:/tmp/trit-parity-research-20261222")
res=Path(r"C:/Users/lbx13/Doubao/chats/2026-12-17/new-chat-1/trit-parity-b4039a2d/trit-parity-results")
text=(tmp/"rust_classify5_curve.log").read_text(encoding="utf-8")
expected=[162,162,174,192,219,239,243]
m=re.search(r"classifier_hits=\[([0-9, ]+)\] depth=(\d+)",text)
assert m, "curve line missing"
curve=[int(x) for x in m.group(1).split(",")]
assert curve==expected, curve
assert int(m.group(2))==6
xs=[]; ys=[]
for ds in product(range(3),repeat=5):
    x=0
    for i,d in enumerate(ds): x|=d<<(2*i)
    xs.append(x); ys.append(1 if sum(ds)%3==0 else 0)

def run(node,x):
    if node[0]=="leaf": return node[1]
    mask=node[1]
    return run(node[2] if (x&mask).bit_count()&1 else node[3],x)
def depth(node):
    if node[0]=="leaf": return 0
    return 1+max(depth(node[2]),depth(node[3]))

certs=[]
for line in text.splitlines():
    cm=re.search(r"depth=(\d+) hits=(\d+) certificate=(.*)$",line)
    if cm:
        d=int(cm.group(1)); h=int(cm.group(2)); tree=json.loads(cm.group(3))
        hits=sum(run(tree,x)==y for x,y in zip(xs,ys))
        dep=depth(tree)
        assert hits==h==curve[d] and dep<=d, (d,h,hits,dep)
        certs.append({"depth":d,"claimed_hits":h,"replayed_hits":hits,"tree_depth":dep,"certificate_sha256":hashlib.sha256(json.dumps(tree,separators=(",",":")).encode()).hexdigest()})
assert len(certs)==7
roots={}
for r in [1,5,21,85,341,342]:
    t=(tmp/f"curve_root_{r}.log").read_text(encoding="utf-8")
    rm=re.search(r"hits=(\d+)",t)
    roots[str(r)]=int(rm.group(1))
assert max(roots.values())==239
# C++ depth0-4 log
c04=(tmp/"curve_n5_depths0_4.log").read_text(encoding="utf-8")
assert "curve=162,162,174,192,219" in c04
out={
 "n":5,"residue":0,"exact_hit_curve":curve,
 "cost_depth_certificates":certs,
 "cxx_depth0_4_log":"research-classifier5-curve-depths0-4.log",
 "cxx_depth5_root_orbit_hits":roots,
 "cxx_depth5_all_roots_completed":True,
 "cxx_depth5_log":"research-classifier5-curve-roots-all.log",
 "rust_cli_log":"research-rust-classify5-curve.log",
 "note":"depth 5 optimum 239 comes from exhaustive C++ DP over all six color-preserving root orbits; depth 6 is exact by classifier protocol/depth-6 certificate; each Rust depth certificate independently replayed on 243 inputs"
}
(res/"research-classifier5-curve-verification.json").write_text(json.dumps(out,indent=2,ensure_ascii=False)+"\n",encoding="utf-8",newline="\n")
print(json.dumps(out,indent=2,ensure_ascii=False)[:2500])
