using SymJ, SymJOSR, JSON; const S = SymJOSR
R = S.load_rules()
for s in R.skipped
    d = Dict(r["id"] => r for r in JSON.parsefile(joinpath(S.rules_dir(), "rules", s.file))["rules"])
    r = d[s.id]
    p = try string(S.pat(r["pattern"][2])) catch; JSON.json(r["pattern"][2]) end
    println(basename(s.file), " #", s.id, "\t", replace(s.reason, '\t' => ' '), "\t", first(p, 150))
end
