"""Oráculo independente do SIRD (só numpy). Escrito a partir das equações, sem o código do jogo."""
import numpy as np

def rk4(f, y, T, h=0.02):
    for _ in range(round(T / h)):
        a = f(y); b = f(y + h/2*a); c = f(y + h/2*b); d = f(y + h*c)
        y = y + h/6*(a + 2*b + 2*c + d)
    return y

def sird(be, g, a, mu=0.0):
    def f(y):
        S, I, R, D = y; N = S + I + R; L = be*S*I/N
        return np.array([mu*N - L - mu*S, L - (g + a + mu)*I, g*I - mu*R, a*I])
    return f

def exato(be, g, a, N0, S0):
    """S/S0 = (N/N0)^(be/a) e N0 - N = a/(g+a) (N0 - S), com I = 0 (bisseção em N)."""
    F = lambda N: N0 - N - a/(g + a)*(N0 - S0*(N/N0)**(be/a))
    lo, hi = 1e-9, N0*(1 - 1e-6)
    lo = max(lo, N0*(1 - a/(g + a)))
    for _ in range(200):
        m = (lo + hi)/2
        if F(m) > 0: lo = m
        else: hi = m
    return S0*(lo/N0)**(be/a), N0 - lo

print("roteiro 48:", {a: round(rk4(sird(.3, .1, a), np.array([995., 5, 0, 0]), 200)[3], 1) for a in (.02, .05, .1, .15, .3)})
for p, I0 in (((.3, .1, .05), 5), ((.6, .05, .15), 20)):
    y = rk4(sird(*p), np.array([1000. - I0, I0, 0, 0]), 1000)
    print("estado final", p, "EDO S, D =", y[[0, 3]].round(3), " exato =", np.round(exato(*p, 1000., 1000. - I0), 3))
for mu in (1/3650, .01):
    y = rk4(sird(.3, .1, .05, mu), np.array([995., 5, 0, 0]), 3000, .1)
    print(f"mu={mu:.5f} dia 3000: S,I,R,D =", y.round(2), " vivos =", y[:3].sum().round(2))

def caes(dens):
    B = np.array([[.45, 0], [.03, 0]]); N0 = np.array([400., 600.])
    g = np.array([.005, .1]); a = np.array([.195, .05])
    def f(y):
        S, I, R, D = y.reshape(4, 2); n = N0 if dens else S + I + R
        L = S*(B @ (I/n))
        return np.concatenate([-L, L - (g + a)*I, g*I, a*I])
    y = rk4(f, np.array([398., 600, 2, 0, 0, 0, 0, 0]), 200).reshape(4, 2)
    return (N0 - y[0]).round(1)
print("roteiro 49, infectados (cães, humanos): frequência", caes(False), "densidade", caes(True))

rng = np.random.default_rng(5)
def gill(be, g, a, S, I, M):
    S = np.full(M, S); I = np.full(M, I); N = np.full(M, S[0] + I[0]); D = np.zeros(M, int); pk = I.copy()
    while (I > 0).any():
        v = I > 0; r1 = be*S/np.maximum(N, 1); u = rng.random(M)*(r1 + g + a)
        inf = v & (u < r1); d = v & (u >= r1) & (u < r1 + a); r = v & (u >= r1 + a)
        S -= inf; I += inf; I -= d | r; N -= d; D += d; pk = np.maximum(pk, I)
    e = lambda x: f"{x.mean():.2f} ± {x.std()/M**.5:.2f}"
    return e(S), e(D), e(pk)
print("Gillespie letal (S, D, pico contínuo):", gill(.6, .05, .15, 980, 20, 4000))
