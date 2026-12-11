# like timing.jl, but resumes: problems already in OUT are skipped, new lines appended
using SymJ, SymJOSR, JSON
const S = SymJOSR
R = S.load_rules(); root = joinpath(S.rules_dir(), "tests")
probs = [(String(f), parse(Int, i)) for (f, i) in split.(readlines(ARGS[1]), '\t')]
done = Set{Tuple{String,Int}}()
isfile(ARGS[2]) && for l in readlines(ARGS[2])
    startswith(l, "#") && continue; p = split(l, '\t'); length(p) >= 2 && push!(done, (String(p[1]), parse(Int, p[2])))
end
cache = Dict{String,Any}()
S._run_problem(Any["Power", "x", 2], R, 30.0)
open(ARGS[2], "a") do io
    println(io, "#start"); flush(io)
    for (f, i) in probs
        (f, i) in done && continue
        println(io, "#next\t", f, "\t", i); flush(io)
        t = only(filter(t -> t["id"] == i, get!(() -> JSON.parsefile(joinpath(root, f))["tests"], cache, f)))
        t0 = time(); st, u, r = S._run_problem(t["expression"], R, parse(Float64, get(ENV, "LIMIT", "5")); expected = t["expected_result"])
        println(io, f, "\t", i, "\t", st, "\t", round(time() - t0, digits = 3), "\t", r === nothing ? "" : string(r)); flush(io)
    end
end
