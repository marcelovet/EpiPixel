#!/usr/bin/env python3
"""Oráculo da tréplica (06-treplica.md). Independente do código do jogo.

1. Esquema de meio passo do ABM (A10), sem acaso: recorrência dos valores esperados por
   coortes datadas na grade, contra a EDO integrada finamente. SIR e SEIR com Erlang.
2. Gillespie SIR com o pico lido na grade de 0,1 d, como a referência nova do jogo.
3. Distribuição exata do tamanho final do SIR estocástico num grupo fechado pequeno (cadeia
   embutida), proposta como critério de aceite das baias na Fase 3b.

Uso: python3 -I docs/revisao/oraculo_treplica.py [esquema|gillespie|baia]   (sem argumento: todos)
"""
import math, sys


# ---------- 1. esquema de meio passo ----------
def _rk(y, F, h):
    a = F(y); b = F([u + h / 2 * v for u, v in zip(y, a)]); c = F([u + h / 2 * v for u, v in zip(y, b)])
    e = F([u + h * v for u, v in zip(y, c)])
    return [u + h / 6 * (p + 2 * q + 2 * r + s) for u, p, q, r, s in zip(y, a, b, c, e)]


def _chain(kE, sig, kI, gam):
    def F(y):
        d = []
        for j in range(kE + kI):
            r = kE * sig if j < kE else kI * gam
            prev = 0.0 if j == 0 else (kE * sig if j - 1 < kE else kI * gam) * y[j - 1]
            d.append(prev - r * y[j])
        return d
    return F


def infectious_by_age(kE, sig, kI, gam, n, dt, sub=50):
    """pi[m]: probabilidade de uma coorte (que entra em E1, ou I1 se kE = 0) estar infecciosa
    à idade m·dt."""
    F = _chain(kE, sig, kI, gam); y = [1.0] + [0.0] * (kE + kI - 1); out = []
    for _ in range(n + 1):
        out.append(sum(y[kE:]))
        for _ in range(sub):
            y = _rk(y, F, dt / sub)
    return out


def ode_peak(beta, kE, sig, kI, gam, T, N=1000.0, I0=5.0, h=0.002):
    def F(y):
        I = sum(y[1 + kE:]); inf = beta * y[0] * I / N; d = [-inf]
        for j in range(kE + kI):
            r = kE * sig if j < kE else kI * gam
            prev = inf if j == 0 else (kE * sig if j - 1 < kE else kI * gam) * y[j]
            d.append(prev - r * y[1 + j])
        return d
    y = [N - I0] + [0.0] * kE + [I0] + [0.0] * (kI - 1); pk = I0
    for _ in range(int(round(T / h))):
        y = _rk(y, F, h); pk = max(pk, sum(y[1 + kE:]))
    return pk


def half_step_peak(beta, kE, sig, kI, gam, T, dt, N=1000.0, I0=5.0, fresh=1.5):
    """Laço do ABM em valores esperados: meia infecção com a pressão medida em t_m (datada
    em t_m); relógios; medida em t_{m+1}, com peso `fresh` para quem se infectou depois da
    última medida e já nasce infeccioso; meia infecção datada em t_{m+1}."""
    n = int(round(T / dt))
    pi = infectious_by_age(kE, sig, kI, gam, n + 1, dt)
    pi0 = infectious_by_age(0, 1.0, kI, gam, n + 1, dt)       # casos-índice começam em I1
    extra = (fresh - 1.0) if kE == 0 else 0.0
    S = N - I0; c = [0.0] * (n + 2); P = I0 / N; pk = I0
    for m in range(n):
        a = S * (1 - math.exp(-beta * P * dt / 2)); S -= a; c[m] += a
        P = (I0 * pi0[m + 1] + sum(c[j] * pi[m + 1 - j] for j in range(m + 1)) + extra * c[m] * pi[1]) / N
        d = S * (1 - math.exp(-beta * P * dt / 2)); S -= d; c[m + 1] += d
        pk = max(pk, I0 * pi0[m + 1] + sum(c[j] * pi[m + 1 - j] for j in range(m + 2)))
    return pk


def esquema():
    print("1. Esquema de meio passo, sem acaso: erro no pico contra a EDO")
    cases = [("SIR padrão", 0.3, 0, 1, 1, 0.1, 60), ("SIR f=3", 0.9, 0, 1, 1, 0.3, 20), ("SIR f=5", 1.5, 0, 1, 1, 0.5, 12),
             ("SIR k_I=3 f=5", 1.5, 0, 1, 3, 0.5, 12), ("SEIR padrão", 0.3, 1, 0.2, 1, 0.1, 160),
             ("SEIR k=3/3", 0.3, 3, 0.2, 3, 0.1, 160), ("SEIR β=2 σ=2 γ=1", 2.0, 1, 2.0, 1, 1.0, 25),
             ("SIR β=2 γ=1 (canto dos controles)", 2.0, 0, 1, 1, 1.0, 25), ("SIR β=2 γ=1 k_I=10", 2.0, 0, 1, 10, 1.0, 25)]
    for lab, b, kE, s, kI, g, T in cases:
        ex = ode_peak(b, kE, s, kI, g, T)
        r = [f"  {lab}: EDO {ex:.2f}"]
        for dt, fr in ((0.1, 1.5), (0.05, 1.5), (0.1, 1.0)):
            if fr == 1.0 and kE > 0:
                continue
            r.append(f"Δt={dt}{' peso 1' if fr == 1.0 else ''}: {100 * (half_step_peak(b, kE, s, kI, g, T, dt, fresh=fr) / ex - 1):+.2f}%")
        print(" | ".join(r), flush=True)


# ---------- 2. Gillespie com pico na grade ----------
def gillespie(n_runs=8000, seed=1, N=1000, I0=5, b=0.3, g=0.1, T=60.0, dt=0.1):
    import numpy as np
    rng = np.random.default_rng(seed); K = int(round(T / dt)); grid = np.arange(K + 1) * dt
    curves = np.zeros((n_runs, K + 1))
    for r in range(n_runs):
        S, I, t, k = N - I0, I0, 0.0, 0
        while I > 0:
            a1 = b * S * I / N; a0 = a1 + g * I
            t += rng.exponential(1 / a0)
            while k <= K and grid[k] < t:
                curves[r, k] = I; k += 1
            if k > K:
                break
            if rng.random() * a0 < a1:
                S -= 1; I += 1
            else:
                I -= 1
    p = curves.max(axis=1); tp = grid[curves.argmax(axis=1)]
    bl = [curves[i * 100:(i + 1) * 100].mean(axis=0).max() for i in range(n_runs // 100)]
    print(f"2. Gillespie SIR padrão, {n_runs} rodadas, pico na grade de {dt} d: média dos picos {p.mean():.2f} ± "
          f"{p.std(ddof=1) / math.sqrt(n_runs):.2f}; tempo do pico {tp.mean():.2f} ± {tp.std(ddof=1) / math.sqrt(n_runs):.2f}; "
          f"pico da curva média em lotes de 100 {np.mean(bl):.2f} ± {np.std(bl, ddof=1) / math.sqrt(len(bl)):.2f} "
          f"(DP {np.std(bl, ddof=1):.2f})")


# ---------- 3. tamanho final num grupo fechado ----------
def final_size_dist(n, i0, r0):
    """Distribuição exata do número de infectados além dos i0 iniciais, SIR markoviano (período
    infeccioso exponencial), transmissão por frequência no grupo de n: na cadeia embutida, a
    próxima transição é infecção com probabilidade R0·s/(R0·s + n)."""
    P = {(n - i0, i0): 1.0}; out = [0.0] * (n - i0 + 1)
    for _ in range(2 * n + 1):
        Q = {}
        for (s, i), pr in P.items():
            if i == 0:
                out[n - i0 - s] += pr; continue
            pin = r0 * s / (r0 * s + n)
            if s > 0:
                Q[(s - 1, i + 1)] = Q.get((s - 1, i + 1), 0.0) + pr * pin
            Q[(s, i - 1)] = Q.get((s, i - 1), 0.0) + pr * (1 - pin)
        P = Q
        if not P:
            break
    return out


def baia():
    print("3. Tamanho final exato numa baia fechada (frequência, período exponencial, 1 caso inicial)")
    for n in (5, 10):
        for r0 in (1.5, 3.0):
            d = final_size_dist(n, 1, r0); m = sum(k * p for k, p in enumerate(d))
            print(f"  n={n} R0={r0}: P(k novos) = " + " ".join(f"{p:.4f}" for p in d) + f" | média {m:.4f}")


if __name__ == "__main__":
    what = sys.argv[1:] or ["esquema", "gillespie", "baia"]
    for w in what:
        {"esquema": esquema, "gillespie": gillespie, "baia": baia}[w]()
