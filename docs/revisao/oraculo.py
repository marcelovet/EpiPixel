#!/usr/bin/env python3
"""Oráculo independente da revisão do EpiPixel.

Escrito a partir de Keeling & Rohani (2008) e da especificação (instructions.md §4 e §14),
SEM consultar a implementação do jogo. Calcula os valores esperados que depois serão
comparados com o núcleo em GDScript.

Uso: python3 -I docs/revisao/oraculo.py [--gillespie]
Dependências: Python 3 + numpy.
"""
import math
import sys

import numpy as np

# ---------------------------------------------------------------- parâmetros padrão (spec §14)
N, I0 = 1000.0, 5.0
BETA, GAMMA, SIGMA = 0.3, 0.1, 0.2
OMEGA, NU, EPS = 1.0 / 180.0, 0.01, 0.9
MU = 0.0
TMAX = 200.0


# ---------------------------------------------------------------- integrador de referência
def rk45(f, y0, t_max, rtol=1e-11, atol=1e-11, h0=1e-3, dense=0.01):
    """Dormand–Prince 5(4) adaptativo; devolve amostras em passos de `dense` (interpolação linear
    entre passos aceitos é suficiente para pico/tamanho final com h pequeno)."""
    c = [0, 1 / 5, 3 / 10, 4 / 5, 8 / 9, 1, 1]
    a = [[], [1 / 5], [3 / 40, 9 / 40], [44 / 45, -56 / 15, 32 / 9],
         [19372 / 6561, -25360 / 2187, 64448 / 6561, -212 / 729],
         [9017 / 3168, -355 / 33, 46732 / 5247, 49 / 176, -5103 / 18656],
         [35 / 384, 0, 500 / 1113, 125 / 192, -2187 / 6784, 11 / 84]]
    b5 = np.array([35 / 384, 0, 500 / 1113, 125 / 192, -2187 / 6784, 11 / 84, 0])
    b4 = np.array([5179 / 57600, 0, 7571 / 16695, 393 / 640, -92097 / 339200, 187 / 2100, 1 / 40])
    t, y, h = 0.0, np.array(y0, float), h0
    ts, ys = [t], [y.copy()]
    while t < t_max - 1e-12:
        h = min(h, t_max - t, dense)
        k = []
        for i in range(7):
            yi = y + h * sum(a[i][j] * k[j] for j in range(i)) if i else y
            k.append(np.array(f(t + c[i] * h, yi)))
        k = np.array(k)
        y5 = y + h * b5 @ k
        y4 = y + h * b4 @ k
        err = np.max(np.abs(y5 - y4) / (atol + rtol * np.maximum(np.abs(y), np.abs(y5))))
        if err <= 1.0:
            t, y = t + h, y5
            ts.append(t)
            ys.append(y.copy())
        h *= min(5.0, max(0.2, 0.9 * (err + 1e-300) ** -0.2))
    return np.array(ts), np.array(ys)


def peak(ts, ys, idx):
    """Pico de uma soma de compartimentos `idx`, refinado por parábola nos 3 pontos vizinhos."""
    v = ys[:, idx].sum(axis=1) if isinstance(idx, list) else ys[:, idx]
    i = int(np.argmax(v))
    if 0 < i < len(v) - 1:
        x0, x1, x2 = ts[i - 1:i + 2]
        y0, y1, y2 = v[i - 1:i + 2]
        den = (x0 - x1) * (x0 - x2) * (x1 - x2)
        A = (x2 * (y1 - y0) + x1 * (y0 - y2) + x0 * (y2 - y1)) / den
        B = (x2 ** 2 * (y0 - y1) + x1 ** 2 * (y2 - y0) + x0 ** 2 * (y1 - y2)) / den
        C = (x1 * x2 * (x1 - x2) * y0 + x2 * x0 * (x2 - x0) * y1 + x0 * x1 * (x0 - x1) * y2) / den
        tp = -B / (2 * A)
        return tp, C - B ** 2 / (4 * A)
    return ts[i], v[i]


# ---------------------------------------------------------------- modelos (frequência, N constante)
def sir(beta=BETA, gamma=GAMMA, mu=MU, n=N):
    def f(t, y):
        S, I, R = y
        inf = beta * S * I / n
        return [mu * n - inf - mu * S, inf - (gamma + mu) * I, gamma * I - mu * R]
    return f


def sis(beta=BETA, gamma=GAMMA, mu=MU, n=N):
    def f(t, y):
        S, I = y
        inf = beta * S * I / n
        return [mu * n - inf + gamma * I - mu * S, inf - (gamma + mu) * I]
    return f


def sirs(beta=BETA, gamma=GAMMA, omega=OMEGA, mu=MU, n=N):
    def f(t, y):
        S, I, R = y
        inf = beta * S * I / n
        return [mu * n - inf + omega * R - mu * S, inf - (gamma + mu) * I, gamma * I - (omega + mu) * R]
    return f


def seir_erlang(beta=BETA, sigma=SIGMA, gamma=GAMMA, mu=MU, kE=1, kI=1, n=N):
    """Truque da cadeia linear (K&R 2008, §3.3.1, eq. 3.13): kE estágios a kE·σ, kI a kI·γ."""
    def f(t, y):
        S = y[0]
        E = y[1:1 + kE]
        I = y[1 + kE:1 + kE + kI]
        R = y[-1]
        inf = beta * S * I.sum() / n
        d = np.zeros_like(y)
        d[0] = mu * n - inf - mu * S
        for j in range(kE):
            inflow = inf if j == 0 else kE * sigma * E[j - 1]
            d[1 + j] = inflow - (kE * sigma + mu) * E[j]
        for j in range(kI):
            inflow = kE * sigma * E[-1] if j == 0 else kI * gamma * I[j - 1]
            d[1 + kE + j] = inflow - (kI * gamma + mu) * I[j]
        d[-1] = kI * gamma * I[-1] - mu * R
        return d
    return f


def sirv(kind, beta=BETA, gamma=GAMMA, nu=NU, eps=EPS, omega_v=0.0, mu=MU, n=N):
    """kind='aon': fração ε dos vacinados fica totalmente protegida (S→V a εν), os demais ficam em S.
    kind='leaky': todos vão para V (S→V a ν); V se infecta a (1−ε)·β·I/N."""
    def f(t, y):
        S, I, R, V = y
        foi = beta * I / n
        if kind == "aon":
            vac = eps * nu * S
            inf_v = 0.0
        else:
            vac = nu * S
            inf_v = (1 - eps) * foi * V
        inf_s = foi * S
        return [mu * n - inf_s - vac + omega_v * V - mu * S,
                inf_s + inf_v - (gamma + mu) * I,
                gamma * I - mu * R,
                vac - inf_v - omega_v * V - mu * V]
    return f


# ---------------------------------------------------------------- resultados analíticos
def final_size_exact(r0, s0, i0):
    """ln(s0/s∞) = R0·(1 − s∞ − r0_inicial)… com r(0)=0: s∞ = s0·exp(−R0·(1 − s∞)) (K&R eq. 2.6–2.7).
    Devolve a fração da população que se infecta DEPOIS de t=0 (s0 − s∞)."""
    s = 0.0
    for _ in range(200):  # Newton em g(s) = s − s0 exp(−R0 (1−s))
        g = s - s0 * math.exp(-r0 * (1 - s))
        dg = 1 - s0 * r0 * math.exp(-r0 * (1 - s))
        s -= g / dg
    return s0 - s, s


def final_size_limit(r0):
    """z = 1 − exp(−R0 z), limite I0 → 0, S0 → 1."""
    if r0 <= 1:
        return 0.0
    z = 0.9
    for _ in range(200):
        z -= (z - 1 + math.exp(-r0 * z)) / (1 - r0 * math.exp(-r0 * z))
    return z


def sir_peak_analytic(r0, s0, i0):
    """Invariante de K&R eq. 2.5: i + s − ln(s)/R0 constante; pico em s = 1/R0."""
    return i0 + s0 - 1 / r0 - math.log(r0 * s0) / r0


def sis_logistic(t, beta=BETA, gamma=GAMMA, n=N, i0=I0):
    istar = n * (1 - gamma / beta)
    return istar / (1 + (istar / i0 - 1) * math.exp(-(beta - gamma) * t))


def r0_seir_erlang(beta, sigma, gamma, mu, kE, kI):
    """Probabilidade de sobreviver à latência × tempo infeccioso esperado (descontado por μ)."""
    surv_E = (kE * sigma / (kE * sigma + mu)) ** kE
    if mu == 0:
        D = 1 / gamma
    else:
        D = (1 - (kI * gamma / (kI * gamma + mu)) ** kI) / mu
    return beta * surv_E * D


def growth_rate_seir_erlang(beta, sigma, gamma, kE=1, kI=1, latent=True):
    """Taxa de crescimento inicial r: 1 = β · Lₑ(r) · Σ estágios infecciosos (Laplace)."""
    def g(r):
        le = (kE * sigma / (kE * sigma + r)) ** kE if latent else 1.0
        q = kI * gamma / (kI * gamma + r)
        inf = (1 - q ** kI) / r if r != 0 else 1 / gamma
        return beta * le * inf - 1
    lo, hi = 1e-9, 5.0
    for _ in range(200):
        mid = 0.5 * (lo + hi)
        if g(mid) > 0:
            lo = mid
        else:
            hi = mid
    return 0.5 * (lo + hi)


def extinction_q(pgf):
    """Menor raiz em [0,1] de q = G(q) (processo de ramificação)."""
    q = 0.0
    for _ in range(100000):
        qn = pgf(q)
        if abs(qn - q) < 1e-15:
            break
        q = qn
    return q


def pgf_erlang(r0, k):
    """Casos secundários = Poisson(R0·T/D), T ~ Gama(k): binomial negativa (k=1: geométrica)."""
    if math.isinf(k):
        return lambda s: math.exp(-r0 * (1 - s))
    return lambda s: (1 + r0 * (1 - s) / k) ** (-k)


def pgf_superspreader(r0, k_s, k_I, nquad=4000):
    """ν ~ Gama(k_s, média 1) (Lloyd-Smith et al. 2005) × período Erlang(k_I). Quadratura em ν."""
    rng = np.random.default_rng(12345)
    nus = rng.gamma(k_s, 1 / k_s, size=200000)
    def G(s):
        return float(np.mean((1 + r0 * nus * (1 - s) / k_I) ** (-k_I)))
    return G


def offspring_var_superspreader(r0, k_s, k_I):
    """Var(Z) = R0 + Var(R0·ν·T/D) = R0 + R0²[(1+1/k_s)(1+1/k_I) − 1]."""
    return r0 + r0 ** 2 * ((1 + 1 / k_s) * (1 + 1 / k_I) - 1)


# ---------------------------------------------------------------- Gillespie (SIR, mistura homogênea)
def gillespie_sir(n_runs, n=1000, i0=5, beta=BETA, gamma=GAMMA, t_max=TMAX, seed=2026, grid_dt=0.5):
    rng = np.random.default_rng(seed)
    grid = np.arange(0, t_max + 1e-9, grid_dt)
    curves = np.zeros((n_runs, len(grid)))
    peaks, sizes = np.zeros(n_runs), np.zeros(n_runs)
    for r in range(n_runs):
        S, I, t, gi, pk = n - i0, i0, 0.0, 0, i0
        while I > 0 and t < t_max:
            a1 = beta * S * I / n
            a2 = gamma * I
            a0 = a1 + a2
            dt = rng.exponential(1 / a0)
            while gi < len(grid) and grid[gi] < t + dt:
                curves[r, gi] = I
                gi += 1
            t += dt
            if rng.random() * a0 < a1:
                S -= 1
                I += 1
                pk = max(pk, I)
            else:
                I -= 1
        peaks[r] = pk
        sizes[r] = (n - i0) - S
    return grid, curves, peaks, sizes


def gillespie_multi(n_runs, beta, n_sp, i0_sp, gamma_sp, t_max=200.0, seed=7, grid_dt=0.5):
    """SIR com G espécies, frequência normalizada pela fonte: λ_g = Σ_h β_gh I_h / N_h."""
    rng = np.random.default_rng(seed)
    G = len(n_sp)
    grid = np.arange(0, t_max + 1e-9, grid_dt)
    curves = np.zeros((n_runs, G, len(grid)))
    peaks = np.zeros((n_runs, G))
    for r in range(n_runs):
        S = [n_sp[g] - i0_sp[g] for g in range(G)]
        I = list(i0_sp)
        t, gi = 0.0, 0
        pk = list(I)
        while sum(I) > 0 and t < t_max:
            lam = [sum(beta[g][h] * I[h] / n_sp[h] for h in range(G)) for g in range(G)]
            rates = [lam[g] * S[g] for g in range(G)] + [gamma_sp[g] * I[g] for g in range(G)]
            a0 = sum(rates)
            dt = rng.exponential(1 / a0)
            while gi < len(grid) and grid[gi] < t + dt:
                curves[r, :, gi] = I
                gi += 1
            t += dt
            u = rng.random() * a0
            k = 0
            while u >= rates[k]:
                u -= rates[k]
                k += 1
            if k < G:
                S[k] -= 1
                I[k] += 1
                pk[k] = max(pk[k], I[k])
            else:
                I[k - G] -= 1
        peaks[r] = pk
    return grid, curves, peaks


def gillespie_superspreader(n_runs, k_s, n=1000, i0=5, beta=BETA, gamma=GAMMA, t_max=300.0, seed=11, grid_dt=0.5):
    """SIR homogêneo com infecciosidade individual ν ~ Gama(k_s, média 1) (Lloyd-Smith et al. 2005)."""
    rng = np.random.default_rng(seed)
    grid = np.arange(0, t_max + 1e-9, grid_dt)
    out = []
    for r in range(n_runs):
        nus = list(rng.gamma(k_s, 1 / k_s, size=i0))
        S, t, gi, tot = n - i0, 0.0, 0, 0
        curve = np.zeros(len(grid))
        pk, tpk = i0, 0.0
        while nus and t < t_max:
            sum_nu = sum(nus)
            a1 = beta * S * sum_nu / n
            a2 = gamma * len(nus)
            a0 = a1 + a2
            dt = rng.exponential(1 / a0)
            while gi < len(grid) and grid[gi] < t + dt:
                curve[gi] = len(nus)
                gi += 1
            t += dt
            if rng.random() * a0 < a1:
                S -= 1
                tot += 1
                nus.append(rng.gamma(k_s, 1 / k_s))
                if len(nus) > pk:
                    pk, tpk = len(nus), t
            else:
                nus.pop(rng.integers(len(nus)))
        out.append((tot, pk, tpk, curve))
    return grid, out


# ---------------------------------------------------------------- relatório
def main():
    if "--multi" in sys.argv:
        beta = [[0.3, 0.1], [0.12, 0.2]]
        grid, curves, peaks = gillespie_multi(3000, beta, [400, 600], [10, 5], [0.1, 0.12])
        for g in range(2):
            mc = curves[:, g, :].mean(axis=0)
            i = int(np.argmax(mc))
            print(f"multi espécie {g}: pico da curva média {mc[i]:.2f} em {grid[i]:.1f}; média dos picos {peaks[:, g].mean():.2f}")
        return
    if "--super" in sys.argv:
        for ks in [0.0, 0.5]:
            if ks == 0.0:
                g, runs = gillespie_superspreader(3000, 1e9)
            else:
                g, runs = gillespie_superspreader(3000, ks)
            big = [x for x in runs if x[0] >= 50]
            print(f"superespalhadores k={ks or 'inf'}: extinção {1 - len(big) / len(runs):.4f}; "
                  f"grandes: pico {np.mean([x[1] for x in big]):.2f}, t do pico {np.mean([x[2] for x in big]):.2f}, "
                  f"novas infecções {np.mean([x[0] for x in big]):.1f}; "
                  f"pico da curva média (todas) {np.max(np.mean([x[3] for x in runs], axis=0)):.2f}")
        return

    s0, i0 = (N - I0) / N, I0 / N
    r0 = BETA / GAMMA
    out = []
    P = out.append
    P(f"# Valores esperados (oráculo independente), N={N:g}, I0={I0:g}, β={BETA}, γ={GAMMA}, "
      f"σ={SIGMA}, ω={OMEGA:.6f}, ν={NU}, ε={EPS}, μ={MU}")

    # SIR
    ts, ys = rk45(sir(), [N - I0, I0, 0.0], TMAX)
    tp, ip = peak(ts, ys, 1)
    fs, sinf = final_size_exact(r0, s0, i0)
    P("\n## SIR")
    P(f"R0 = β/γ = {r0:.6f}")
    P(f"pico analítico (invariante) = {N * sir_peak_analytic(r0, s0, i0):.4f}")
    P(f"pico numérico = {ip:.4f} em t = {tp:.4f} d")
    P(f"novas infecções (exata, I0 finito): {N * fs:.4f}  (fração de N {fs:.6f}); S∞ = {N * sinf:.4f}")
    P(f"tamanho final no limite I0→0 (z=1−e^(−R0 z)): {final_size_limit(r0):.6f}")
    P(f"R(t_max={TMAX:g}) numérico = {ys[-1, 2]:.4f};  S(t_max) = {ys[-1, 0]:.4f};  I(t_max) = {ys[-1, 1]:.6f}")
    P(f"conservação |S+I+R−N| máx = {np.max(np.abs(ys.sum(axis=1) - N)):.2e}")
    P(f"imunidade de rebanho 1−1/R0 = {1 - 1 / r0:.6f}")
    P(f"taxa de crescimento inicial r = β−γ = {BETA - GAMMA:.6f}/d; tempo de duplicação {math.log(2) / (BETA - GAMMA):.4f} d")

    # SIS
    ts, ys = rk45(sis(), [N - I0, I0], TMAX)
    err = max(abs(ys[i, 1] - sis_logistic(t)) for i, t in enumerate(ts))
    P("\n## SIS")
    P(f"I* = N(1−1/R0) = {N * (1 - 1 / r0):.4f};  S* = N/R0 = {N / r0:.4f}")
    P(f"logística analítica I(10) = {sis_logistic(10):.6f}, I(50) = {sis_logistic(50):.6f}, I(200) = {sis_logistic(200):.6f}")
    P(f"oráculo RK45 vs logística: erro máx = {err:.2e}")
    P("convergência monotônica (sem oscilação), K&R §2.3")

    # SIRS
    ts, ys = rk45(sirs(), [N - I0, I0, 0.0], 5000.0)
    istar = (OMEGA + MU) * (1 - 1 / r0) / (OMEGA + MU + GAMMA)
    P("\n## SIRS")
    P(f"S* = N/R0 = {N / r0:.4f};  I* = N(ω+μ)(1−1/R0)/(ω+μ+γ) = {N * istar:.4f};  "
      f"R* = {N * (1 - 1 / r0 - istar):.4f}")
    P(f"numérico em t=5000: S={ys[-1, 0]:.4f} I={ys[-1, 1]:.4f} R={ys[-1, 2]:.4f}")
    tp, ip = peak(ts[ts < 200], ys[ts < 200], 1)
    P(f"primeiro pico I = {ip:.4f} em t = {tp:.4f}")
    # período das oscilações amortecidas: autovalores do jacobiano no equilíbrio (μ=0, S+I+R=N)
    S_, I_ = N / r0, N * istar
    J = np.array([[-BETA * I_ / N - OMEGA, -BETA * S_ / N - OMEGA],
                  [BETA * I_ / N, BETA * S_ / N - GAMMA]])
    ev = np.linalg.eigvals(J)
    P(f"autovalores no equilíbrio: {ev[0]:.6f}, {ev[1]:.6f}  → período ≈ {2 * math.pi / abs(ev[0].imag):.2f} d, "
      f"amortecimento e-fold ≈ {1 / abs(ev[0].real):.2f} d")

    # SEIR
    P("\n## SEIR")
    for kE, kI in [(1, 1), (3, 1), (1, 3), (3, 3)]:
        y0 = np.zeros(2 + kE + kI)
        y0[0] = N - I0
        y0[1 + kE] = I0  # infectados iniciais no 1º estágio infeccioso
        ts, ys = rk45(seir_erlang(kE=kE, kI=kI), y0, 400.0)
        Iidx = list(range(1 + kE, 1 + kE + kI))
        tp, ip = peak(ts, ys, Iidx)
        r = growth_rate_seir_erlang(BETA, SIGMA, GAMMA, kE, kI)
        P(f"k_E={kE} k_I={kI}: R0={r0_seir_erlang(BETA, SIGMA, GAMMA, 0.0, kE, kI):.6f}; pico I={ip:.4f} em t={tp:.4f}; "
          f"R(400)={ys[-1, -1]:.4f}; r={r:.6f}/d")
        # mesma coisa, mas semeando E
        y0b = np.zeros_like(y0)
        y0b[0] = N - I0
        y0b[1] = I0
        ts2, ys2 = rk45(seir_erlang(kE=kE, kI=kI), y0b, 400.0)
        tp2, ip2 = peak(ts2, ys2, Iidx)
        P(f"           (se I0 for semeado em E: pico I={ip2:.4f} em t={tp2:.4f}; R(400)={ys2[-1, -1]:.4f})")
    P(f"tamanho final idêntico ao SIR (exato): {N * fs:.4f} novas infecções, para qualquer σ, k_E, k_I com μ=0")
    for mu in [1 / (365 * 2), 1 / (365 * 10)]:
        P(f"μ={mu:.6g}: R0 SEIR = βσ/((σ+μ)(γ+μ)) = {BETA * SIGMA / ((SIGMA + mu) * (GAMMA + mu)):.6f}; "
          f"Erlang kE=3,kI=3: {r0_seir_erlang(BETA, SIGMA, GAMMA, mu, 3, 3):.6f}")
        R0m = BETA * SIGMA / ((SIGMA + mu) * (GAMMA + mu))
        P(f"   equilíbrio K&R 2.53–2.55: S*={N / R0m:.4f} E*={N * mu * (mu + GAMMA) / (BETA * SIGMA) * (R0m - 1):.4f} "
          f"I*={N * mu / BETA * (R0m - 1):.4f}")

    # SIRV
    P("\n## SIRV (ν = taxa de vacinação de S; ε = eficácia; p0 = cobertura inicial)")
    for p0 in [0.0, 0.5]:
        for kind in ["aon", "leaky"]:
            if kind == "aon":
                V0 = EPS * p0 * N
                S0 = N - I0 - V0
            else:
                V0 = p0 * N
                S0 = N - I0 - V0
            # p0 aplicado à população inteira menos I0 seria outra convenção; ver documento
            ts, ys = rk45(sirv(kind), [S0, I0, 0.0, V0], TMAX)
            tp, ip = peak(ts, ys, 1)
            reff0 = r0 * (S0 + (0 if kind == "aon" else (1 - EPS) * V0)) / N
            P(f"{kind:5s} p0={p0}: R_eff(0)={reff0:.6f}; pico I={ip:.4f} em t={tp:.4f}; R(200)={ys[-1, 2]:.4f}; "
              f"V(200)={ys[-1, 3]:.4f}")
    pc = (1 - 1 / r0) / EPS
    P(f"cobertura crítica p_c = (1−1/R0)/ε = {pc:.6f}  (K&R eq. 8.14 com δ=0; >1 ⇒ impossível)")
    # final size two-group, leaky, nu = 0: equivalência AON vs leaky
    for kind in ["aon", "leaky"]:
        p0 = 0.5
        ts, ys = rk45(sirv(kind, nu=0.0), [N - I0 - (EPS * p0 * N if kind == "aon" else p0 * N), I0, 0.0,
                                           EPS * p0 * N if kind == "aon" else p0 * N], 2000.0)
        P(f"ν=0, p0=0.5, {kind}: R(∞)={ys[-1, 2]:.4f}; V(∞)={ys[-1, 3]:.4f}")
    P("(mesmo R_eff(0) nos dois, tamanhos finais diferentes: assinatura da distinção leaky × tudo-ou-nada)")
    # DFE vacinado e ν crítico com perda de imunidade vacinal ω_v e demografia μ
    for w, mu in [(1 / 365, 0.0), (1 / 365, 1 / 3650)]:
        nu_c_aon = (w + mu) * (r0 - 1) / EPS
        den = r0 * EPS - r0 + 1
        nu_c_leaky = (w + mu) * (r0 - 1) / den if den > 0 else float("inf")
        P(f"ω_v={w:.6f} μ={mu:.6f}: ν_c tudo-ou-nada = (ω_v+μ)(R0−1)/ε = {nu_c_aon:.6f}/d; "
          f"ν_c leaky = (ω_v+μ)(R0−1)/(1−R0(1−ε)) = {nu_c_leaky:.6f}/d")

    # Extinção precoce
    P("\n## Probabilidade de extinção precoce (processo de ramificação, μ=0)")
    for R in [1.5, 2.0, 3.0]:
        qs = {k: extinction_q(pgf_erlang(R, k)) for k in [1, 2, 3, 10, math.inf]}
        P(f"R0={R}: q(k_I=1)={qs[1]:.6f} [=1/R0], k_I=2: {qs[2]:.6f}, 3: {qs[3]:.6f}, 10: {qs[10]:.6f}, "
          f"fixo: {qs[math.inf]:.6f};  I0=5 (k_I=1): {qs[1] ** 5:.6f}")
    P("latência (qualquer k_E) não altera q com μ=0; SIS/SIRS têm o mesmo q que o SIR no início.")
    for ks in [0.1, 0.5, 1.0]:
        q = extinction_q(pgf_superspreader(2.0, ks, 1))
        P(f"superespalhadores R0=2, k_s={ks}, k_I=1: q≈{q:.4f}; Var(Z)={offspring_var_superspreader(2.0, ks, 1):.3f}")

    # Gillespie
    if "--gillespie" in sys.argv:
        P("\n## Gillespie SIR (N=1000, β=0.3, γ=0.1)")
        for i0g in [1, 2, 5]:
            grid, curves, peaks, sizes = gillespie_sir(4000, i0=i0g, seed=100 + i0g)
            minor = sizes < 50
            P(f"I0={i0g}: extinção (tamanho<50) = {minor.mean():.4f} (teoria {(1 / r0) ** i0g:.4f}); "
              f"pico da curva média = {curves.mean(axis=0).max():.2f}; "
              f"média dos picos (todas) = {peaks.mean():.2f}; média dos picos (grandes) = {peaks[~minor].mean():.2f}; "
              f"pico da curva média (grandes) = {curves[~minor].mean(axis=0).max():.2f}")
    print("\n".join(out))


if __name__ == "__main__":
    main()
