#!/usr/bin/env python3
"""Oráculo da réplica do revisor (docs/revisao/04-replica.md).

Verifica, sem usar o código do jogo, dois cálculos novos da resposta da equipe:
  1. o equilíbrio endêmico com Erlang e com várias espécies (Equilibrium, A2), por álgebra
     da cadeia linear e bisseção na prevalência, espécie por espécie;
  2. os casos secundários esperados dos casos iniciais (IndexCases, A7), integrando a EDO
     junto com a coorte dos casos iniciais.

Uso: python3 -I docs/revisao/oraculo_replica.py
Dependências: Python 3 + numpy; reutiliza o integrador rk45 de oraculo.py.
"""
import importlib.util
import math
import os

import numpy as np

_spec = importlib.util.spec_from_file_location(
    "oraculo", os.path.join(os.path.dirname(os.path.abspath(__file__)), "oraculo.py"))
oraculo = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(oraculo)
rk45 = oraculo.rk45

YEAR = 365.0


# ---------------------------------------------------------------- 1. equilíbrio
def stationary(lam, n, mu, gamma, k_i, sigma=0.0, k_e=0):
    """Estado estacionário de uma espécie com força de infecção λ fixa (cadeia linear;
    k_e = 0 é SIR). Devolve S, E total, I total, R."""
    s = mu * n / (lam + mu)
    flux = lam * s
    e_tot = 0.0
    for _ in range(k_e):
        stage = flux / (k_e * sigma + mu)
        e_tot += stage
        flux = k_e * sigma * stage
    i_tot = 0.0
    for _ in range(k_i):
        stage = flux / (k_i * gamma + mu)
        i_tot += stage
        flux = k_i * gamma * stage
    return s, e_tot, i_tot, flux / mu


def root(f, lo, hi):
    """Bisseção de f em [lo, hi], f(lo) > 0 > f(hi)."""
    for _ in range(200):
        mid = 0.5 * (lo + hi)
        lo, hi = (mid, hi) if f(mid) > 0 else (lo, mid)
    return 0.5 * (lo + hi)


def population_equilibrium(waifw, species, mu, k_i, sigma=0.0, k_e=0):
    """Duas espécies em que a 0 não se infecta da 1 (waifw[0][1] = 0), como nas duas
    populações de exemplo: resolve p₀ e depois p₁ (prevalências), por bisseção."""
    assert waifw[0][1] == 0.0
    def prev(g, lam):
        sp = species[g]
        return stationary(lam, sp["N"], mu, sp["gamma"], k_i, sigma, k_e)[2] / sp["N"]
    p0 = root(lambda p: prev(0, waifw[0][0] * p) - p, 1e-15, 1.0)
    p1 = root(lambda p: prev(1, waifw[1][0] * p0 + waifw[1][1] * p) - p, 0.0, 1.0)
    out = np.zeros(4)
    for g, lam in ((0, waifw[0][0] * p0), (1, waifw[1][0] * p0 + waifw[1][1] * p1)):
        sp = species[g]
        out += stationary(lam, sp["N"], mu, sp["gamma"], k_i, sigma, k_e)
    return out


# ---------------------------------------------------------------- 2. casos iniciais
def index_cases(waifw, species, mu, k_i, sigma=0.0, k_e=0, t_max=200.0):
    """E = casos secundários esperados por caso inicial, pela EDO: integra o sistema de
    várias espécies com a coorte dos casos iniciais (no 1º estágio de I) ao lado."""
    g_n = len(species)
    width = 1 + k_e + k_i + 1
    i0_total = sum(sp["I0"] for sp in species)
    def f(t, y):
        x = y[:g_n * width].reshape(g_n, width)
        coh = y[g_n * width:-1].reshape(g_n, k_i)
        prev = [x[h, 1 + k_e:1 + k_e + k_i].sum() / species[h]["N"] for h in range(g_n)]
        d = np.zeros_like(y)
        dx = d[:g_n * width].reshape(g_n, width)
        dc = d[g_n * width:-1].reshape(g_n, k_i)
        rate = 0.0
        for g in range(g_n):
            sp = species[g]
            lam = sum(waifw[g][h] * prev[h] for h in range(g_n))
            s = x[g, 0]
            dx[g, 0] = mu * sp["N"] - lam * s - mu * s
            flux = lam * s
            for j in range(k_e):
                dx[g, 1 + j] = flux - (k_e * sigma + mu) * x[g, 1 + j]
                flux = k_e * sigma * x[g, 1 + j]
            for j in range(k_i):
                dx[g, 1 + k_e + j] = flux - (k_i * sp["gamma"] + mu) * x[g, 1 + k_e + j]
                flux = k_i * sp["gamma"] * x[g, 1 + k_e + j]
            dx[g, -1] = flux - mu * x[g, -1]
            inflow = 0.0
            for j in range(k_i):
                dc[g, j] = inflow - (k_i * sp["gamma"] + mu) * coh[g, j]
                inflow = k_i * sp["gamma"] * coh[g, j]
        # infecções causadas pela coorte: suscetíveis de todas as espécies g, fonte h
        for h in range(g_n):
            for g in range(g_n):
                rate += waifw[g][h] * x[g, 0] / species[h]["N"] * coh[h].sum()
        d[-1] = rate
        return d
    y0 = []
    for sp in species:
        st = [0.0] * width
        st[0] = sp["N"] - sp["I0"]
        st[1 + k_e] = sp["I0"]
        y0 += st
    for sp in species:
        c = [0.0] * k_i
        c[0] = sp["I0"] / i0_total
        y0 += c
    y0.append(0.0)
    _, ys = rk45(f, y0, t_max, rtol=1e-10, atol=1e-10, dense=0.5)
    return ys[-1, -1]


def single(n=1000.0, i0=5.0, beta=0.3, gamma=0.1):
    return [[beta]], [{"N": n, "I0": i0, "gamma": gamma}]


DOGS = ([[0.45, 0.0], [0.03, 0.0]],
        [{"N": 400.0, "I0": 2.0, "gamma": 0.2}, {"N": 600.0, "I0": 0.0, "gamma": 0.1}])
CATTLE = ([[0.25, 0.0], [0.03, 0.05]],
          [{"N": 500.0, "I0": 3.0, "gamma": 0.1}, {"N": 500.0, "I0": 0.0, "gamma": 0.1}])


def main():
    print("== 1. Equilíbrio endêmico (somas das espécies): S, E, I, R")
    cases = [
        ("SEIR k=3/3, 10 anos, uma espécie", single(), 1 / (10 * YEAR), 3, 0.2, 3),
        ("SEIR k=3/3, 20 anos, uma espécie", single(), 1 / (20 * YEAR), 3, 0.2, 3),
        ("Cães e humanos, SIR, 5 anos", DOGS, 1 / (5 * YEAR), 1, 0.0, 0),
        ("Bovinos e humanos, SEIR, 10 anos", CATTLE, 1 / (10 * YEAR), 1, 0.2, 1),
        ("Cães e humanos, SEIR k=3/3, 10 anos", DOGS, 1 / (10 * YEAR), 3, 0.2, 3),
        ("Bovinos e humanos, SIR k_I=3, 20 anos", CATTLE, 1 / (20 * YEAR), 3, 0.0, 0),
    ]
    for label, (waifw, sp), mu, k_i, sigma, k_e in cases:
        if len(sp) == 1:
            s_sp = sp[0]
            lam_root = root(lambda p: stationary(waifw[0][0] * p, s_sp["N"], mu, s_sp["gamma"], k_i, sigma, k_e)[2]
                            / s_sp["N"] - p, 1e-15, 1.0)
            v = stationary(waifw[0][0] * lam_root, s_sp["N"], mu, s_sp["gamma"], k_i, sigma, k_e)
        else:
            v = population_equilibrium(waifw, sp, mu, k_i, sigma, k_e)
        print("  %-40s S=%.4f E=%.4f I=%.5f R=%.4f" % (label, *v))

    print("== 2. Casos secundários esperados por caso inicial (EDO), até t = 200")
    for label, (waifw, sp), mu, k_i, sigma, k_e in [
        ("SIR padrão", single(), 0.0, 1, 0.0, 0),
        ("SEIR padrão", single(), 0.0, 1, 0.2, 1),
        ("SIR k_I=3", single(), 0.0, 3, 0.0, 0),
        ("SEIR k=3/3, μ=1/730", single(), 1 / 730, 3, 0.2, 3),
        ("Cães e humanos, SIR", DOGS, 0.0, 1, 0.0, 0),
        ("Cães e humanos, SIR, μ=1/1000", DOGS, 1 / 1000, 1, 0.0, 0),
        ("Bovinos e humanos, SEIR", CATTLE, 0.0, 1, 0.2, 1),
    ]:
        print("  %-40s E=%.4f" % (label, index_cases(waifw, sp, mu, k_i, sigma, k_e)))


if __name__ == "__main__":
    main()
