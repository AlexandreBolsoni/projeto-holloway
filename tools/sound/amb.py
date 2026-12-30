import sys; from lib import *
W=sys.argv[1]; r=rng(hash(W)%1000 if False else sum(map(ord,W))); C=343.0
NIV={"bed1":.16,"bed2":.13,"bed3":.16,"bedl":.22}.get(W,1)
def lfo(n,k,ph=0): return np.sin(TAU*k*np.arange(n)/n+ph)
def flow(L,spec,ch=2): # ruido em laco com timbre por faixa e volume lento
    n=int(L*SR); o=np.zeros((ch,n))
    for a,b,g,ks,dep in spec:
        env=np.ones(n)
        for i,k in enumerate(ks): env+=dep/len(ks)*lfo(n,k,r.uniform(0,6))
        env=np.clip(env,0,None)
        for c in range(ch): x=filt(r.standard_normal(n),bp(a,b,2)); o[c]+=x/x.std()*g*env
    return o*NIV
def motor(n,f0,t,harm,am=0,jit=.01):
    """motor com graves e batida; f0 por amostra"""
    j=filt(r.standard_normal(n),lp(6,1)); j/=j.std(); ph=np.cumsum(f0*(1+jit*j))/SR; o=np.zeros(n)
    for k,a in harm: o+=a*np.sin(TAU*k*ph+k*1.3)
    return o,ph
def flyby(d,t0,v,dist):
    n=int(d*SR); t=np.arange(n)/SR-t0; R=np.sqrt(dist**2+(v*t)**2); vr=v*v*t/R; return n,t,R,C/(C+vr),np.clip(v*t/(dist*1.6),-1,1)*.85
def pan(x,p): a=(p+1)*np.pi/4; return np.stack([x*np.cos(a),x*np.sin(a)])*1.2
def far(x,t60=2.4,wet=.4,br=3500,s=5): 
    y=np.concatenate([x,np.zeros((2,int(1.6*SR)))],1); return verb(y,room(t60,br,s),wet,loop=False)
# ---------------- fundos (30 s em laco)
if W=="bed1":
    X=flow(30,[(90,380,.55,(2,5,3),.55),(380,1100,.32,(3,7,4),.9),(1100,2600,.07,(4,9),.9)]); Y=np.zeros_like(X)
    for t,g,p in ((3.1,1,-.6),(3.7,.5,-.5),(12.4,.8,.6),(13.0,.35,.5),(13.3,.6,.62),(22.8,.9,-.2),(26.2,.45,.4)):
        n=int(2.2*SR); tt=np.arange(n)/SR; b=filt(r.standard_normal(n),bp(45,300,2)); b=b/b.std()*np.exp(-tt/.42)*np.clip(tt/.025,0,1)*np.clip((2.2-tt)/.3,0,1); put(Y,b,t,.62*g,p)
    X+=verb(Y,room(3.5,900,4),.6)
    n=X.shape[1]; k=np.zeros(n); k[r.integers(0,n,150)]=r.uniform(.3,1,150)*r.choice([-1,1],150); X+=filt(k,bp(900,3800,2))*3.0 # chiado de radio
    MO={"H":"....","O":"---","L":".-..","W":".--","A":".-","Y":"-.--"}; t=7.0; Z=np.zeros_like(X)
    for ch in "HOLLOWAY":
        for q in MO[ch]:
            d=.07 if q=="." else .21; nn=int(d*SR); tt=np.arange(nn)/SR; put(Z,np.sin(TAU*690*tt)*np.clip(tt/.006,0,1)*np.clip((d-tt)/.006,0,1),t,.085,.45); t+=d+.07
        t+=.15
    X+=verb(Z,room(1.2,2500,3),.3); save("bed_1",level(X,-31))
if W=="bed2":
    X=flow(30,[(70,260,.30,(2,3),.2),(260,900,.24,(3,5),.25),(900,3200,.10,(2,5),.3)]); n=X.shape[1]; t=np.arange(n)/SR
    for h,g in ((100,.10),(200,.07),(300,.035),(500,.012)): X+=g*.10*np.sin(TAU*h*t)
    Y=np.zeros_like(X)
    for t0,k in ((2.2,17),(9.6,24),(18.4,12),(20.2,20),(26.6,9)): # teletipo ao longe
        for i in range(k): put(Y,modes(.05,[(1450+r.uniform(-90,90),.6,.006),(2900,.35,.004),(620,.5,.009)])*r.uniform(.6,1),t0+i*.098+r.uniform(-.006,.006),.34,-.55)
        put(Y,modes(.35,[(2350,.4,.09),(3530,.16,.05)]),t0+k*.098+.08,.14,-.55)
    for t0,k in ((5.4,9),(14.6,13),(23.6,8)): # radio: murmurio sem palavra
        d=k*.17+.3; nn=int(d*SR); tt=np.arange(nn)/SR; s=np.zeros(nn); f0=118+10*np.sin(tt*3.1); ph=np.cumsum(f0)/SR; F1=430+190*np.sin(tt*11.3+k); F2=1350+480*np.sin(tt*8.1+1)
        for h in range(3,26): fh=h*f0; s+=np.sin(TAU*h*ph)*(np.exp(-((fh-F1)/130)**2)+.6*np.exp(-((fh-F2)/210)**2))
        s*=np.clip(np.sin(TAU*tt/.34)**2*1.3-.1,0,1); s+=r.standard_normal(nn)*.10; s=filt(np.tanh(s*1.6),bp(480,2500,4))*np.clip(tt/.02,0,1)*np.clip((d-tt)/.03,0,1); put(Y,s,t0,.15,.5)
    for i in range(6): # varredura do radar
        nn=int(1.7*SR); tt=np.arange(nn)/SR; s=np.sin(TAU*(420*tt+38*tt**2))*np.sin(np.pi*tt/1.7)**2; put(Y,s,1+i*5,.045,.1)
    X+=verb(Y,room(1.4,3600,3),.32); save("bed_2",level(X,-31))
if W=="bed3":
    X=flow(30,[(140,500,.26,(2,3),.35),(500,1600,.16,(3,5),.5),(1600,5200,.05,(2,7),.6)]); n=X.shape[1]; t=np.arange(n)/SR; w=TAU*np.round(np.array([146.8,220,293.7,440.5])*30)/30
    for i,q in enumerate(w): X+=np.stack([np.sin(q*t+lfo(n,3+i)*1.2),np.sin(q*t+lfo(n,4+i)*1.2)])*(.024/(1+i*.6))*(1+.6*lfo(n,2+i,i))
    Y=np.zeros_like(X); sc=[1318,1568,1760,2093,2349]
    for i in range(16): # pacotes de dados
        t0=r.uniform(0,30); p=r.uniform(-.7,.7); f=sc[r.integers(5)]
        for j in range(r.integers(2,6)): nn=int(.05*SR); tt=np.arange(nn)/SR; put(Y,np.sin(TAU*f*(1 if j%2 else 1.5)*tt)*np.sin(np.pi*tt/.05)**2,t0+j*.085,.060,p)
    for t0,p0 in ((6,-1),(19,1)): # drone passando macio
        nn=int(6*SR); tt=np.arange(nn)/SR; e=np.sin(np.pi*tt/6)**3; x,_=motor(nn,188-14*np.tanh((tt-3)*1.4),tt,[(1,.5),(2,.7),(3,.35),(4,.3),(6,.12)],jit=.006); y=pan(x*e*.11,p0*np.tanh((tt-3)*.8)*.8); put(Y,y,t0)
    X+=verb(Y,room(2.6,7000,3),.45); save("bed_3",level(X,-32))
if W=="bedl":
    n=int(32*SR); X=flow(32,[(110,420,.20,(2,3),.3),(420,1400,.10,(3,5),.6)]); t=np.arange(n)/SR
    for k,(ph,p) in enumerate(((0,-.5),(2.1,.5),(4.0,0))): # ondas: sobem, quebram e recuam
        cyc=[4,5,3][k]; s=((t*cyc/32+ph/6.28)%1); e=np.where(s<.38,(s/.38)**2.2,np.exp(-(s-.38)*5.2))*np.clip((1-s)/.08,0,1); a=filt(r.standard_normal(n),bp(280,1900,2)); h=filt(r.standard_normal(n),bp(1900,6500,2)); X+=pan((a/a.std()*e*.42+h/h.std()*e**1.6*.15),p)
    Y=np.zeros_like(X) # sinos de barco e cidade bem longe
    for t0,g in ((8,1),(8.9,.7),(23.5,.9)): put(Y,modes(3.2,[(830,.5,1.0),(1668,.28,.6),(2240,.18,.4),(3010,.08,.2)],att=.003),t0,.055*g,.5)
    X+=verb(Y,room(3,3500,3),.6); save("bed_l",level(X,-31))
# ---------------- passagens
if W=="ar1": # caca a helice
    n,t,R,dp,p=flyby(9,4.3,95,85); A=85/R; x,ph=motor(n,86*dp,t,[(k,1/k**.75*(1.25 if k%3==0 else 1)) for k in range(1,22)],jit=.006)
    o=np.zeros(n); ph0=ph
    for k in range(1,22): o+=np.sin(TAU*k*ph0+k*1.3)*(1/k**.75*(1.25 if k%3==0 else 1))*np.exp(-R*k*86/2.6e6)
    o*=1+.35*np.sin(TAU*ph0*.5); w=shaped(n,lambda f,q:bp(200,1500,2)(f)*np.interp(q,t+4.3,A),r); x=(np.tanh(o*.35)*.8+w*.10)*A**1.15
    save("ev_ar_1",level(fades(far(pan(x,p),2.2,.3,3200),.5,1.2),-21))
if W=="ar2" or W=="arl": # jato
    L=W=="arl"; n,t,R,dp,p=flyby(11 if not L else 12,4.6 if not L else 5,190 if not L else 150,170 if not L else 260); T0=4.6 if not L else 5; A=170/R if not L else 260/R; d=np.interp
    late=np.interp(t,[-9,0,.6,2,8],[.05,.45,1,.75,.08]); tt=t+T0
    def mag(f,q):
        a=d(q,tt,A); l=d(q,tt,late); D=d(q,tt,dp); return (l**1.1*hp(55,1)(f)*lp(260+900*a**2,1.2)(f)*1.6+a**1.6*bp(900*1,3600,2)(f/D)*.42)
    w=shaped(n,mag,r,2); wh,_=motor(n,2350*dp,t,[(1,.6),(1.52,.3)],jit=.002); cr=1+.35*np.clip(filt(r.standard_normal(n),bp(8,40,2))*9,-1,1)*late
    x=w*np.stack([np.cos((p+1)*np.pi/4),np.sin((p+1)*np.pi/4)])*1.3*cr+pan(wh*np.where(t<.2,A**2.2,A**3)*.05,p)
    save("ev_ar_"+("l" if L else "2"),level(fades(far(x,3,.3,3800),.8,1.6),-20 if not L else -21))
if W=="ar3": # jato furtivo
    n,t,R,dp,p=flyby(9,4.4,135,200); A=200/R; tt=t+4.4
    w=shaped(n,lambda f,q:(np.interp(q,tt,A)**1.2*bp(160,900,1.5)(f)+np.interp(q,tt,A)**2*bp(1200,4200,2)(f)*.20),r,2); s,_=motor(n,74*dp,t,[(1,1),(2,.6),(3,.35),(5,.2)],jit=.004); h,_=motor(n,610*dp,t,[(1,.5),(1.5,.35),(2,.2)],jit=.001)
    x=w*np.stack([np.cos((p+1)*np.pi/4),np.sin((p+1)*np.pi/4)])*1.3+pan(s*A**1.3*.35+h*A**1.7*.10,p); save("ev_ar_3",level(fades(far(x,3.2,.4,6000),.8,1.5),-22))
if W=="helil": # helicoptero
    n,t,R,dp,p=flyby(11,5.2,48,70); A=70/R; ph=np.cumsum(10.8*dp)/SR; s=ph%1; pul=np.exp(-s*9)*np.clip(s/.03,0,1); lo=filt(r.standard_normal(n),bp(70,420,2)); hi=filt(r.standard_normal(n),bp(500,2200,2)); u,_=motor(n,640*dp,t,[(1,.4),(2,.2),(3,.12)],jit=.002); th=np.sin(TAU*72*s*.093*0+TAU*64*(s/10.8))*np.exp(-s*7)
    x=(lo/lo.std()*pul*.5+hi/hi.std()*pul*.22*A+th*.9+u*.05*A+hi/hi.std()*.04)*A**1.1; save("ev_heli_l",level(fades(far(pan(x,p),1.8,.25,4000),.7,1.4),-22))
def buzina(fs,d,br,tab,att,name,wob=.002,gap=None,tg=-22):
    n=int((d+.6)*SR); t=np.arange(n)/SR; e=np.clip(t/att,0,1)**1.5*np.clip((d+.35-t)/.35,0,1)**1.5; o=np.zeros(n)
    for f,a in fs: o+=a*osc(tab,f*(t-.03*np.exp(-t/.09))+f*wob*np.sin(TAU*5.3*t)/5.3)
    o=np.tanh(o*1.2)*(1+.07*filt(r.standard_normal(n),lp(18,2))*20); o+=filt(r.standard_normal(n),bp(300,2400,2))*br; x=o*e
    if gap: x=np.concatenate([x[:int((d+.45)*SR)],np.zeros(int(gap*SR)),x])
    x=filt(np.concatenate([x,np.zeros(SR)]),lp(1700,1.5)); save(name,level(fades(far(pan(x*.5,.35),4.2,.75,2600),.01,1.0),tg))
TB=table([1,.8,.75,.6,.5,.36,.26,.18,.12,.08])
if W=="nav":
    buzina([(147,.55),(185,.5),(220,.22)],2.3,.05,TB,.22,"ev_nav_1")           # apito a vapor
    buzina([(123.5,.6),(155.6,.45)],1.5,.02,TB,.09,"ev_nav_2",gap=.5)           # dois toques
    buzina([(98,.6),(147,.35),(196,.25)],2.8,.01,table([1,.6,.5,.3,.2,.1]),.35,"ev_nav_3",.001)
    buzina([(110,.6),(164.8,.45),(220,.2)],2.6,.02,TB,.2,"ev_nav_l")
if W in("tq1","tq2","tq3"):
    k=int(W[2]); d=10; n=int(d*SR); t=np.arange(n)/SR; E=np.sin(np.pi*np.clip(t/d,0,1))**1.4; p=np.interp(t,[0,d],[-.75,.75]); near=E**1.5
    if k<3:
        x,ph=motor(n,(29 if k==1 else 37)*(1+.05*np.sin(TAU*t*.23)),t,[(h,1/h**.55*(1+.6*np.cos(h*1.9))) for h in range(1,26)],jit=.02); x=np.tanh(x*.45)*(1+.3*np.sin(TAU*ph*.5)); x=filt(x,hp(55,2))*.55+filt(r.standard_normal(n),bp(120,900,2))*.35
    else:
        x,ph=motor(n,310+36*np.sin(TAU*t*.11),t,[(1,.35),(2,.22),(3.01,.13),(.25,.6),(.5,.45)],jit=.004); x=x*.38+filt(r.standard_normal(n),bp(150,1200,2))*.4
    Y=np.stack([x*near,x*near]); st=.105 if k==1 else .085 if k==2 else .07; i=0; q=0.0
    while q<d-.3: # elos da esteira
        g=np.interp(q,t,near)*(1 if i%2 else .72)*r.uniform(.75,1.1); b=1 if k<3 else .5
        put(Y,modes(.11,[(520+r.uniform(-50,50),.55,.018),(1180+r.uniform(-90,90),.40,.012),(1930+r.uniform(-120,120),.26,.009),(3100,.10,.005)])*b+noisehit(.11,180,900,r,.022)*.16,q,.42*g,0,False); q+=st*r.uniform(.96,1.04); i+=1
    if k<3:
        for q in (2.1,3.9,5.0,6.6,7.7): # rangido
            dd=r.uniform(.22,.42); nn=int(dd*SR); tt=np.arange(nn)/SR; f=r.uniform(1050,1500); s=osc(T_HB,np.cumsum(f*(1+.10*np.sin(TAU*tt/dd*.8)+.012*np.sin(TAU*31*tt)))/SR)*np.sin(np.pi*tt/dd)**1.5; put(Y,s,q,.055*np.interp(q,t,near),0,False)
    Y=np.stack([Y[0]*np.cos((p+1)*np.pi/4),Y[1]*np.sin((p+1)*np.pi/4)])*1.3; save("ev_tq_%d"%k,level(fades(far(Y,1.3,.22,3600),.4,.9),-22))
