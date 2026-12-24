"""Oráculo independente da 2ª entrega da Fase 4: números dos tutoriais por RK4 próprio (sem ler o motor).

Uso: python3 -I oraculo_aprender.py. N = 1000, I0 = 5, beta = 0,3, gama = 0,1, 200 dias, salvo indicação."""
import numpy as np


def run(f, y, T, h=0.01):
    ys = [np.array(y, float)]
    for _ in range(int(round(T / h))):
        y = ys[-1]; k1 = f(y); k2 = f(y + h/2*k1); k3 = f(y + h/2*k2); k4 = f(y + h*k3)
        ys.append(y + h/6*(k1 + 2*k2 + 2*k3 + k4))
    return np.array(ys), np.arange(len(ys)) * h


def model(b=.3, g=.1, w=0., sg=None, sis=False, prot=0., T=200., N=1000., I0=5.):
    """Estados S, E, I, R, casos. sg = None: sem período latente."""
    def f(y):
        S, E, I, R, C = y; inf = b*S*I/N; on = inf if sg is None else sg*E; rec = g*I
        return np.array([-inf + w*R + (rec if sis else 0), inf - on, on - rec, (0 if sis else rec) - w*R, inf])
    y, t = run(f, [(N - I0)*(1 - prot), 0, I0, 0, 0], T)
    k = y[:, 2].argmax()
    return y, t, "pico %.1f no dia %.1f; I final %.2f; S final %.1f; casos %.1f; infectados %.2f%%" % (
        y[k, 2], t[k], y[-1, 2], y[-1, 0], y[-1, 4], 100*(y[-1, 4] + I0)/N)


for name, kw in [("SIR", {}), ("SIR g=0,2", dict(g=.2)), ("SIS", dict(sis=True)), ("SIS g=0,2", dict(sis=True, g=.2)),
                 ("SIS g=0,35", dict(sis=True, g=.35)), ("SIRS w=0,01", dict(w=.01, T=300.)), ("SIRS w=0,02", dict(w=.02, T=1500.)),
                 ("SIRS w=0,05", dict(w=.05, T=300.)), ("SEIR", dict(sg=.2)), ("SEIR s=0,1", dict(sg=.1)),
                 ("SIRV p0=0,5", dict(prot=.45)), ("SIRV p0=0,8", dict(prot=.72)), ("SIRV p0=1, e=0,6", dict(prot=.6))]:
    y, t, text = model(**kw)
    print("%-17s %s" % (name, text))
    if name == "SIRS w=0,01":
        I = y[:, 2]; i = np.flatnonzero((I[1:-1] - I[:-2]) * (I[2:] - I[1:-1]) < 0) + 1
        print("   extremos de I (dia, valor):", [(round(t[k]), round(I[k], 1)) for k in i])
for R0, e in [(3, .9), (5, .9), (3, .6)]:
    print("cobertura crítica R0=%g, e=%g: %.1f%%" % (R0, e, 100*(1 - 1/R0)/e))

# Cobertura do intervalo de 95% da diferença B - A (SIR, seeds independentes), pela cadeia de saltos exata.
def jump(rng, R0, runs, N=1000, I0=5):
    S = np.full(runs, N - I0); I = np.full(runs, I0); pk = I.copy()
    while (I > 0).any():
        on = I > 0
        inf = on & (rng.random(runs) < R0*S/N / (R0*S/N + 1))
        S -= inf; I += np.where(inf, 1, -1) * on; pk = np.maximum(pk, I)
    return np.stack([N - I0 - S, pk], 1).astype(float)


T975 = {20: 2.093, 40: 2.023, 100: 1.984}
rng = np.random.default_rng(7); A = jump(rng, 3, 40000)
print("extinção (até 10%% de N), R0 = 3: %.2f%%" % (100*(A[:, 0] < 95).mean()))
for g in (.105, .15, .2):
    B = jump(rng, .3/g, 40000)
    print("gama = %g: extinção %.1f%%; diferença exata: casos %.1f, pico %.1f; pico médio de B %.1f (sem as extintas, %.1f)" % (
        g, 100*(B[:, 0] < 95).mean(), *(B - A).mean(0), B[:, 1].mean(), B[B[:, 0] >= 95, 1].mean()))
    for col, what in enumerate(("casos", "pico")):
        D = B[:, col] - A[:, col]; true = D.mean()
        for n in (20, 100):
            x = D[rng.integers(0, len(D), (4000, n))]; m = x.mean(1); se = x.std(1, ddof=1) / n**.5
            boot = np.array([np.percentile(r[rng.integers(0, n, (400, n))].mean(1), [2.5, 97.5]) for r in x[:1500]])
            print("   %s, n = %d: normal %.1f%%, t %.1f%%, bootstrap %.1f%%" % (what, n, 100*(abs(m - true) < 1.96*se).mean(),
                100*(abs(m - true) < T975[n]*se).mean(), 100*((boot[:, 0] <= true) & (boot[:, 1] >= true)).mean()))
