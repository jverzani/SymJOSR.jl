# An index of the rules by the function heads their patterns need, so that _int tries only
# the rules that can match. A typical integrand is matched against ~6,500 of the 7,300
# rules' patterns (SymJ's _quickfail passes ~90% of them), of which ~120 match: about half
# of integration time went to the failed matches. (This is the idea of e-matching's
# indexes, egg's and Metatheory's, without the e-graph.)
#
# A rule's mask has a bit for each function (sin, log, asech, …) its pattern can match only
# if the integrand has it, read from SymJ's compiled pattern (_PNode): a function node
# needs its name and what its arguments need, a power what its base and exponent need, a
# product what all its parts need, and a sum what its parts need, except the terms that
# can be absent (~!b * t, with b = 0: the condition of SymJ's _quickfail). Literals are
# compared structurally (SymJ's _eq), so a literal part needs every function in it. A
# slot, or a function slot (~f)(…), needs nothing itself. The rules are tried in their
# order, as before: the index only skips rules whose patterns can't match.

struct RuleIndex
    bits::Dict{Symbol,Int}        # function name => bit
    masks::Vector{UInt128}        # rule i's needed functions
    inert::BitVector              # rule i's pattern has RUBI's inert trig functions (sin, ...)
end

# RUBI's inert trig functions (lower case) are those of an integrand it has deactivated
# (4.1.0.1: Int[u] := Int[DeactivateTrig[u, x]] /; FunctionOfTrigOfLinearQ[u, x]); here they
# are the ordinary ones, so a rule with them in its pattern is tried only on such an
# integrand. Otherwise 4.1.0.2 #16, Int[(a sec)^m (b tan)^n] with b not in its FreeQ,
# takes x^2 sec(x) tan(x) with b = x^2 and gives sec(x) (5.5.2 #30: Int[asec(a + b x)^2]).
const _INERT_TRIG = ("sin", "cos", "tan", "cot", "sec", "csc")
_has_inert(p) = p isa AbstractVector && !isempty(p) &&
    ((p[1] isa AbstractString && p[1] in _INERT_TRIG) || any(_has_inert, @view p[2:end]))
_inert_pattern(r) = (p = r.pattern; p isa AbstractVector && length(p) >= 2 && _has_inert(p[2]))

const _PNodeT = SymJ._PNode
_pnode_heads!(out::Set{Symbol}, s::Sym) = (s.kind == SymJ.FN && push!(out, s.name);
    foreach(a -> _pnode_heads!(out, a), s.args); foreach(a -> _pnode_heads!(out, a), s.exps); out)

# the function names a pattern node can match only in a subject that has them
function _needed_heads!(out::Set{Symbol}, p::_PNodeT)
    K = p.kind
    if K == SymJ._P_LIT
        _pnode_heads!(out, p.sym)
    elseif K == SymJ._P_FN
        push!(out, p.name)
        foreach(q -> _needed_heads!(out, q), p.kids)
    elseif K == SymJ._P_HEAD || K == SymJ._P_POW
        foreach(q -> _needed_heads!(out, q), p.kids)
    elseif K == SymJ._P_MUL
        foreach(l -> _pnode_heads!(out, l), p.literals)
        foreach(q -> _needed_heads!(out, q), p.kids)
    elseif K == SymJ._P_ADD
        foreach(l -> _pnode_heads!(out, l), p.literals)
        for q in p.kids
            _optional_term(q) || _needed_heads!(out, q)
        end
    end
    out
end
# a sum's term ~!b*t, absent when b = 0 (as in SymJ's _quickfail)
_optional_term(q::_PNodeT) = q.kind == SymJ._P_MUL && length(SymJ._slotnames!(Set{Symbol}(), q.sym)) == 1 &&
    any(sl -> sl.flavor == SymJ._SL_DEF, q.slots)

function RuleIndex(rules::AbstractVector)
    hs = [_needed_heads!(Set{Symbol}(), r.rule.lhs.node) for r in rules]
    names = sort!(collect(union(Set{Symbol}(), hs...)))
    # more distinct functions than bits: the rarest ones are left out of the masks (a rule
    # needing only those is then always tried)
    if length(names) > 128
        freq = Dict(n => count(h -> n in h, hs) for n in names)
        names = sort!(first(sort(names; by = n -> -freq[n]), 128))
    end
    bits = Dict(n => i - 1 for (i, n) in enumerate(names))
    masks = [reduce(|, (UInt128(1) << bits[n] for n in h if haskey(bits, n)); init = UInt128(0)) for h in hs]
    RuleIndex(bits, masks, BitVector(_inert_pattern(r) for r in rules))
end

# the bits of the functions in u
function _head_mask(u::Sym, bits::Dict{Symbol,Int})
    m = UInt128(0)
    if u.kind == SymJ.FN
        b = get(bits, u.name, -1)
        b >= 0 && (m |= UInt128(1) << b)
    end
    for a in u.args; m |= _head_mask(a, bits); end
    for a in u.exps; m |= _head_mask(a, bits); end
    m
end
_may_match(ix::RuleIndex, i::Int, m::UInt128) = ix.masks[i] & ~m == 0

# for testing the index: when set, _int also matches the rules the index skips, and counts
# (in INDEX_MISSES) those whose pattern matched after all
const INDEX_CHECK = Ref(false)
const INDEX_MISSES = Threads.Atomic{Int}(0)
function _pattern_matches(r, u::Sym)
    SymJ._quickfail(r.rule.lhs.node, u) && return false
    found = Ref(false)
    SymJ._pm(r.rule.lhs.node, u, SymJ._Binds(), SymJ._gdone(B -> (found[] = true; true)))
    found[]
end
