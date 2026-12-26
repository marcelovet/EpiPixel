"""Oráculo da revisão da Fase 5 (Dados): refaz, só com os arquivos exportados, as contas do jogo.
Uso: python3 -I oraculo_dados.py PASTA..."""
import csv
import math
import os
import sys
from collections import defaultdict


def table(path):
    with open(path, encoding="utf-8") as f:
        return list(csv.DictReader(f))


def mean(v):
    return sum(v) / len(v) if v else math.nan


for folder in sys.argv[1:]:
    cases, edges = table(f"{folder}/casos.csv"), table(f"{folder}/transmissao.csv")
    series = [r for r in table(f"{folder}/serie_abm.csv") if r["replica"] == "0"]
    end = float(series[-1]["t"])
    print(f"== {os.path.basename(folder)}: até o dia {end:g}, {len(cases)} infecções, {len(edges)} arestas")
    print("  acumulado confere:", int(float(series[-1]["cumulative_infections"])) == sum(c["origin"] != "initial" for c in cases))
    bad = 0
    for e in edges:
        a, t = cases[int(e["infector_infection_id"])], float(e["t_infection"])
        bad += not (a["agent_id"] == e["infector_id"] and a["t_infectious"] and float(a["t_infectious"]) <= t + 1e-9
                    and (a["t_end"] == "" or t <= float(a["t_end"]) + 0.1 + 1e-9))
    print("  arestas fora da fase infecciosa do transmissor:", bad)
    for reason in ("recovered", "culled", "ongoing"):
        rows = [c for c in cases if c["end_reason"] == reason]
        if rows:
            print(f"  {reason}: {len(rows)}, tempo infeccioso médio",
                  round(mean([float(c["t_end"] or end) - float(c["t_infectious"]) for c in rows if c["t_infectious"]]), 2))
    ended = [float(c["t_end"]) - float(c["t_infectious"]) for c in cases if c["end_reason"] != "ongoing" and c["t_infectious"]]
    print("  exemplo do LEIA-ME (tudo menos ongoing):", round(mean(ended), 2))
    exposed = sum(float(c["t_end"] or end) - float(c["t_infectious"]) for c in cases if c["t_infectious"])
    print("  tempo infeccioso total / curas:", round(exposed / max(1, sum(c["end_reason"] == "recovered" for c in cases)), 2))
    print("  intervalo de geração:", round(mean([float(e["t_infection"]) - float(e["t_infector"]) for e in edges]), 2))
    # Rt de coorte: casos secundários de cada INFECÇÃO, contra a coluna rt.
    secondary, per_agent = defaultdict(int), defaultdict(int)
    for e in edges:
        secondary[int(e["infector_infection_id"])] += 1
        per_agent[e["infector_id"]] += 1
    right, wrong = defaultdict(list), defaultdict(list)
    for i, c in enumerate(cases):
        day = math.floor(float(c["t_infection"]) + 1e-12)
        right[day].append(secondary[i])
        wrong[day].append(per_agent[c["agent_id"]])
    column = {}
    for r in series:
        if r["rt"]:
            column.setdefault(math.floor(float(r["t"])), float(r["rt"]))
    print("  secundários por infecção, todas:", round(mean([secondary[i] for i in range(len(cases))]), 3))
    print("  dia: coluna rt | por infecção | por indivíduo")
    for day in (0, 5, 10, 20, 50, 100, 150, 190):
        if day in column:
            print(f"   {day:4d}: {column[day]:.2f} | {mean(right[day]):.2f} | {mean(wrong[day]):.2f}")
    first = [secondary[i] for i, c in enumerate(cases) if float(c["t_infection"]) <= 5]
    print("  infectados até o dia 5:", len(first), "média", round(mean(first), 2))
