# runpicks.jl with the formal check: a :wrong answer that differs from the problem's
# expected answer by a constant (shown symbolically) is :verified, marked "formal"
# julia runpicks2.jl PICKS PREFIX OUT
using SymJ, SymJOSR, JSON
const S = SymJOSR
picks, prefix, out = ARGS
R = S.load_rules()
root = joinpath(S.rules_dir(), "tests")
S._run_problem(Any["Power", "x", 2], R, 30.0)
limit = parse(Float64, get(ENV, "LIMIT", "5.0"))
function formal(r::Sym, e::Sym)
    isequal(r, e) && return true
    t = expand(r - e); has(t, S.X) || return true
    t = expand(_imag_to_hyp(r) - _imag_to_hyp(e)); has(t, S.X) || return true
    t = cancel(t); has(t, S.X) || return true
    iszero(expand(diff(t, S.X)))
end

# sin(i u) = i sinh(u), cos(i u) = cosh(u), tan(i u) = i tanh(u), cot(i u) = -i coth(u),
# sec(i u) = sech(u), csc(i u) = -i csch(u), for u free of i
const _IMAG_HYP = Dict(:sin => (:sinh, 1), :cos => (:cosh, 0), :tan => (:tanh, 1),
                       :cot => (:coth, -1), :sec => (:sech, 0), :csc => (:csch, -1))
_negroot(b::Sym, e::Sym) = S._isrational(b) && S._rat(b) < 0 && S._isrational(e) && !S._isinteger(e)
_has_i(u::Sym) = !isreal(u.num) || (u.kind == SymJ.ADD && !all(isreal, u.coefs)) ||
    (u.kind == SymJ.POW && _negroot(u.args[1], u.args[2])) ||
    (u.kind == SymJ.MUL && any(((b, k),) -> _negroot(b, k), zip(u.args, u.exps))) ||
    any(_has_i, u.args) || any(_has_i, u.exps)
function _imag_to_hyp(u::Sym)
    isempty(u.args) && return u
    v = SymJ._rw_parts(_imag_to_hyp, u)
    if v.kind == SymJ.FN && haskey(_IMAG_HYP, v.name) && length(v.args) == 1
        w = expand(v.args[1] / Sym(im))
        if !_has_i(w)
            h, k = _IMAG_HYP[v.name]
            return Sym(im)^k * SymJ.apply_function(h, Sym[w])
        end
    end
    v
end

byfile = Dict{String,Vector{Int}}()
for l in readlines(picks)
    f, id = split(l, '\t'); startswith(f, prefix) && push!(get!(byfile, f, Int[]), parse(Int, id))
end
open(out, "w") do io
    for f in sort(collect(keys(byfile)))
        tests = Dict(t["id"] => t for t in JSON.parsefile(joinpath(root, f))["tests"])
        for id in byfile[f]
            t0 = time(); st, u, r = S._run_problem(tests[id]["expression"], R, limit); how = ""
            if st === :wrong && r isa Sym
                e = try S.read_osr(tests[id]["expected_result"]) catch; nothing end
                e isa Sym && (try formal(r, e) catch; false end) && (st = :verified; how = "formal")
            end
            println(io, f, "\t", id, "\t", st, "\t", round(time() - t0, digits = 3), "\t", how); flush(io)
        end
    end
end
