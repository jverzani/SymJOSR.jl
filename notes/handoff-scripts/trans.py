import sys,glob,collections
def load(c):
    d={}
    for f in glob.glob(f"{c}_*.tsv"):
        for l in open(f):
            p=l.rstrip("\n").split("\t")
            d[(p[0],p[1])]=(p[2],p[4] if len(p)>4 else "")
    return d
m=load("main")
for c in ("cplx","tred"):
    o=load(c); t=collections.Counter()
    ex=collections.defaultdict(list)
    for k in m:
        a,b=m[k][0],o[k][0]
        if a!=b: t[(a,b)]+=1; ex[(a,b)].append(k)
    print("==",c)
    for (a,b),n in sorted(t.items(),key=lambda x:-x[1]): print(f"  {a:>12} -> {b:<12} {n}")
    with open(f"../{c}_trans.txt","w") as out:
        for (a,b),ks in ex.items():
            for k in ks: out.write(f"{a}\t{b}\t{k[0]}\t{k[1]}\n")
# formal on main: wrong-would-be
print("main formal-confirmed:", sum(1 for v in m.values() if v[1]=="formal"))
