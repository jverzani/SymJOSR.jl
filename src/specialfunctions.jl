# Special functions in RUBI's answers that SymJ does not have, registered with SymJ (a
# numeric value and partial derivatives), so answers that use them can be evaluated and
# checked. Registered when the package is loaded (__init__): SymJ's registry is a
# global of SymJ, and changes made while precompiling this package would not be kept.
#
#   logint(x)              li(x) = Ei(log x), RUBI's LogIntegral
#   sinhint(x), coshint(x) Shi, Chi, RUBI's SinhIntegral, CoshIntegral (the names of
#                          SymJ's RischIntegrate extension, which registers them too)
#   EllipticF(φ, m), EllipticE(φ, m), EllipticE(m), EllipticPi(n, φ, m), EllipticPi(n, m)
#                          incomplete and complete elliptic integrals, in Mathematica's
#                          convention (parameter m = k²), by quadrature of their
#                          defining integrals
#   HypergeometricPFQ(p, q, a1, …, ap, b1, …, bq, z)
#                          the generalized hypergeometric function pFq(a; b; z),
#                          Mathematica's HypergeometricPFQ[{a1, …}, {b1, …}, z] with the
#                          lists' lengths first (SymJ's functions take arguments, not lists)

import SpecialFunctions as SF
import QuadGK
import HypergeometricFunctions as HF

# HypergeometricPFQ[{a…}, {b…}, z] as HypergeometricPFQ(p, q, a…, b…, z). (Its lists are
# what SymJOSR's generic function heads could not take: 16 rules of 8.1–8.6 and of the
# inverse functions failed in their results, and 27 of RUBI's answers use it.)
FUNCS["HypergeometricPFQ"] = function (a, b, z)
    as = a isa AbstractVector ? a : Any[a]
    bs = b isa AbstractVector ? b : Any[b]
    apply_function(:HypergeometricPFQ, Sym[Sym(length(as)), Sym(length(bs)), _s.(as)..., _s.(bs)..., _s(z)])
end
_pfq_parts(args) = (p = Int(args[1]); q = Int(args[2]); (args[3:2+p], args[3+p:2+p+q], args[end]))
function _pfq_value(args...)
    a, b, z = _pfq_parts(args)
    HF.pFq(Tuple(a), Tuple(b), z)
end

# ∫₀^φ g(sin²θ) dθ, along the segment from 0 to φ (φ may be complex)
_quad_sin2(g, φ) = (φ = float(φ); φ == 0 ? zero(φ) : φ * first(QuadGK.quadgk(s -> g(sin(s * φ)^2), 0, 1; rtol = 1e-13)))

_ellF(φ, m) = _quad_sin2(s -> 1 / sqrt(1 - m * s), φ)
_ellE(φ, m) = _quad_sin2(s -> sqrt(1 - m * s), φ)
_ellPi(n, φ, m) = _quad_sin2(s -> 1 / ((1 - n * s) * sqrt(1 - m * s)), φ)

_symE(args...) = apply_function(:EllipticE, Sym[args...])
_symF(args...) = apply_function(:EllipticF, Sym[args...])

# ∂F/∂m, ∂E/∂m for the incomplete integrals (DLMF 19.4.2 and 19.4.1, in m = k²)
_dF_dm(φ, m) = _symE(φ, m) / (2m * (1 - m)) - _symF(φ, m) / (2m) -
    sin(2φ) / (4 * (1 - m) * sqrt(1 - m * sin(φ)^2))
_dE_dm(φ, m) = (_symE(φ, m) - _symF(φ, m)) / (2m)

function _register_functions()
    reg(name; kw...) = SymJ.register_function!(name; kw...)
    reg(:logint; julia = x -> SF.expinti(log(x)), diff = (args, i) -> 1 / log(args[1]))
    if !haskey(SymJ.FUNCTION_RULES, :sinhint)      # (as SymJ's RischIntegrate extension)
        reg(:sinhint; julia = x -> (SF.expinti(x) + SF.expint(x)) / 2, diff = (args, i) -> sinh(args[1]) / args[1])
        reg(:coshint; julia = x -> (SF.expinti(x) - SF.expint(x)) / 2, diff = (args, i) -> cosh(args[1]) / args[1])
    end
    reg(:EllipticF; julia = _ellF, diff = function (args, i)
        φ, m = args
        i == 1 ? 1 / sqrt(1 - m * sin(φ)^2) : _dF_dm(φ, m)
    end)
    reg(:EllipticE; julia = (a...) -> length(a) == 1 ? _ellE(π / 2, a[1]) : _ellE(a...),
        diff = function (args, i)
            length(args) == 1 && return nothing              # complete E(m): not needed yet
            φ, m = args
            i == 1 ? sqrt(1 - m * sin(φ)^2) : _dE_dm(φ, m)
        end)
    # d/dz pFq(a; b; z) = (∏a / ∏b) pFq(a + 1; b + 1; z)
    reg(:HypergeometricPFQ; julia = _pfq_value, diff = function (args, i)
        i == length(args) || return nothing                  # in z only
        p, q = Int(_rat(args[1])), Int(_rat(args[2]))
        a, b, z = args[3:2+p], args[3+p:2+p+q], args[end]
        prod(a; init = SymJ.ONE) / prod(b; init = SymJ.ONE) *
            apply_function(:HypergeometricPFQ, Sym[args[1], args[2], (a .+ 1)..., (b .+ 1)..., z])
    end)
    reg(:EllipticPi; julia = (a...) -> length(a) == 2 ? _ellPi(a[1], π / 2, a[2]) : _ellPi(a...),
        diff = function (args, i)
            (length(args) == 3 && i == 2) || return nothing  # only ∂/∂φ
            n, φ, m = args
            1 / ((1 - n * sin(φ)^2) * sqrt(1 - m * sin(φ)^2))
        end)
    nothing
end
