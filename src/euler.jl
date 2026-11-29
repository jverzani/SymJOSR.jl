# The Euler substitutions (IntegrationUtilityFunctions.m, RUBI 4.16.1), for 9.3's
#   Int[u, x] := With[{lst = FunctionOfSquareRootOfQuadratic[u, x]},
#     2 Subst[Int[lst[[1]], x], x, lst[[2]]] /; Not[FalseQ[lst]] && EqQ[lst[[3]], k]] /;
#     EulerIntegrandQ[u, x]
# for k = 1, 2, 3: u a rational function of x and sqrt(a + b x + c x^2) is integrated as a
# rational function of t, with t = sqrt(c) x + sqrt(q) (c > 0), (sqrt(q) - sqrt(a))/x
# (a > 0), or 2 c sqrt(q)/(b - sqrt(b^2 - 4 a c) + 2 c x) (otherwise). Mathematica's
# Simplify of the new integrand is cancel here (simplify is not interruptible).

_half_integer(n::Sym) = _isrational(n) && !_isinteger(n) && _isinteger(2n)
_quadratic(u::Sym, x::Sym) = FUNCS["QuadraticQ"](u, x)

# a x + b u^n (a, b free of x, n + 1/2 an integer, u quadratic): (u, n), or nothing
function _ax_bun(s::Sym, x::Sym)
    s.kind == SymJ.ADD || return nothing
    ts = _terms(s)
    length(ts) == 2 || return nothing
    for (t1, t2) in ((ts[1], ts[2]), (ts[2], ts[1]))
        m = _monomial(t1, x)
        (m !== nothing && isone(m[2])) || continue
        w = FUNCS["NonfreeFactors"](t2, x)
        w.kind == SymJ.POW && _half_integer(w.args[2]) && _quadratic(w.args[1], x) || continue
        return (w.args[1], w.args[2])
    end
    nothing
end
# (a x + b u^n)^p's p allows the substitution: not rational, or a negative integer and u
# not a binomial
_euler_p(p::Sym, u::Sym, x::Sym) = !_isrational(p) || (_isinteger(p) && _rat(p) < 0 && !FUNCS["BinomialQ"](u, x))
_base_exp(f::Sym) = f.kind == SymJ.POW ? (f.args[1], f.args[2]) : (f, SymJ.ONE)

# EulerIntegrandQ[u, x]
function _euler_integrand(u::Sym, x::Sym)
    # (a x + b u^n)^p
    if u.kind == SymJ.POW
        un = _ax_bun(u.args[1], x)
        un !== nothing && return _euler_p(u.args[2], un[1], x)
    end
    u.kind == SymJ.MUL && isone(u.num) && length(u.args) == 2 || return false
    fs = _factors(u)
    for (f, g) in ((fs[1], fs[2]), (fs[2], fs[1]))
        # v^m (a x + b u^n)^p, v = u, 2m an integer
        v, m = _base_exp(f)
        if g.kind == SymJ.POW && _isinteger(2m)
            un = _ax_bun(g.args[1], x)
            un !== nothing && isequal(un[1], v) && _euler_p(g.args[2], un[1], x) && return true
        end
        # u^n v^p, p a negative integer, n + 1/2 an integer, u and v quadratic, v not a binomial
        (b1, n), (b2, p) = _base_exp(f), _base_exp(g)
        if _isinteger(p) && _rat(p) < 0 && _half_integer(n) && _quadratic(b1, x) && _quadratic(b2, x) &&
           !FUNCS["BinomialQ"](b2, x)
            return true
        end
    end
    false
end
FUNCS["EulerIntegrandQ"] = (u, x) -> _euler_integrand(_s(u), _s(x))

# a power of a quadratic polynomial with a half-integer exponent
_sqrt_quadratic_power(u::Sym, x::Sym) = u.kind == SymJ.POW && _half_integer(u.args[2]) &&
    FUNCS["PolynomialQ"](u.args[1], x) && _eq(FUNCS["Expon"](u.args[1], x), 2)

# FunctionOfSquareRootOfQuadratic[u, v, x]: [q] when u is a rational function of x and
# sqrt(q) (q quadratic, the same in each power, v if not false); false otherwise
function _fsrq(u::Sym, v, x::Sym)
    (_atomq(u) || !has(u, x)) && return Any[v]
    if u.kind == SymJ.POW && !has(u.args[2], x)
        if _sqrt_quadratic_power(u, x)
            return v === false || isequal(u.args[1], v) ? Any[u.args[1]] : false
        end
        return _fsrq(u.args[1], v, x)
    end
    u.kind in (SymJ.MUL, SymJ.ADD) || return false
    lst = Any[v]
    for p in _parts(u)
        lst = _fsrq(p, lst[1], x)
        lst === false && return false
    end
    lst
end

# SquareRootOfQuadraticSubst[u, vv, xx, x]: the powers sqrt(q)^k as vv^k, x as xx
function _srq_subst(u::Sym, vv::Sym, xx::Sym, x::Sym)
    (_atomq(u) || !has(u, x)) && return isequal(u, x) ? xx : u
    if u.kind == SymJ.POW && !has(u.args[2], x)
        _sqrt_quadratic_power(u, x) && return vv^(2u.args[2])
        return _srq_subst(u.args[1], vv, xx, x)^u.args[2]
    end
    _map_parts(p -> _srq_subst(p, vv, xx, x), u)
end

# FunctionOfSquareRootOfQuadratic[u, x]: [the new integrand, the substitution, the case]
function _function_of_sqrt_quadratic(u::Sym, x::Sym)
    _binomial_power_form(u, x) && return false
    tmp = _fsrq(u, false, x)
    (tmp === false || tmp[1] === false) && return false
    q = tmp[1]
    C(k) = FUNCS["Coefficient"](q, x, Sym(k))
    a, b, c = C(0), C(1), C(2)
    ((_eq(a, 0) && _eq(b, 0)) || _eq(b^2 - 4a * c, 0)) && return false
    if FUNCS["PosQ"](c)
        s = FUNCS["Rt"](c, Sym(2))
        n, r = a * s + b * x + s * x^2, b + 2s * x
        return Any[cancel(_srq_subst(u, n / r, (x^2 - a) / r, x) * n / r^2), s * x + sqrt(q), Sym(2)]
    end
    if FUNCS["PosQ"](a)
        s = FUNCS["Rt"](a, Sym(2))
        n, r = c * s - b * x + s * x^2, c - x^2
        return Any[cancel(_srq_subst(u, n / r, (2s * x - b) / r, x) * n / r^2), (sqrt(q) - s) / x, Sym(1)]
    end
    s = FUNCS["Rt"](b^2 - 4a * c, Sym(2))
    r = c - x^2
    Any[cancel(-s * _srq_subst(u, -s * x / r, -(b * c + c * s + (s - b) * x^2) / (2c * r), x) * x / r^2),
        2c * sqrt(q) / (b - s + 2c * x), Sym(3)]
end
# MatchQ[u, x^m. (a + b x^n.)^p /; FreeQ[{a, b, m, n, p}, x]]: a binomial power (its own rules)
function _binomial_power_form(u::Sym, x::Sym)
    ps = Sym[]
    for f in _factors(u)
        has(f, x) || continue
        m = _monomial(f, x)
        m !== nothing && isone(m[1]) && continue          # x^m
        push!(ps, f)
    end
    length(ps) == 1 && ps[1].kind == SymJ.POW && !has(ps[1].args[2], x) || return false
    ms = _monomials(ps[1].args[1], x)
    ms !== nothing && length(ms) == 2 && haskey(ms, SymJ.ZERO) && !_eq(ms[SymJ.ZERO], 0)
end
FUNCS["FunctionOfSquareRootOfQuadratic"] = (u, x) -> _function_of_sqrt_quadratic(_s(u), _s(x))
