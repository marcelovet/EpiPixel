"""Oráculo da revisão das missões: chance de a nota sair acima do sucesso real, e o efeito de
tentar vários planos nas mesmas 100 epidemias. Sem usar o motor."""
import random
from math import comb


def tail(n, k, p):
    return sum(comb(n, i) * p**i * (1 - p) ** (n - i) for i in range(k, n + 1))


print("75% real, passar: n=40", round(tail(40, 32, .75), 3), " n=100", round(tail(100, 80, .75), 3))
for p in (.90, .925, .942, .95):
    print(f"sucesso real {p}: terceira estrela com probabilidade {tail(100, 95, p):.2f}")
# Tentativas: m planos, todos com o mesmo sucesso real. Independentes (limite superior) e com
# correlação entre planos nas mesmas epidemias (metade das epidemias dá o mesmo resultado a todos).
rng = random.Random(1)
for p, cut in ((.75, 80), (.925, 95)):
    for m in (1, 3, 5, 10):
        hits = [0, 0]
        for _ in range(4000):
            common = [rng.random() < p if rng.random() < .5 else None for _ in range(100)]
            for mode in (0, 1):
                best = max(sum(common[i] if mode and common[i] is not None else rng.random() < p for i in range(100)) for _ in range(m))
                hits[mode] += best >= cut
        print(f"real {p}, corte {cut}, {m} planos: independentes {hits[0] / 4000:.2f}; meio correlacionados {hits[1] / 4000:.2f}")
