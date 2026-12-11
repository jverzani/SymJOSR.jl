# summary of triage output: per problem, its frontier (integrands where no rule really applied)
import sys, collections
P, F, D = {}, collections.defaultdict(list), collections.defaultdict(list)
for fn in sys.argv[1:]:
    for l in open(fn):
        p = l.rstrip('\n').split('\t')
        if p[0] == 'P': P[(p[1], p[2])] = p[3:]
        elif p[0] == 'F': F[(p[1], p[2])].append(p[3:])
        elif p[0] == 'D': D[(p[1], p[2])].append(p[3:])
print('problems', len(P), collections.Counter(v[0] for v in P.values()))
DEADOUT = {'cond', 'guards', 'nomatch', 'matcherr'}
errs = collections.Counter(); errex = {}
front_sig = collections.Counter(); front_rules = collections.Counter(); skip = collections.Counter()
cls = collections.Counter(); probs_err = set(); probs_front = collections.defaultdict(set)
for k in P:
    for depth, n, outs, sig, w in F[k]:
        oo = [o.rsplit('=', 1) for o in outs.split(' | ')]
        for r, o in oo:
            if o.startswith('ERR') or o.startswith('nonsym') or o == 'timeout':
                key = (r, o[:110]); errs[key] += 1; errex.setdefault(key, (k, w[:150])); probs_err.add(k)
        if all(o in DEADOUT for r, o in oo):
            cls['F-dead'] += 1; front_sig[sig] += 1; probs_front[sig].add(k)
            for r, o in oo: front_rules[r] += 1
    for depth, c, n, ms, sk, sig, w in D[k]:
        cls['D-' + c] += 1; front_sig[sig] += 1; probs_front[sig].add(k)
        for s in sk.split(): skip[s] += 1
        for r in ms.split(): front_rules[r] += 1
print('\nfrontier integrands by class', dict(cls))
print('\n== rule results that threw (rule, outcome): count; problems with any:', len(probs_err))
for (r, o), n in errs.most_common(25): print(f'{n:5d}  {r:12s} {o}\n         e.g. {errex[(r,o)][0][0].split("/")[-1]} #{errex[(r,o)][0][1]}: {errex[(r,o)][1]}')
print('\n== frontier shapes (integrand function heads): integrands, problems')
for s, n in front_sig.most_common(30): print(f'{n:5d} {len(probs_front[s]):4d}  {s}')
print('\n== rules whose pattern matched / guards passed at frontier integrands (most frequent)')
for r, n in front_rules.most_common(20): print(f'{n:5d}  {r}')
print('\n== skipped-at-load rules matching dead ends')
for r, n in skip.most_common(): print(f'{n:5d}  {r}')
