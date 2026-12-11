# Every rule application of one test problem, each checked with the checker's _verify, to find
# the first wrong step (the lowest "BAD" line whose sub-steps are all "ok").
#   julia --project dbgsteps.jl FILE ID      FILE relative to the OSR tests directory
# It re-evaluates SymJOSR._int with a line after each successful rule that logs (depth, integrand,
# result, rule), so it follows the current _int. ENV["PATCH"]: a file to include after loading
# the rules, to try a change to one rule (R.rules[i] = S._mkrule(file, edited_rule_dict)).
using SymJ, SymJOSR, JSON
const S = SymJOSR
R = S.load_rules(); root = joinpath(S.rules_dir(), "tests")
get(ENV, "PATCH", "") == "" || include(ENV["PATCH"])
src = read(joinpath(pkgdir(S), "src", "integration.jl"), String)
i0 = findfirst("function _int(u::Sym, depth::Int)", src)[1]
expr, _ = Meta.parse(src, i0)
const LOG = Any[]
function addlog!(e)
    e isa Expr || return e
    if e.head == :(=) && e.args[1] == :w && e.args[2] == :(_s(w))
        return Expr(:block, e, :(push!(Main.LOG, (depth, u, w, r))))
    end
    Expr(e.head, map(addlog!, e.args)...)
end
Core.eval(S, addlog!(expr))
f, id = ARGS[1], parse(Int, ARGS[2])
t = only(filter(t -> t["id"] == id, JSON.parsefile(joinpath(root, f))["tests"]))
u = S.read_osr(t["expression"])
st = S._new_call(R, S.OSRRule[], 60.0)
r = Base.ScopedValues.with(() -> S._int(u, 0), S._CALL => st)
for (dp, w, v, rl) in LOG
    ok = try S._verify(v, w) catch ex; "err" end
    println(ok === true ? "ok  " : "BAD ", dp, " ", rl, "\n     u = ", first(string(w), 250), "\n     v = ", first(string(v), 300))
end
