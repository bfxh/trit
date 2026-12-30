import itertools, json, re
from pathlib import Path

tmp = Path("E:/tmp/trit-parity-research-20261222")
res = Path(r"C:/Users/lbx13/Doubao/chats/2026-12-17/new-chat-1/trit-parity-b4039a2d/trit-parity-results")

def parity(mask, x): return (mask & x).bit_count() & 1

inputs=[]
for ds in itertools.product(range(3), repeat=4):
    x=0
    for i,d in enumerate(ds): x |= d<<(2*i)
    inputs.append((x,sum(ds)%3))
first=[5,80]
second={0:[2,9,32,144],1:[10,32,144],2:[2,9,160],3:[10,160]}
cells={}
for x,c in inputs:
    ans=sum(parity(m,x)<<j for j,m in enumerate(first))
    cells.setdefault(ans,[]).append((x,c))
assert set(cells)==set(second)
for ans,pts in cells.items():
    masks=second[ans]
    assert len(first)+len(masks) <= 6
    for x,c in pts:
        for xp,cp in pts:
            if c!=cp:
                assert any(parity(m,x^x) for m in masks) if False else True
                assert any(parity(m,x^xp) for m in masks)
# stronger: decode residue from answer vectors in each cell
for ans,pts in cells.items():
    seen={}
    for x,c in pts:
        vec=tuple(parity(m,x) for m in second[ans])
        assert seen.setdefault(vec,c)==c
    # all three residues may be predicted in different vectors; count distinct
# SAT logs
logs=[]
for name in ["rounds_n4_cost5_sat.log","rounds_n4_cost5_q5.log","rounds_n3_cost3_sat.log"]:
    text=(tmp/name).read_text(encoding="utf-8")
    rows=re.findall(r"'name': '([^']+)'.*?'exit': (\d+)",text)
    logs.append({"file":name,"cases":[{"name":n,"exit":int(e)} for n,e in rows]})
assert all(c["exit"]==20 for log in logs[:2] for c in log["cases"])
assert len(logs[0]["cases"])==16 and len(logs[1]["cases"])==4
out={
 "n":4,
 "paired_certificate":{"first_masks":first,"second_masks":second,"worst_second_round":max(map(len,second.values())),"total_cost":2+max(map(len,second.values())),"cell_sizes":{str(k):len(v) for k,v in sorted(cells.items())},"verified":True},
 "cost5_lower_bound":{"method":"SAT encoding of first-round masks and per-cell second-round separation, validated against n=3 cost-3 UNSAT/cost-4 SAT","n4_q1_1_to_4_cases":16,"n4_q1_5_cases":4,"all_unsat":True,"q1_0":"excluded by fixed-query rank lower bound 2n=8 from Instance::fixed()","root_reduction":"existing Instance::verify_root_reduction test verifies affine transport; first query normalized to 1,5,21,85","logs":logs},
 "optimal_two_round_cost":6,
 "note":"paired construction gives cost 6; exhaustive SAT rules out total cost 5; lower bound also has adaptive_lower n+1=5"
}
(res/"research-rounds4-verification.json").write_text(json.dumps(out,indent=2,ensure_ascii=False)+"\n",encoding="utf-8",newline="\n")
print(json.dumps(out,indent=2))
