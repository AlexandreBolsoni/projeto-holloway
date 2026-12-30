import sys; from lib import *
W=sys.argv[1]; r=rng(sum(map(ord,W))+3)
def seq(d,parts): # (t,som,ganho)
    X=np.zeros((1,int(d*SR)))
    for t,x,g in parts: i=int(t*SR); e=min(X.shape[1],i+len(x)); X[0,i:e]+=x[:e-i]*g
    return X[0]
def tone(f,d,dc,h=(1,),att=.004,gl=0): n=int(d*SR); t=np.arange(n)/SR; ph=TAU*(f*t+gl*t*t/2); return sum(a*np.sin((k+1)*ph) for k,a in enumerate(h))*np.exp(-t/dc)*np.clip(t/att,0,1)*np.clip((d-t)/.02,0,1)
def tecla(p=1,s=1): # interruptor de baquelite
    j=r.uniform(.97,1.03)*p; return seq(.12,[(0,modes(.05,[(1250*j,.5,.007),(2450*j,.28,.004),(3900*j,.10,.002)]),.7*s),(.011,modes(.08,[(310*j,.8,.016),(760*j,.5,.010),(1700*j,.25,.005)]),.9),(0,noisehit(.03,1500,5000,r,.003),.10)])
def rele(p=1): 
    j=r.uniform(.97,1.03)*p; return seq(.10,[(0,modes(.04,[(1850*j,.5,.005),(3300*j,.3,.003)]),.6),(.007,modes(.07,[(480*j,.8,.013),(1120*j,.5,.008)]),.9)])
def vidro(f,dc=.045): return seq(.45,[(0,tone(f,.45,dc,(1,.12),.003),1),(0,tone(f*2.76,.12,.015,(.18,),.002),1)])
def mar(f,dc=.10): return tone(f,.45,dc,(1,),.002)+tone(f*3.93,.2,.022,(.28,),.001)+noisehit(.02,600,2500,r,.004)[:1]*0 if False else seq(.45,[(0,tone(f,.45,dc,(1,),.002),1),(0,tone(f*3.93,.2,.022,(.28,),.001),1)])
def carimbo(g=1): return seq(.28,[(0,drum(118,.22,r,.10,.35),1.0*g),(0,noisehit(.06,250,1600,r,.012),.16),(.075,noisehit(.12,1800,5200,r,.030),.035)])
def brass(f,d): n=int(d*SR); t=np.arange(n)/SR; e=adsr(n,.05,.18); return osc(T_HD,f*t+.002*np.sin(TAU*5*t))*e*.8+osc(T_HB,f*t)*e*e*.3
if W=="1": S=dict(toque=tecla(),toque2=tecla(.94),toque3=tecla(1.05),confirmar=seq(.45,[(0,carimbo(),1),(.0,tecla(.8),.35)]),voltar=seq(.2,[(0,tecla(.74),.8),(.0,noisehit(.12,900,3200,r,.035),.05)]),
    turno=seq(1.3,[(i*.045,tecla(.9+.02*i),.32+.05*i) for i in range(5)]+[(.27,tone(2093,1.0,.26,(1,.10,.22),.002),.34),(.27,tone(2099,1.0,.2,(1,),.002),.12)]),alerta=seq(1.25,[(0,brass(hz(m("D4")),.34),.7),(.36,brass(hz(m("D4")),.16),.5),(.54,brass(hz(m("G#3")),.65),.75)]),negado=seq(.3,[(0,tecla(.6),.8),(.09,tecla(.56),.7)]))
if W=="2": S=dict(toque=rele(),toque2=rele(.95),toque3=rele(1.06),confirmar=seq(.5,[(0,rele(.8),1),(.05,tone(740,.11,.09,(1,.2,.08),.006),.32),(.15,tone(988,.26,.10,(1,.2,.08),.006),.32)]),voltar=seq(.25,[(0,rele(.72),.9),(.04,tone(494,.16,.05,(1,.2),.005),.22)]),
    turno=seq(1.2,[(i*.062,rele(1+.05*(i%3)),.4) for i in range(9)]+[(.6,tone(587,.5,.18,(1,.25,.1),.006),.34),(.6,tone(880,.5,.18,(1,.2),.006),.22)]),alerta=seq(1.3,[(t,tone(f,.26,.4,(1,.45,.3,.12),.012),.42) for t,f in ((0,622),(.28,466),(.62,622),(.90,466))]),negado=seq(.35,[(0,tone(233,.13,.2,(1,.6,.35,.2),.006),.42),(.17,tone(220,.16,.2,(1,.6,.35,.2),.006),.42)]))
if W=="3": S=dict(toque=vidro(1175),toque2=vidro(1245),toque3=vidro(1109),confirmar=seq(.6,[(0,vidro(880,.07),.8),(.085,vidro(1319,.13),.9)]),voltar=seq(.4,[(0,vidro(988,.05),.7),(.075,vidro(659,.07),.7)]),
    turno=seq(1.4,[(0,filt(noisehit(.7,700,4200,r,9)*np.sin(np.pi*np.linspace(0,1,int(.7*SR)))**2,lp(3800)),.09),(.32,vidro(659,.25),.5),(.40,vidro(988,.25),.5),(.48,vidro(1319,.3),.5)]),alerta=seq(1.2,[(t,tone(f,.3,.12,(1,.25,.1),.008),.55) for t,f in ((0,784),(.17,740),(.5,784),(.67,740))]),negado=seq(.4,[(0,tone(330,.16,.07,(1,.3),.006),.7),(.12,tone(311,.24,.08,(1,.3),.006),.7)]))
if W=="l": S=dict(toque=mar(587,.055),toque2=mar(622,.055),toque3=mar(554,.055),confirmar=seq(.7,[(0,mar(587,.10),.8),(.10,mar(880,.15),.9)]),voltar=seq(.5,[(0,mar(659,.07),.75),(.09,mar(440,.09),.8)]),
    turno=seq(1.4,[(i*.085,mar(f,.2),.62) for i,f in enumerate((392,494,587,784))]+[(.34,tone(1568,.9,.22,(1,),.004),.10)]),alerta=seq(1.3,[(0,mar(466,.16),.9),(.16,mar(440,.16),.9),(.55,mar(466,.16),.9),(.71,mar(440,.2),.9)]),negado=seq(.45,[(0,mar(277,.08),.95),(.12,mar(262,.09),.95)]))
order=["toque","toque2","toque3","confirmar","voltar","negado","turno","alerta"]; T={"toque":-29,"toque2":-29,"toque3":-29,"voltar":-29,"confirmar":-26,"negado":-27,"turno":-24,"alerta":-22}
def loud(x): # volume do trecho mais forte de 120 ms
    y=filt(np.pad(x,2000),kweight); w=int(.12*SR); c=np.convolve(y**2,np.ones(w)/w,"same") if len(y)<200000 else y**2; return -.691+10*np.log10(c.max())
B=np.zeros(int(8*1.5*SR)); ir=room(.5 if W in "12" else 1.1,5000,7)
for i,k in enumerate(order):
    x=S[k]; x=np.pad(x,(0,int(1.42*SR)-len(x))) if len(x)<1.42*SR else x[:int(1.42*SR)]; y=verb(np.stack([x,x]),ir,.13,False).mean(0)
    y=y*10**((T[k]-loud(y))/20); y=y*min(1,.8/np.abs(y).max()); y=fades(y,.0005,.1)[0]; j=int(i*1.5*SR); B[j:j+len(y)]=y
    print(W,k,"pico %.2f"%np.abs(y).max(),flush=True)
save("ui_"+W,B)
