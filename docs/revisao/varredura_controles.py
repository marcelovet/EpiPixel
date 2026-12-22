#!/usr/bin/env python3
"""Erro do esquema de meio passo na faixa dos controles, sem acaso (07-resposta.md, A12).

Usa as funções de oraculo_treplica.py (do revisor). Primeiro, o erro sem subdivisão com Δt
grande; depois, o pior erro no pico para cada limite L em (taxa mais rápida)·h ≤ L.
Uso: python3 -B docs/revisao/varredura_controles.py   (~6 min)
"""
import importlib.util
import math
import os

_path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "oraculo_treplica.py")
_spec = importlib.util.spec_from_file_location("treplica", _path)
T = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(T)

print("sem subdivisão, Δt alto (controle vai até 1 dia):")
for lab,b,g,dt,TT in (("padrão",.3,.1,.5,60),("padrão",.3,.1,1.,60),("β=2 γ=1",2.,1.,.5,25),("β=2 γ=1",2.,1.,1.,25)):
    ex=T.ode_peak(b,0,1,1,g,TT); print("  SIR %s Δt=%.1f: %+.1f%%"%(lab,dt,100*(T.half_step_peak(b,0,1,1,g,TT,dt)/ex-1)))
print("pior erro no pico, SIR/SEIR, por limite L em (taxa mais rápida)·h ≤ L, Δt=0,1:")
for L in (.1,.05,.025):
    worst=[]
    for b in (.3,.6,1.,1.5,2.):
        for g in (.1,.3,.5,.8,1.):
            if b/g<1.3: continue
            for kE,s in ((0,1.),(1,.2),(1,2.)):
                f=max(b,g,s if kE else 0); n=max(1,math.ceil(f*.1/L-1e-9)); h=.1/n
                TT=min(300,round(40/(b-g))) if not kE else min(300,round(90/(b-g)))
                ex=T.ode_peak(b,kE,s,1,g,TT,h=.01)
                worst.append((100*(T.half_step_peak(b,kE,s,1,g,TT,h) /ex-1),b,g,kE and s,n))
    worst.sort(key=lambda w:-abs(w[0]))
    print("  L=%.3f:"%L," | ".join("%+.2f%% (β=%g γ=%g σ=%s n=%d)"%w for w in worst[:3]),flush=True)
