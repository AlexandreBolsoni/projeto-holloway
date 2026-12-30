import sys; from lib import *
W=sys.argv[1]; r=rng(21)
V={"a":(730,1150,2450),"e":(500,1750,2500),"i":(310,2100,2900),"o":(480,880,2400),"u":(340,760,2300),"A":(620,1080,2500)}
def fala(sil,f0=98,rate=.165,fim=True): # silabas -> murmurio grave
    ts=[]; t=.04
    for i,s in enumerate(sil):
        if s=="-": t+=.20; continue
        d=rate*r.uniform(.85,1.25)*(1.5 if i==len(sil)-1 or sil[i+1]=="-" else 1); ts.append((t,d,s)); t+=d
    n=int((t+.15)*SR); q=np.arange(n)/SR; tc=[a+b*.45 for a,b,_ in ts]; F=[np.interp(q,tc,[V[s][k] for _,_,s in ts]) for k in range(3)]; F=[filt(np.pad(x,(0,0),"edge"),lp(14,1)) if False else x for x in F]
    e=np.zeros(n)
    for a,d,s in ts: u=np.clip((q-a)/d,0,1); e=np.maximum(e,np.where((q>=a)&(q<a+d),np.sin(np.pi*u)**.55*r.uniform(.8,1),0))
    k=int(.012*SR); e=np.convolve(e,np.hanning(k)/np.hanning(k).sum(),"same")
    jit=filt(r.standard_normal(n),lp(9,1)); jit/=jit.std(); f=f0*(1.10-.22*q/q[-1]+.05*np.sin(TAU*q*1.15)+.035*np.sin(TAU*q*2.7+1)+.008*jit); ph=np.cumsum(f)/SR; o=np.zeros(n)
    for h in range(1,42): fh=h*f; o+=np.sin(TAU*h*ph+h*h*.3)/h**.9*(np.exp(-((fh-F[0])/95)**2)+.55*np.exp(-((fh-F[1])/130)**2)+.28*np.exp(-((fh-F[2])/180)**2)+.03)*(fh<4500)
    c=np.zeros(n)
    for a,d,s in ts[1:]: 
        if r.random()<.55: x=noisehit(.045,1500,4500,r,.014); i=int((a-.018)*SR); c[i:i+len(x)]+=x*r.uniform(.03,.07)
    return o/np.abs(o).max()*e+c
def radio(x,a,b,dr,hiss,ab,fe):
    n=len(x); pad=int(.16*SR); y=np.concatenate([np.zeros(pad),x,np.zeros(int(.22*SR))]); y=y+r.standard_normal(len(y))*hiss; y=filt(np.tanh(y*dr)/np.tanh(dr),bp(a,b,5)); t=np.arange(len(y))/SR; y*=np.clip(t/.01,0,1)*np.clip((t[-1]-t)/.012,0,1)
    y[:len(ab)]+=ab; y[-len(fe):]+=fe; return y
tk=lambda f:modes(.06,[(f,.35,.007),(f*2.1,.18,.004),(f*.45,.30,.012)])
squ=lambda d,g:filt(noisehit(d,700,3400,r,d*.45),lp(3500))*g
S1=list("aeoa")+["-"]+list("eAoiea"); S2=list("oeaia")+["-"]+list("euao")
if W=="r1": x=radio(fala(S1,96),330,2700,2.2,.020,np.pad(tk(900),(0,2000))+0,squ(.13,.09)); n=len(x); k=np.zeros(n); k[r.integers(0,n,26)]=r.uniform(.4,1,26); x+=filt(k,bp(1000,3500,2))*.9
if W=="r2": x=radio(fala(S2,92),380,3300,1.4,.010,tk(1500),np.concatenate([squ(.09,.10),tk(1300)]))
if W=="r3":
    a=modes(.2,[(1320,.16,.05),(1980,.10,.04)],att=.004); x=radio(fala(S1,100,.155),160,5200,1.05,.002,a,a[::1]*.7)
if W=="rl":
    a=modes(.3,[(587,.25,.08),(880,.16,.07)],att=.004); x=radio(fala(S2,104,.16),140,5600,1.02,.002,a,a*.6)
if W=="so": # so o radio, sem voz
    x=np.concatenate([tk(900),squ(.16,.11),np.zeros(int(.10*SR)),tk(1100)*.7]); x=np.pad(x,(0,4000))
if W=="nota": # duas notas graves
    t=np.arange(int(1.5*SR))/SR; x=np.zeros((2,len(t))); put(x,horn(hz(m("D3")),.35,r),0,.6,-.1,False); put(x,horn(hz(m("A3")),.6,r),.3,.6,.1,False); x=x.mean(0)
if W=="hoje": # repete o jogo: um bipe a cada 5 letras
    w=wave.open(sys.argv[2]); b=np.frombuffer(w.readframes(w.getnframes()),"<i2")/32768; q=np.zeros(int(3.0*SR))
    for i in range(33): p=r.uniform(.94,1.06); z=np.interp(np.arange(0,len(b)-1,p*22050/SR),np.arange(len(b)),b); j=int(i*.0862*SR); q[j:j+len(z)]+=z
    save("voz_hoje",q*.71); sys.exit()
x=verb(np.stack([x,x]),room(.45,4000,9),.10,False).mean(0); save("voz_"+W,fades(level(x,-22),.002,.03))
