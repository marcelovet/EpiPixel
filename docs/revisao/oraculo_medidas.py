"""Oráculo independente das medidas de controle (Fase 3c). Só numpy; não lê o código do jogo.

SIR de mistura homogênea com uso de máscara por tipo (usa / não usa) e isolamento.
  equipe : um tipo só, beta x (1 - e a)^2
  2 tipos: quem usa se infecta menos E transmite menos (o que o ABM faz)
Uso: python3 -I oraculo_medidas.py
"""
import numpy as np

B, G, N, I0 = 0.3, 0.1, 1000, 5


def ode(a, e, tm, d=0.0, ei=0.0, ti=1e9, types=2, T=300.0, h=0.05):
    """Devolve (casos, pico). a: adesão; tm: dia da máscara; d, ei, ti: isolamento."""
    share = np.array([1 - a, a]) if types == 2 else np.array([1.0])
    f = np.array([1.0, 1 - e]) if types == 2 else np.array([1 - e * a])
    S, I, Q = share * (N - I0), share * I0, 0 * share
    c = pk = 0.0

    def rhs(y, t):
        S, I, Q = y
        m = f if t >= tm - 1e-9 else np.ones_like(f)
        iso = d if t >= ti - 1e-9 else 0.0
        lam = B * (m * (I + (1 - ei) * Q)).sum() / N
        new = lam * m * S
        return np.array([-new, new - (G + iso) * I, iso * I - G * Q])
    y = np.array([S, I, Q])
    s0 = S.sum()
    for k in range(int(round(T / h))):
        t = k * h
        # Todos os estágios no trecho que contém o início do passo (mudanças caem na grade).
        k1 = rhs(y, t); k2 = rhs(y + h / 2 * k1, t); k3 = rhs(y + h / 2 * k2, t); k4 = rhs(y + h * k3, t)
        y = y + h / 6 * (k1 + 2 * k2 + 2 * k3 + k4)
        pk = max(pk, y[1].sum() + y[2].sum())
    return s0 - y[0].sum(), pk


def ssa(rng, runs, a, e, tm, d=0.0, ei=0.0, ti=1e9, T=300.0):
    """Gillespie de 2 tipos, vetorizado nas rodadas. Casos e pico de cada rodada."""
    use = rng.binomial(N, a, runs)
    iu = rng.hypergeometric(use, N - use, I0)
    S = np.stack([N - use - (I0 - iu), use - iu]).astype(float)
    I = np.stack([I0 - iu, iu]).astype(float)
    Q = np.zeros_like(I)
    t = np.zeros(runs); cases = np.zeros(runs); pk = np.full(runs, float(I0))
    cuts = sorted({x for x in (tm, ti) if 0 < x < T}) + [T]
    alive = np.ones(runs, bool); idx = np.arange(runs)
    while alive.any():
        m = np.where(t >= tm - 1e-9, 1 - e, 1.0)
        F = np.stack([np.ones(runs), m])
        iso = np.where(t >= ti - 1e-9, d, 0.0)
        lam = B * (F * (I + (1 - ei) * Q)).sum(0) / N
        r = np.concatenate([lam * F * S, G * I, iso * I, G * Q])
        cum = np.cumsum(r, 0); tot = cum[-1]
        nxt = t + rng.exponential(1.0, runs) / np.maximum(tot, 1e-300)
        stop = np.full(runs, T)
        for c in reversed(cuts):
            stop = np.where(t < c - 1e-9, c, stop)
        fire = alive & (nxt < stop)
        t = np.where(alive, np.minimum(nxt, stop), t)
        ev = (rng.random(runs) * tot >= cum).sum(0)
        j = idx[fire]; k = ev[fire] % 2; w = ev[fire] // 2
        q = w == 0; S[k[q], j[q]] -= 1; I[k[q], j[q]] += 1; cases[j[q]] += 1
        q = w == 1; I[k[q], j[q]] -= 1
        q = w == 2; I[k[q], j[q]] -= 1; Q[k[q], j[q]] += 1
        q = w == 3; Q[k[q], j[q]] -= 1
        cur = (I + Q).sum(0); pk = np.maximum(pk, cur)
        alive &= (cur > 0) & (t < T - 1e-9)
    return cases, pk


def ms(x):
    return "%.1f ± %.1f" % (x.mean(), x.std(ddof=1) / np.sqrt(len(x)))


def vaccine(start, rate, stock, only_s, eps=0.9, T=300.0, h=0.05):
    """SIRV leaky; doses só a suscetíveis (jogo) ou a todos os não vacinados, sem triagem."""
    # J e W: infectados/recuperados já vacinados (dose sem efeito), para não repetir a dose.
    S, I, R, J, W, left, c, used = N - I0, float(I0), 0.0, 0.0, 0.0, float(stock), 0.0, 0.0
    V = 0.0
    for k in range(int(T / h)):
        dose = min(rate * h, left) if k * h >= start - 1e-9 else 0.0
        pool = S if only_s else S + I + R
        g = min(dose, pool)
        fs, fi, fr = (1.0, 0.0, 0.0) if only_s else (S / max(pool, 1e-9), I / max(pool, 1e-9), R / max(pool, 1e-9))
        left -= g; used += g
        S -= g * fs; V += g * fs; I -= g * fi; J += g * fi; R -= g * fr; W += g * fr
        lam = B * (I + J) / N
        ns, nv = lam * S * h, (1 - eps) * lam * V * h
        S -= ns; V -= nv; c += ns + nv
        ri, rj = G * I * h, G * J * h
        I += ns - ri; R += ri; J += nv - rj; W += rj
    return c, used


if __name__ == "__main__":
    rng = np.random.default_rng(2026)
    free, fp = ode(0, 0, 1e9)
    print("sem medidas: casos %.1f pico %.1f" % (free, fp))
    print("R com máscara, R0=3:  (1-ea)^2 | 1-2ea+ae^2 (raio espectral)")
    for a, e in [(.7, .4), (.7, .5), (.5, .8), (.5, 1.0)]:
        M = np.outer([1, 1 - e], [1, 1 - e]) * np.array([[1 - a], [a]])
        rho = max(np.linalg.eigvals(3 * M).real)
        print("  a=%.1f e=%.1f: %.3f | %.3f (autovalor %.3f)" % (a, e, 3 * (1 - e * a) ** 2, 3 * (1 - 2 * e * a + a * e * e), rho))
    print("casos/pico: EDO de 1 tipo | EDO de 2 tipos | Gillespie de 2 tipos")
    iso = dict(d=.15, ei=.9)
    for name, a, e, tm, kw in [
            ("a=.7 e=.4 dia 0", .7, .4, 0, {}), ("a=.7 e=.5 dia 0 (padrão)", .7, .5, 0, {}),
            ("a=.5 e=.8 dia 0", .5, .8, 0, {}), ("a=.5 e=1 dia 0", .5, 1., 0, {}),
            ("a=.7 e=.5 dia 20 (padrão)", .7, .5, 20, {}),
            ("exemplo 12/15", .7, .4, 12, dict(iso, ti=15)), ("exemplo 27/30", .7, .4, 27, dict(iso, ti=30))]:
        c1, p1 = ode(a, e, tm, types=1, **kw); c2, p2 = ode(a, e, tm, types=2, **kw)
        c, p = ssa(rng, 3000, a, e, tm, **kw)
        print("  %-26s %6.1f/%5.1f | %6.1f/%5.1f | %s / %s | evitados EDO1 %.0f%% EDO2 %.0f%%" % (
            name, c1, p1, c2, p2, ms(c), ms(p), 100 * (1 - c1 / free), 100 * (1 - c2 / free)))
    c, p = ssa(rng, 3000, 0, 0, 1e9)
    print("  sem medidas (Gillespie): %s / %s" % (ms(c), ms(p)))
    print("vacina leaky eps=0,9, 30/dia, 500 doses: casos (doses usadas) só S | todos os não vacinados, sem triagem")
    base = vaccine(1e9, 0, 0, True)[0]
    for st in (0, 25):
        x, y = vaccine(st, 30, 500, True), vaccine(st, 30, 500, False)
        print("  início %d: %.0f (%.0f), evita %.0f%% | %.0f (%.0f), evita %.0f%%" % (
            st, *x, 100 * (1 - x[0] / base), *y, 100 * (1 - y[0] / base)))
