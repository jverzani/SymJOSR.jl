using SymJ, SymJOSR; const S = SymJOSR
@syms x a b d e
for u in ((x^2 - 2x + 1)/x, (x - 1)^2/x, 1/csc(x), csc(x)*sin(x)^2, sec(x)*sin(x)^2, sin(x + SymJ.PI/2)^3/x, cos(x)^3/x,
          sin(im*x)^3/x, sinh(x)^3/x, (e^2*x^4 + 2d*e*x^2 + d^2)/x^2, (d + e*x^2)^2/x^2, sinh(b*x^2 + a)^2*x^2, cosh(x)*x/(sinh(x)^2 + 1),
          cot(x)^2/csc(x), x/(exp(-x) + exp(x))^2, sin(x)^2/(sin(x) + sin(x)^2), (b^2*x^2 + 2a*b*x + a^2)/x)
    t = time(); r = S.integrate(u, x)
    println(rpad(string(u), 44), " => ", r === nothing ? "nothing" : first(string(r), 70), "   (", round(time() - t, digits = 1), " s)")
end
