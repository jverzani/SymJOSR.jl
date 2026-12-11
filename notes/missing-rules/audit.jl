# For each problem SymJOSR leaves unevaluated: how it fails (no rule at the top, inner
# integrals left, GiveUp, Cycle), the stuck integrands, the rules applied, and the skipped
# rules whose pattern matches a stuck integrand.
using SymJ, SymJOSR, JSON; const S = SymJOSR
const R = S.load_rules(); const X = S.X
const root = joinpath(S.rules_dir(), "tests")
cache = Dict{String,Any}()
tests(f) = get!(() -> Dict(t["id"] => t for t in JSON.parsefile(joinpath(S.rules_dir(), "tests", f))["tests"]), cache, f)
# compiled patterns of the skipped rules (where the pattern itself compiles)
rawrules = Dict{String,Any}()
rulerec(f, id) = (d = get!(() -> Dict(r["id"] => r for r in JSON.parsefile(joinpath(S.rules_dir(), "rules", f))["rules"]), rawrules, f); get(d, id, nothing))
skp = Any[]
for s in R.skipped
    r = rulerec(s.file, s.id); r === nothing && continue
    sr = try SymJ.rule(S.pat(r["pattern"][2]) => (d -> true)) catch; nothing end
    push!(skp, (s, sr))
end
matches(u) = [s for (s, sr) in skp if sr !== nothing && (try sr(u) !== nothing catch; false end)]
inner(r) = (out = Sym[]; f(n) = (n isa Sym || return; n.kind == SymJ.FN && n.name === :Int ? push!(out, n.args[1]) : foreach(f, n.args); n.kind == SymJ.MUL && foreach(f, n.exps)); f(r); out)
clean(s) = replace(string(s), '\t' => ' ', '\n' => ' ')
lab(s) = string(basename(s.file), " #", s.id)
for line in eachline(ARGS[1])
    f, id = split(line, '\t'); u = S.read_osr(tests(f)[parse(Int, id)]["expression"])
    steps = S.OSRRule[]
    S._RULESET[], S._TRACE[], S._DEADLINE[] = R, steps, time() + 60
    kind, stuck = "", Sym[]
    try
        r = S._int(u, 0)
        st = inner(r)
        if length(st) == 1 && isequal(st[1], u); kind = "no-rule"; stuck = st
        elseif isempty(st); kind = "solved?"
        else kind = "inner-left"; stuck = st end
    catch e
        if e isa S.GiveUp; kind = "giveup"; push!(stuck, e.integrand isa Sym ? e.integrand : S._s(e.integrand))
        elseif e isa S.Cycle; kind = "cycle"
        elseif e isa S.TimedOut; kind = "timeout"
        else kind = "error: " * first(sprint(showerror, e), 60) end
    finally
        S._TRACE[] = nothing; empty!(S._STACK)
    end
    ms = unique(vcat([lab.(matches(s)) for s in stuck]...))
    println(join([f, id, kind, length(steps), join(unique(lab.(steps))[1:min(end, 6)], "; "),
                  join(first.(clean.(stuck), 120)[1:min(end, 3)], " | "), join(ms, "; ")], '\t')); flush(stdout)
end
