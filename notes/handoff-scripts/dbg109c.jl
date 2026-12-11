using SymJ, SymJOSR
const S = SymJOSR
R = S.load_rules()
@syms a b c d e
@eval S begin
const _LOG = Any[]
function _int(u::Sym, depth::Int)
    depth > MAXDEPTH[] && throw(GiveUp(u, true))
    _check_deadline()
    if u.kind == SymJ.MUL
        c = FUNCS["FreeFactors"](u, X)
        isone(c) || return c * _int(FUNCS["NonfreeFactors"](u, X), depth)
    end
    SymJ.has(u, X) || return u * X
    w = _monomial_int(u)
    w === nothing || return w
    any(v -> isequal(v, u), _STACK) && throw(Cycle())
    R = _RULESET[]::RuleSet
    old = _DEPTH[]; _DEPTH[] = depth
    push!(_STACK, u)
    try
        for r in R.rules
            _check_deadline()
            v = r.rule(u)
            v === nothing || (push!(_LOG, (depth, u, _s(v), length(_TRACE[]) > 0 ? _TRACE[][end] : nothing)); return _s(v))
        end
    finally
        _DEPTH[] = old; pop!(_STACK)
    end
    _inert_int(u)
end
end
u = (a + b*asech(c*S.X))*(e*S.X^2 + d)^2/S.X^3
r = S.integrate(u, S.X; rules = R, trace = true)
ps = (S.X => Sym(0.3), a => Sym(0.7), b => Sym(1.3), c => Sym(0.5), d => Sym(0.6), e => Sym(1.1))
for (dp, w, v, rl) in S._LOG
    err = try N(subs(diff(v, S.X) - w, ps...)) catch ex; "?" end
    ok = err isa Number && abs(err) < 1e-8
    println(ok ? "ok  " : "BAD ", dp, " ", rl, "\n     u = ", w, "\n     v = ", string(v)[1:min(end,300)], ok ? "" : "\n     err = $err")
end
