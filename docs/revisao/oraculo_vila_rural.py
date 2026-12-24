"""Oráculo independente da Vila rural: Gillespie SIR com 4 espécies, sem espaço, e tamanho das cadeias.

Uso: python3 -I oraculo_vila_rural.py. Os beta equivalentes do mapa vêm de harness_vila_rural.gd, CASO=edo.
Cães -> cães = 0,06 desde a versão 4a89b25 (antes, 0,1). Ordem: pessoas, bovinos, cães, fauna; B[g][h] = de h para g, por frequência (I_h/N_h)."""
import numpy as np
N = np.array([500, 120, 100, 100.0]); G = 0.1
B0 = np.array([0.05, 0.002525, 0.006939, 0.0003, 0.0, 0.2, 0.0, 0.005773, 0.0, 0.0, 0.06, 0.012248, 0.0, 0.0, 0.0, 0.2]).reshape(4, 4)


def ssa(rng, B, I0, runs):
    S = np.tile(N, (runs, 1)) - I0; I = np.tile(np.array(I0, float), (runs, 1))
    while True:
        on = I.sum(1) > 0
        if not on.any():
            return N - S
        inf = S * ((I / N) @ B.T); rec = G * I
        r = np.concatenate([inf, rec], 1); c = np.cumsum(r, 1)
        u = rng.random(runs) * c[:, -1]
        k = np.minimum((c <= u[:, None]).sum(1), 7)
        w = np.flatnonzero(on); g = k[w] % 4; new = k[w] < 4
        S[w[new], g[new]] -= 1; I[w[new], g[new]] += 1; I[w[~new], g[~new]] -= 1


def show(name, x):
    print("%-22s casos %s ± %s; surto em bovinos (>= 12) %.2f; mediana bovinos %.0f" % (
        name, np.round(x.mean(0), 1), np.round(x.std(0) / len(x) ** .5, 1), (x[:, 1] >= 12).mean(), np.median(x[:, 1])))


rng = np.random.default_rng(42)
show("padrão", ssa(rng, B0, [0, 0, 0, 5], 4000))
B = B0.copy(); B[3, 3] = 0; show("fauna->fauna = 0", ssa(rng, B, [0, 0, 0, 5], 4000))
B = B0.copy(); B[1, 3] = B[2, 3] = 0; show("fauna->bov., cães = 0", ssa(rng, B, [0, 0, 0, 5], 4000))
show("1 bovino infectado", ssa(rng, B0, [0, 1, 0, 0], 4000))
# Cadeias dos 5 casos iniciais no SIR padrão (R0 = 3, N = 1000), sem espaço nem superespalhadores.
big, small, zero = [], [], 0
for _ in range(2000):
    s, y = 995, np.ones(5); c = np.zeros(5)
    while y.sum() > 0:
        if rng.random() * (0.3 * s / 1000 + G) < 0.3 * s / 1000:
            j = np.searchsorted(np.cumsum(y), rng.random() * y.sum(), side="right"); y[j] += 1; c[j] += 1; s -= 1
        else:
            j = np.searchsorted(np.cumsum(y), rng.random() * y.sum(), side="right"); y[j] -= 1
    if c.sum() > 100:
        big.append(c.max() / c.sum()); small.append(c.min()); zero += c.min() == 0
print("cadeias: a maior tem em média %.0f%% dos casos; em %.0f%% das rodadas alguma tem 0 casos" % (100 * np.mean(big), 100 * zero / len(big)))
