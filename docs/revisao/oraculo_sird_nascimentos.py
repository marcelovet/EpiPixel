"""Oráculo independente: tamanho final do SIRD, SIRD com nascimentos (Gillespie) e o ZIP do A40.
Uso: python3 oraculo_sird_nascimentos.py [pasta onde gravar nulo.zip]"""
import sys, zipfile
import numpy as np

def ode(be,g,a,k,dens,I0=5,T=2000,h=.05):
    y=np.zeros(k+3); y[0]=1000-I0; y[1]=I0
    def f(y):
        S=y[0];I=y[1:k+1];R=y[k+1]; N=1000 if dens else S+I.sum()+R; L=be*S*I.sum()/N
        d=np.zeros_like(y); d[0]=-L; d[1:k+1]=-(k*g+a)*I; d[1]+=L; d[2:k+1]+=k*g*I[:-1]; d[k+1]=k*g*I[-1]; d[k+2]=a*I.sum(); return d
    for _ in range(int(T/h)):
        p=f(y);q=f(y+h/2*p);r=f(y+h/2*q);s=f(y+h*r); y=y+h/6*(p+2*q+2*r+s)
    return 1-y[0]/1000
def th(be,g,a,k,dens,s0=.995):
    fat=1-(k*g/(k*g+a))**k; R0=be*fat/a; lo,hi=0,1
    for _ in range(100):
        z=(lo+hi)/2; e=np.exp(-R0*z) if dens else (1-fat*z)**(R0/fat)
        lo,hi=(z,hi) if z-1+s0*e<0 else (lo,z)
    return z
for c in [(.3,.1,.05,1),(.3,.1,.05,3),(.3,.1,.1,2),(.6,.05,.15,5),(.3,.1,.3,1)]:
    print(c,[ (round(ode(*c,d),5),round(th(*c,d),5)) for d in (0,1)])

rng=np.random.default_rng(7)
def run(M,be=.3,g=.1,a=.05,mu=.01,I0=50,T=200.,N=1000):
    S=np.full(M,N-I0);I=np.full(M,I0);R=np.zeros(M,int);D=np.zeros(M,int);C=np.zeros(M,int);t=np.zeros(M);on=np.ones(M,bool)
    while on.any():
        n=np.maximum(S+I+R,1)
        # morte natural de I ou R = nascimento em S (população viva constante)
        rt=np.stack([be*S*I/n,g*I,a*I,mu*I,mu*R]); c=rt.cumsum(0); tot=c[-1]
        dt=rng.exponential(size=M)/np.maximum(tot,1e-300); t=t+dt; on&=(t<T)&(tot>0)
        k=(rng.random(M)*tot>=c).sum(0); e=[on&(k==j) for j in range(5)]
        S+=-1*e[0]+e[3]+e[4]; I+=1*e[0]-e[1]-e[2]-e[3]; R+=1*e[1]-e[4]; D+=e[2]; C+=e[0]
    return S,I,R,D,C
r=run(4000)
# rodadas sem infecção: R ainda decai para S até o dia 200 (ignorado acima): só I, D e casos são comparáveis nelas
print('Gillespie S I R D casos',[f'{x.mean():.2f}±{x.std()/4000**.5:.2f}' for x in r],'extintas',(r[1]==0).mean(), 'S só ativas',r[0][r[1]>0].mean())

if len(sys.argv) > 1:
    path = sys.argv[1] + "/nulo.zip"
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("metadados.json#x", b" " * 300_000_000)
        z.writestr("metadados.json", b"{}")
    data = open(path, "rb").read().replace(b"metadados.json#x", b"metadados.json\0x")
    open(path, "wb").write(data)
