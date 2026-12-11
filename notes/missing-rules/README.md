# Where SymJOSR gives up: an audit of the unevaluated sample problems

This note looks at the problems SymJOSR leaves unevaluated in the RischIntegrate comparison: 426 of the 1,697 sample problems (see `notes/risch-comparison`). It asks two questions:
- **Where does SymJOSR give up?** For each problem, the integrand it was working on when it stopped.
- **Is a rule missing?** Whether one of the 134 rules that `load_rules()` skips could have applied there.

It also gives a separate count for the 131 of those problems that RischIntegrate solves, since those are the most clearly solvable.

The run used SymJOSR main at e4fb6de, Julia 1.13.4 and a 60 s limit, on 2026-11-27.

## Summary

- **The failures end the same way.** All 426 end in a `GiveUp`, which is RUBI's `Unintegrable`. In 364 of them, no rule completed at all.
- **Skipped rules are only part of the cause.** Many failures are integrands that Mathematica would have simplified before RUBI's rules saw them, while SymJ leaves them as they are:
  - `csc(x)*sin(x)^2` → `sin(x)`
  - `1/csc(x)` → `sin(x)`
  - `sin(i x)` → `i sinh(x)`
  - `sin(x + π/2)` → `cos(x)`

  RUBI's rules assume those forms never occur.
- **A few small integrands fail outright,** with no rule missing: `(x - 1)^2/x`, `(e x^2 + d)^2/x^2`, `sinh(x)^3/x` and `cos(x)^3/x`. Each is a short repro of a gap.
- **Ten of the skipped rules are general,** of the form `Int[u_, x_]` guarded only by conditions, so each could apply to any integrand.
  - **Cheapest gap:** `9.3 #67` normalizes the integrand. It is missing only `UnsameQ`, which is just `!isequal`.
  - **Larger utilities:** the other general rules need `SimplifyIntegrand`/`SimplerIntegrandQ`, `TrigSimplify`, `ExpandTrig`, `FunctionOfLog` and the Euler substitutions.

## Where SymJOSR gives up

I sorted the 426 integrands, as they stood when SymJOSR gave up, with a pattern-based classifier (in the second column, those RischIntegrate solves):

| Class | Unevaluated | Solved by RischIntegrate | Examples |
|---|---|---|---|
| A function times its reciprocal | 41 | 26 | `csc(x)^2*sin(x)^2/(c*sin(x) - c)`, `cot(d*x + c)^2/csc(d*x + c)`, `(a + a*csc(x))^(5/2)*sin(x)^5` |
| Trig of an imaginary argument | 20 | 12 | `sin(im*b*x + im*a)^3/x`, `x/sqrt(sin(im*x + π/2))` |
| Argument shifted by π/2 | 14 | 3 | `1/(sin(3x + π/2) + sin(x + π/2))^5`, `cot(f*x + e + π/2)^2*(g*csc(f*x + e + π/2))^(p + 1)` |
| Algebraic | 62 | 21 | `1/(a*x^n + b*x^n)^3`, `sqrt(d*x)*x^7/(b^2*x^4 + 2*a*b*x^2 + a^2)^(3/2)`, `1/((d - f*x^2)*sqrt(c*x^2 + b*x + a)*x)` |
| Trig, other | 141 | 38 | `sin(x)^2/(sin(x) + sin(x)^2)`, `sin(d*x + c)/((b*x + a)^2*x^2)`, `sqrt(sin(f*x + e))*x` |
| Hyperbolic, other | 69 | 18 | `sinh(b*x^2 + a)^2*x^2`, `cosh(d*x + c)/((b*x + a)*x^2)` |
| Exponential | 21 | 9 | `1/(x + exp(x))^(1/3)`, `x/(exp(-x) + exp(x))^2` |
| Mixed trig and hyperbolic | 4 | 1 | `cos(tanh(x))`, `atan(c + d*coth(b*x + a))/x` |
| Other (mostly logarithms) | 54 | 3 | `log(x^2 + x - 1)*x/((x^2 - 1)^2 + 1)`, `log(e*x^n)*x^2/(b - d*x)` |

The classifier only matches patterns in the printed integrand, so the counts are approximate.

### A function times its reciprocal (41)

Mathematica evaluates `Csc[x] Sin[x]^2` to `Sin[x]`, and `1/Csc[x]` to `Sin[x]`, before any rule sees them. RUBI's trig rules are written for integrands already in that form. SymJ keeps `csc(x)*sin(x)^2` as a product, so no rule's pattern fits it.

For example, SymJOSR gives up at `1/csc(x)` in 4.5.0 #138, and at `sec(x)^3/(a + a*csc(x))` in 4.6.1.3 #7.

A normalization step would cover this class: rewrite `csc`, `sec` and `cot` that share an argument with `sin`, `cos` or `tan` (and the hyperbolic ones likewise), in `_int` or in SymJ's simplifier. Of the classes here, it is the largest that RischIntegrate solves (26).

### Trig of an imaginary argument, and π/2 shifts (34)

RUBI's hyperbolic rules work by rewriting `sinh(u)` as `-i sin(i u)`. Its cosine rules rewrite `cos(u)` as `sin(u + π/2)`. The rules that should pick these forms up are among the skipped ones:
- **Complex numbers in the pattern (11 rules):** they fail with "pattern: unsupported head Complex", or with `MatchQ` on such a pattern. These are 4.1.10 #3, #5, #6, #25 and #27, and rules in 4.3.10 and 4.5.10.
- **`ComplexFreeQ` (3 rules):** 4.1.10 #9, #10 and #11.

Supporting `Complex[a, b]` in `pat`, as `a + b*im`, may be enough for most of them.

### Algebraic (62)

These include short integrands that fail with no rule missing. `direct.jl` has the integrands below:

| Integrand | Result |
|---|---|
| `(x - 1)^2/x` | not integrated (1.8 s) |
| `(x^2 - 2x + 1)/x` | `x^2/2 - 2x + log(x)`, but in 14.6 s |
| `(e*x^2 + d)^2/x^2` | not integrated |
| `(e^2*x^4 + 2*d*e*x^2 + d^2)/x^2` | `e^2*x^3/3 + 2*d*e*x - d^2/x` (0.1 s) |

For `(x - 1)^2/x`, the trace (`DEBUG[] = true`) shows 1.1.1.2 #12 applying, then 1.2.3.1 #8 (a trinomial rule). After that, a string of 1.4.1, 1.1.1.7 and 1.3.4 rules fail at depth 2. Expanding the integrand, which RUBI does there, apparently gives something its trinomial rules then take apart. I haven't found the cause; it needs its own look.

`1/(a*x^n + b*x^n)^3` (1.1.4.2 #327) is another short algebraic integrand SymJOSR gives up on; not investigated.

### Trig, hyperbolic, exponential and others (289)

I found no single cause in these classes. They hold most of the problems, but fewer of them are solved by RischIntegrate (69 of 289). Some examples:
- `sin(x)^2/(sin(x) + sin(x)^2)` (Charlwood #40): Mathematica would cancel this to `sin(x)/(1 + sin(x))`.
- `cos(x)^3/x` and `sinh(x)^3/x`: RUBI's answers use `CosIntegral` and `SinhIntegral` of multiple angles, which needs `TrigReduce`. The trace shows 4.1.10 #17 and #31 applying and then failing.
- `sinh(c*x^2 + b*x + a)^2`: RUBI expands this into exponentials (6.1.4).

## The skipped rules

`load_rules()` skips 134 rules. `skiplist.tsv` lists each one with its reason and pattern. Grouped by what they need:

| Needs | Rules | Where |
|---|---|---|
| `InertTrigFreeQ`, `InertTrigQ` | 16 | 4.7.5, including the general #70 and #71 |
| A `Complex` pattern, or `ComplexFreeQ` | 14 | 4.1.10, 4.3.10, 4.5.10 |
| `Integral` | 8 | 6.3.11, 6.3.12 |
| `Atan2` | 8 | 4.1.5, 4.1.6 |
| Names the loader doesn't resolve (`u`, `C`) | 9 | 1.4.1 #87–#89, 4.1.9, 1.2.1.9. These are probably loader gaps rather than missing functions; not investigated. |
| `PowerVariableExpn` | 6 | 5.3.7, 7.3.7, 9.3 |
| `Factor`, `PolyGCD`, `MonomialQ` | 9 | 1.3.3 (`P(x)^p`) |
| `NormalizePowerOfLinear`, `PowerOfLinearQ`, `PowerOfLinearMatchQ` | 6 | 2.1, 2.3 |
| `RationalFunctionExpand` | 4 | 1.2.3.5, 1.2.3.6, 9.3 #43, #46 |
| `PerfectSquareQ` | 4 | 1.2.1.1 #4, #15, #16; 4.3.2.1 #57 |
| `Divides` | 4 | 9.3 #63–#66 |
| `ExpandExpression` | 4 | 5.1.5, 7.1.5, 7.2.5 |
| `Discriminant`, `InverseFunctionOfLinear`, `SubstForInverseFunction` | 4 | 5.3.7 #74, #75; 7.3.7 #69, #70 |
| `EulerIntegrandQ`, `FunctionOfSquareRootOfQuadratic` | 3 | 9.3 #52–#54, the general Euler substitutions |
| A float in the pattern (`pat(::Float64)`) | 3 | 1.1.2.4 #31, #32; 1.1.2.6 #2 |
| About 20 others, one or two rules each | 32 | `Exponent`, `Apart`, `Binomial`, `Root`, `Quotient`, `SubstPower`, `ExpandTrigExpand`, `TrigSimplify`, `SimplerIntegrandQ`, `UnsameQ`, `FunctionOfLog`, … |

### The general rules

The pattern of these rules is just `Int[u_, x_]`, so any integrand could reach them:

| Rule | What it does | Needs |
|---|---|---|
| 9.3 #67 | `Int[NormalizeIntegrand[u]]` when that changes `u` | `UnsameQ` |
| 9.3 #10 | `Int[SimplifyIntegrand[u]]` when that is simpler | `SimplerIntegrandQ` |
| 9.3 #52–#54 | Euler substitutions for functions of `sqrt(a + b x + c x^2)` | `EulerIntegrandQ`, `FunctionOfSquareRootOfQuadratic` |
| 4.7.5 #12 | `Int[TrigSimplify[u]]` | `TrigSimplify`, `TrigSimplifyQ` |
| 4.7.5 #70, #71 | `Int[ExpandTrig[u]]` when that gives a sum | `InertTrigFreeQ` |
| 3.5 #44 | Substitution `t = log(...)` for functions of a log | `FunctionOfLog` |
| 4.7.5 #72 | Step display only (`$ShowSteps`) | Not needed |

Several of the other skipped rules have patterns that are nearly as general: `u*x^m`, `u*(a + b x^n)^(-1)`, `u*F^v*G^w`.

My check for which skipped rules could have applied matches only each rule's pattern, ignoring its conditions. So the general rules match every stuck integrand, and on this data the check can't say which missing rule would actually have fired. Answering that needs the missing functions themselves.

## Suggested order

1. **Add `UnsameQ`,** which enables 9.3 #67, then measure. That rule normalizes the integrand (`NormalizeIntegrand`), which may cover some of the cases above.
2. **Normalize reciprocal pairs** (`csc·sin`, `1/csc` and so on). This could solve up to 41 of the 426, 26 of them problems RischIntegrate solves.
3. **Support `Complex` in patterns, and `ComplexFreeQ`,** for the `sin(i x)` and `π/2` forms. This affects 34 of the 426, and enables 14 rules.
4. **Investigate the small repros:** `(x - 1)^2/x`, `(e x^2 + d)^2/x^2`, `sinh(x)^3/x` and `cos(x)^3/x`, plus the 14.6 s for `(x^2 - 2x + 1)/x`.
5. **Add the larger utilities:** `SimplifyIntegrand` with `SimplerIntegrandQ`, `InertTrigFreeQ` with `ExpandTrig`, and the Euler substitutions.

## Files

- `uneval.tsv`: the 426 problems.
- `audit.jl`: for each problem, prints the file, id, how it failed, the rules that completed, the first rules applied, the stuck integrands, and the skipped rules whose pattern matches them. Its output is in `audit_out.tsv`. Run it as `julia +1.13.4 --project=../risch-comparison audit.jl uneval.tsv`.
- `skiplist.jl`: lists the skipped rules. Its output is in `skiplist.tsv`.
- `direct.jl`: the small integrands tested directly.
