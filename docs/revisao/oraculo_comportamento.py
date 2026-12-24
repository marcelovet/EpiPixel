"""Oráculo independente da 2ª entrega da Fase 3c. Só numpy; não lê o código do jogo.

Uso: python3 -I oraculo_comportamento.py [edo|medo|casa|viajantes|leaky]
"""
import sys
import numpy as np

B, G, N = 0.3, 0.1, 1000.0


def ode(T=200.0, h=0.02, I0=5.0, mask=None, fear=None, event=None, trav=None, scaled=False):
    """SIR em duas camadas (camada 1: adere/participa). Heun, com histórico para o atraso.

    mask=(a, e, tau, início); fear=(m, h, atraso); event=(a, M, início, fim); trav=(taxa por dia).
    scaled: chegadas x S/N (o viajante imune não vira caso)."""
    a = mask[0] if mask else event[0] if event else 0.0
    S = np.array([1 - a, a]) * (N - I0); I = np.array([1 - a, a]) * I0
    n = int(round(T / h)); prev = np.empty(n + 1); inc = 0.0; imp = 0.0

    def rhs(S, I, k, P):
        t = k * h
        f = np.array([1.0, 1 - mask[1]]) if mask and t >= mask[3] - 1e-9 else np.ones(2)
        lam = B * f * (f * I).sum() / N
        if event and event[2] - 1e-9 <= t < event[3] - 1e-9:
            lam = lam + np.array([0.0, B * (event[1] / event[0] - 1) * I[1] / N])
        if fear:
            q = P if fear[2] == 0 else (prev[k - int(round(fear[2] / h))] if t >= fear[2] - 1e-9 else 0.0)
            lam = lam * (1 - fear[0] * q / (q + fear[1]))
        new = lam * S; dS, dI = -new, new - G * I
        im = 0.0
        if trav and S.sum() > 0:
            im = trav * (S.sum() / N if scaled else min(1.0, S.sum()))
            dS = dS - im * S / S.sum(); dI = dI + im * S / S.sum()
        if mask and mask[2] and t >= mask[3] - 1e-9:
            for x, d in ((S, dS), (I, dI)):
                q = x[1] / mask[2]; d[1] -= q; d[0] += q
        return dS, dI, new.sum() + im, im
    out = np.empty(n + 1)
    for k in range(n + 1):
        out[k] = I.sum(); prev[k] = I.sum() / N
        if k == n:
            break
        s1, i1, c1, m1 = rhs(S, I, k, prev[k])
        S2, I2 = S + h * s1, I + h * i1
        # Segundo estágio: medidas do trecho do início; atraso avaliado no início (erro O(h)).
        s2, i2, c2, m2 = rhs(S2, I2, k, I2.sum() / N)
        S = np.maximum(0, S + h / 2 * (s1 + s2)); I = I + h / 2 * (i1 + i2)
        inc += h / 2 * (c1 + c2); imp += h / 2 * (m1 + m2)
    return inc, out, h, imp


def peaks(y, h):
    k = np.flatnonzero((y[1:-1] > y[:-2]) & (y[1:-1] >= y[2:])) + 1
    return ", ".join("dia %.0f: %.0f" % (i * h, y[i]) for i in k[:4])


def fear_ssa(rng, runs, m, h, frozen, I0=20, T=60.0, dt=0.1):
    """Gillespie; medo sem atraso. frozen: phi fixo em cada passo dt (como a referência do jogo)."""
    S = np.full(runs, N - I0); I = np.full(runs, float(I0)); t = np.zeros(runs)
    pk = I.copy(); held = I / N; nextg = np.full(runs, dt)
    while True:
        on = (I > 0) & (t < T)
        if not on.any():
            return pk
        P = held if frozen else I / N
        a = B * S * I / N * (1 - m * P / (P + h)); b = G * I
        tn = t + rng.exponential(1.0, runs) / np.maximum(a + b, 1e-300)
        cross = on & (tn >= nextg)
        fire = on & ~cross
        pk = np.where(cross, np.maximum(pk, I), pk); held = np.where(cross, I / N, held)
        t = np.where(cross, nextg, np.where(fire, tn, t)); nextg = np.where(cross, nextg + dt, nextg)
        inf = fire & (rng.random(runs) * (a + b) < a); rec = fire & ~inf
        S -= inf; I += inf; I -= rec


def home(rng, runs, fixed, a, r=0.32, d=0.5, size=5, I0=5):
    """Casas de `size`. Todos: r*B em casa e (1-r)*B fora; isolado: só em casa.
    fixed=False: os contatos 'de casa' são sorteados na população toda (o que a EDO supõe)."""
    n = int(N); res = []
    for _ in range(runs):
        st = np.zeros(n, int); st[rng.choice(n, I0, replace=False)] = 1
        will = rng.random(n) < a; iso = np.zeros(n, bool); cases = 0
        inf = list(np.flatnonzero(st == 1))
        while inf:
            i = inf[rng.integers(len(inf))]
            # Taxa máxima por infeccioso B + G + d; eventos nulos para o que não se aplica.
            u = rng.random() * (B + G + d)
            if u < B:
                j = -1
                if u < r * B:
                    j = (i // size) * size + rng.integers(size) if fixed else rng.integers(n)
                    if fixed and j == i:
                        # Corrige a chance de sortear a si mesmo: sorteia outro morador.
                        j = (i // size) * size + (i % size + 1 + rng.integers(size - 1)) % size
                elif not iso[i]:
                    j = rng.integers(n)
                if j >= 0 and st[j] == 0:
                    st[j] = 1; inf.append(j); cases += 1
            elif u < B + G:
                st[i] = 2; inf.remove(i)
            elif will[i]:
                iso[i] = True
        res.append(cases)
    x = np.array(res, float)
    return x.mean(), x.std(ddof=1) / np.sqrt(runs)


what = sys.argv[1:] or ["edo", "medo", "casa", "viajantes", "leaky"]
rng = np.random.default_rng(314)
if "edo" in what:
    c0, y0, h, _ = ode()
    print("sem ações: casos %.0f, %s" % (c0, peaks(y0, h)))
    for name, kw in [("cansaço tau=30", dict(mask=(.9, .7, 30, 15))), ("sem cansaço", dict(mask=(.9, .7, 0, 15))),
                     ("medo atraso 14", dict(fear=(.9, .01, 14))), ("medo atraso 0", dict(fear=(.9, .01, 0))),
                     ("festa dia 12", dict(event=(.3, 5, 12, 13))), ("festa dia 40", dict(event=(.3, 5, 40, 41)))]:
        c, y, h, _ = ode(**kw)
        print("  %-15s casos %.0f (evita %.0f%%), pico %.1f; máximos %s" % (name, c, 100 * (1 - c / c0), y.max(), peaks(y, h)))
if "medo" in what:
    for fr in (False, True):
        p = fear_ssa(rng, 20000, .8, .05, fr)
        print("medo sem atraso, I0=20, phi %s: pico médio %.2f ± %.2f" % ("fixo por passo" if fr else "contínuo", p.mean(), p.std() / 20000 ** .5))
if "casa" in what:
    for fx in (False, True):
        x = [home(rng, 60, fx, a) for a in (0.0, 0.8)]
        print("autoisolamento, contatos de casa %s: casos %.0f ± %.0f -> %.0f ± %.0f, evita %.0f%%" % (
            "com os mesmos 4 moradores" if fx else "ao acaso", *x[0], *x[1], 100 * (1 - x[1][0] / x[0][0])))
if "viajantes" in what:
    for rate in (.5, 5):
        for T in (200, 1000):
            a = ode(T=T, trav=rate); b = ode(T=T, trav=rate, scaled=True)
            print("viajantes %.1f/dia, %d dias: chegadas fixas %.0f casos (%.0f de fora) | x S/N %.0f (%.0f)" % (rate, T, a[0], a[3], b[0], b[3]))
if "leaky" in what:
    # Vacina leaky, I0 = 0, 0,5 viajante/dia: força externa rho/N só em S, ou também em V com (1 - eps).
    for p0, eps in ((0, .5), (.9, .5), (1, .5), (1, .3)):
        out = []
        for ext in (0.0, 1 - eps):
            S, V, I, c, h = N * (1 - p0), N * p0, 0.0, 0.0, 0.01
            f = lambda S, V, I: ((B * I / N + .5 / N) * S, (B * I / N * (1 - eps) + ext * .5 / N) * V, G * I)
            for _ in range(20000):
                a = f(S, V, I); b = f(S - h * a[0], V - h * a[1], I + h * (a[0] + a[1] - a[2]))
                d = [h * (x + y) / 2 for x, y in zip(a, b)]
                S -= d[0]; V -= d[1]; I += d[0] + d[1] - d[2]; c += d[0] + d[1]
            out.append(c)
        print("leaky p0 %.1f eps %.1f: só S %.1f casos | S e (1-eps)V %.1f" % (p0, eps, *out))
