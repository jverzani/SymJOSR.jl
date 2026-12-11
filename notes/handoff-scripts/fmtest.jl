using SymJ, SymJOSR, JSON
const S = SymJOSR
R = S.load_rules(); root = joinpath(S.rules_dir(), "tests")
for l in readlines(ARGS[1])
    p = split(l, '\t'); f, id = p[3], parse(Int, p[4])
    t = only(filter(t -> t["id"] == id, JSON.parsefile(joinpath(root, f))["tests"]))
    st, u, r = S._run_problem(t["expression"], R, 30.0; expected = t["expected_result"])
    e = S.read_osr(t["expected_result"])
    fm = r isa Sym ? (try S._formal_match(r, e) catch; false end) : missing
    cd = r isa Sym ? (try S._const_diff(r, e, u) catch err; string(err)[1:60] end) : missing
    println(rpad(string(st), 12), " formal=", fm, " constdiff=", cd, "  ", f[1:30], " #", id)
end
