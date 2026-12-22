#!/usr/bin/env python3
"""Viés dos esquemas de passo de tempo no pico do SIR, sem acaso (05-parecer-desenvolvimento.md, §2).

Aplica a cada esquema os valores esperados, em vez de sorteios, e compara o pico com a EDO
integrada por RK4 com passo fino:
  ref  cadeia binomial antiga da referência (P = taxa·h);
  abm  laço do ABM: new=False, uma infecção por passo, datada em Δt/2 (antigo);
       new=True, meia infecção antes e depois de cada medida de pressão (atual).
Uso: python3 -I docs/revisao/esquemas_sem_acaso.py
"""
import math
def ode(b,g,k,N=1000.,I0=5.,T=60.,h=.002):
    y=[N-I0,I0]+[0]*(k-1); pk=0
    def F(y):
        I=sum(y[1:]); inf=b*y[0]*I/N; d=[-inf,inf-k*g*y[1]]
        for j in range(2,k+1): d.append(k*g*(y[j-1]-y[j]))
        return d
    for _ in range(int(T/h)):
        a=F(y);c=F([u+h/2*v for u,v in zip(y,a)]);d=F([u+h/2*v for u,v in zip(y,c)]);e=F([u+h*v for u,v in zip(y,d)])
        y=[u+h/6*(p+2*q+2*r+s) for u,p,q,r,s in zip(y,a,c,d,e)]; pk=max(pk,sum(y[1:]))
    return pk
def ref(b,g,k,h,N=1000.,I0=5.,T=60.):   # Euler: P=taxa*h
    S=N-I0; I=[I0]+[0]*(k-1); pk=0
    for _ in range(int(T/h)):
        inf=S*b*sum(I)/N*h; out=[k*g*h*x for x in I]
        S-=inf; I=[I[j]-out[j]+(out[j-1] if j else inf) for j in range(k)]; pk=max(pk,sum(I))
    return pk
def surv(t,g,k):
    x=k*g*t; return math.exp(-x)*sum(x**i/math.factorial(i) for i in range(k))
def abm(b,g,k,dt,N=1000.,I0=5.,T=60.,new=True):
    n=int(T/dt); sv=[surv(j*dt,g,k) for j in range(n+2)]; svh=[surv((j+.5)*dt,g,k) for j in range(n+2)]
    S=N-I0; coh=[I0]+[0.]*(n+1); pk=0; P=b*I0/N
    # coh[j]: infectados datados no instante de grade j
    for t in range(n):
        if new:
            a=S*(1-math.exp(-P*dt/2)); S-=a; coh[t]+=a if t else 0
            extra=a if t==0 else 0
            if t==0: coh0=a
            I=sum(coh[j]*sv[t+1-j] for j in range(t+1)) + (coh0*sv[t+1])
            fr=(coh[t]+(coh0 if t==0 else 0)) if t else coh0
            P=b*(I+.5*fr*sv[1])/N
            d=S*(1-math.exp(-P*dt/2)); S-=d; coh[t+1]+=d; pk=max(pk,I+d)
        else:
            I=sum(coh[j]*(svh[t-j] if j else sv[t]) for j in range(t+1)) if t else I0
            pk=max(pk,I); inf=S*(1-math.exp(-b*I/N*dt)); S-=inf; coh[t+1]+=inf
            # coorte j>0 infectada em (j-1/2)dt
    return pk
for k in (1,3):
    ex=ode(.3,.1,k)
    print("k_I=%d exato %.2f"%(k,ex))
    for f in (1,3,5):
        h=.1/ max(1, math.ceil(max(1,.1*max(3*.1*f if k==3 else .1*f,.3*f)/.1-1e-9)))
        T=60./f
        print("  f=%d referência(h=%.3f) %+.2f%% | ABM antigo %+.2f%% | ABM novo %+.2f%%"%(f,h,100*(ref(.3*f,.1*f,k,h,T=T)/ex-1),100*(abm(.3*f,.1*f,k,.1,T=T,new=False)/ex-1),100*(abm(.3*f,.1*f,k,.1,T=T)/ex-1)))
