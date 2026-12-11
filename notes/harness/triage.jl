# Triage of unevaluated problems. Each is integrated again (LIMIT s, default 15) with markers
# in _int and SymJOSR.DEBUG on, and for each integrand given up on (at most 12 a problem):
# - "F" lines: the rules whose guards held at it, each with what its result does when
#   evaluated on its own (rule_outcome: ok, subint, giveup, cond (a Condition in the result
#   failed), guards, or ERR: the exception). All of cond/guards: no rule applies there.
# - "D" lines (no rule's guards held, 9.3 #1's CannotIntegrate aside): the rules whose
#   pattern matches, and the load-skipped rules that would.
# - "P" lines: the problem, its status and time.
#   julia --project triage.jl PROBLEMS.tsv OUT.tsv      (PROBLEMS: file \t id; resumes)
# Summary: python3 trisum.py OUT.tsv ... Run at most 2 at a time (split PROBLEMS).
using SymJ, SymJOSR, JSON
const S = SymJOSR
R = S.load_rules(); root = joinpath(S.rules_dir(), "tests")
const LIMIT = parse(Float64, get(ENV, "LIMIT", "15"))

# _int with markers: where it starts trying rules, where it gives up
src = read(joinpath(pkgdir(S), "src", "integration.jl"), String)
for (a, b) in ("    deact = nothing" => "    Main.mark_enter(depth)\n    deact = nothing",
               "    if isequal(v, u)\n        sub >= pos && push!(st.failed, u)" =>
               "    if isequal(v, u)\n        Main.mark_fail(u, depth)\n        sub >= pos && push!(st.failed, u)",
               "    catch err\n        (err isa GiveUp && !err.limit && !isequal(v, u)" =>
               "    catch err\n        Main.mark_giveup(u, depth, err)\n        (err isa GiveUp && !err.limit && !isequal(v, u)")
    occursin(a, src) || error("hook point not found: $(repr(a))")
    global src = replace(src, a => b)
end
i0 = findfirst("function _int(u::Sym, depth::Int)", src)[1]
Core.eval(S, Meta.parse(src, i0)[1])

const FAILED = Sym[]
const MARK = Ref(false)          # markers only during the main integration, not rule_outcome's
mark_enter(depth) = MARK[] && println("@@ENTER ", depth)
mark_fail(u, depth) = MARK[] && (push!(FAILED, u); println("@@FAIL ", depth, " ", length(FAILED)))
mark_giveup(u, depth, err) = MARK[] && err isa S.GiveUp && !err.limit && (push!(FAILED, u); println("@@FAIL ", depth, " ", length(FAILED)))

const CATCHALL = ("9-miscellaneous/9.3-Miscellaneous-integration-rules.json", 1)
short(f, id) = string(first(split(basename(f), '-')), "#", id)

# the load-skipped rules, as pattern-only matchers
skipped = Any[]
for s in R.skipped
    try
        d = JSON.parsefile(joinpath(S.rules_dir(), "rules", s.file))
        r = only(filter(r -> r["id"] == s.id, d["rules"]))
        push!(skipped, (short(s.file, s.id), SymJ.rule(S.pat(r["pattern"][2]) => (b -> nothing)), s.reason))
    catch
    end
end
println(stderr, "skipped rules as matchers: ", length(skipped), " of ", length(R.skipped))
pmatch(rule, u) = !SymJ._quickfail(rule.lhs.node, u) &&
    (f = Ref(false); SymJ._pm(rule.lhs.node, u, SymJ._Binds(), SymJ._gdone(B -> (f[] = true; true))); f[])

# what rule r's result does on w, evaluated on its own (5 s): ok, subint (an integral left),
# giveup (Unintegrable below), guards (they fail this time), nomatch, or the exception
function rule_outcome(r, w)
    al = [Symbol(a) => Symbol(b) for (a, b) in S._slot_aliases(r.pattern[2], r.constraints)]
    out = Ref("nomatch")
    f = function (d)
        d = Dict{Symbol,Any}(d)
        for (a, b) in al
            d[a] = d[b]
        end
        c = S.Ctx(d, 0)
        out[] = try
            if !S.guards_hold(r.constraints, c)
                "guards"
            else
                v = S.ev(r.result, c)
                v isa Sym ? (S._has_int(v) ? "subint" : "ok") : v isa Number ? "ok" : v isa S.RuleFailed ? "cond" : "nonsym:" * string(typeof(v))
            end
        catch err
            err isa InterruptException && rethrow()
            err isa S.GiveUp ? (err.limit ? "limit" : "giveup") : S._timedout(err) ? "timeout" :
                "ERR:" * replace(first(first(split(sprint(showerror, err), '\n')), 120), '\t' => ' ')
        end
        true
    end
    rr = SymJ.rule(r.rule.lhs => f)
    try
        Base.ScopedValues.with(() -> S._limited(() -> rr(w), 5.0), S._CALL => S._new_call(R, nothing, 5.0))
    catch err
        out[] == "nomatch" && (out[] = S._timedout(err) ? "timeout" : "matcherr")
    end
    out[]
end

function heads!(out, e::Sym)
    e.kind == SymJ.FN && push!(out, string(e.name))
    if e.kind == SymJ.POW
        has(e.args[1], S.X) && !S._isinteger(e.args[2]) && push!(out, "^frac")
        has(e.args[2], S.X) && push!(out, "^x")
    elseif e.kind == SymJ.MUL
        for (b, k) in zip(e.args, e.exps)
            has(b, S.X) && !S._isinteger(k) && push!(out, "^frac")
            has(k, S.X) && push!(out, "^x")
        end
    end
    foreach(a -> heads!(out, a), e.args); foreach(a -> heads!(out, a), e.exps)
    out
end
sig(u) = (h = sort!(collect(heads!(Set{String}(), u))); isempty(h) ? "rational" : join(h, ","))

done = Set{Tuple{String,Int}}()
isfile(ARGS[2]) && for l in readlines(ARGS[2])
    p = split(l, '\t'); p[1] == "P" && push!(done, (String(p[2]), parse(Int, p[3])))
end
probs = [(String(f), parse(Int, i)) for (f, i) in split.(readlines(ARGS[1]), '\t')]
logf = tempname()
open(ARGS[2], "a") do io
    for (f, id) in probs
        (f, id) in done && continue
        t = only(filter(t -> t["id"] == id, JSON.parsefile(joinpath(root, f))["tests"]))
        u = S.read_osr(t["expression"])
        empty!(FAILED)
        S.DEBUG[] = true; MARK[] = true
        t0 = time()
        st = :unevaluated
        open(logf, "w") do lio
            redirect_stdout(lio) do
                try
                    r = Base.ScopedValues.with(() -> S._limited(() -> S._int(u, 0), LIMIT), S._CALL => S._new_call(R, nothing, LIMIT))
                    st = (r === nothing || S._has_int(r)) ? :unevaluated : :evaluated
                catch err
                    st = S._timedout(err) ? :timeout : err isa S.GiveUp || err isa S.Cycle ? :unevaluated : :error
                end
            end
        end
        S.DEBUG[] = false; MARK[] = false
        secs = round(time() - t0, digits = 2)
        # each FAIL at depth k: the rules whose guards held at depth k since its ENTER
        tried = Dict{Int,Vector{Tuple{String,Int}}}(); unint = Dict{Int,Int}(); fails = Tuple{Int,Int,Bool,Vector{Tuple{String,Int}}}[]
        for l in eachline(logf)
            if startswith(l, "@@ENTER ")
                k = parse(Int, l[9:end]); tried[k] = Tuple{String,Int}[]; unint[k] = 0
            elseif startswith(l, "@@FAIL ")
                k, j = parse.(Int, split(l)[2:3])
                push!(fails, (k, j, get(unint, k, 0) > 0, unique(get(tried, k, Tuple{String,Int}[]))))
            else
                m = match(r"^\s*\[(\d+)\] (.*) #(\d+)$", l)
                m === nothing && continue
                k = parse(Int, m[1]); fl = String(m[2]); rid = parse(Int, m[3])
                (fl, rid) == CATCHALL && continue
                if occursin("9.3-Misc", fl) && rid in (4, 5)
                    unint[k] = get(unint, k, 0) + 1     # RUBI's own Unintegrable forms
                else
                    push!(get!(tried, k, Tuple{String,Int}[]), (fl, rid))
                end
            end
        end
        seen = Set{Sym}()
        nfail = 0
        for (k, j, isun, tr) in fails
            w = FAILED[j]
            w in seen && continue
            push!(seen, w); nfail += 1
            nfail > 12 && break
            if isempty(tr)                          # a dead end
                ix = R.index; hm = S._head_mask(w, ix.bits)
                ms = String[]
                for (i, r) in enumerate(R.rules)
                    (r.file, r.id) == CATCHALL && continue
                    S._may_match(ix, i, hm) || continue
                    (try S._pattern_matches(r, w) catch; false end) && push!(ms, short(r.file, r.id))
                end
                sk = [s[1] for s in skipped if (try pmatch(s[2], w) catch; false end)]
                cls = isun ? "U" : isempty(ms) ? "A" : "B"
                println(io, join(("D", f, id, k, cls, length(ms), join(first(ms, 8), " "), join(sk, " "), sig(w), first(string(w), 300)), '\t'))
            else                                    # rules applied: what their results did
                outs = String[]
                for (fl, rid) in first(tr, 6)
                    r = R.rules[findfirst(q -> q.file == fl && q.id == rid, R.rules)]
                    push!(outs, short(fl, rid) * "=" * rule_outcome(r, w))
                end
                println(io, join(("F", f, id, k, length(tr), join(outs, " | "), sig(w), first(string(w), 300)), '\t'))
            end
        end
        println(io, join(("P", f, id, st, secs, nfail), '\t')); flush(io)
    end
end
