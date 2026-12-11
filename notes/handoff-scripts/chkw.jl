using SymJ, SymJOSR, JSON
const S = SymJOSR
R = S.load_rules(); root = joinpath(S.rules_dir(), "tests")
for l in readlines(ARGS[1])
    p = split(l, '\t'); f, id = p[3], parse(Int, p[4])
    t = only(filter(t -> t["id"] == id, JSON.parsefile(joinpath(root, f))["tests"]))
    st, u, r = S._run_problem(t["expression"], R, 30.0)
    e = S.read_osr(t["expected_result"])
    ve = try S._verify(e, u) catch err; "err" end
    println(f, " #", id, "  st=", st, "  expected-verifies=", ve)
    println("   u = ", u); println("   r = ", r); println("   e = ", e)
end
