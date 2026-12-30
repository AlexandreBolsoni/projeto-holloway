import sys; from lib import *
W=sys.argv[1]; r=rng(7)
CH={"Dm":"D3 A3 D4 F4","Bb":"Bb2 F3 Bb3 D4","F":"F2 C3 A3 C4 F4","C":"C3 G3 C4 E4","Gm":"G2 D3 Bb3 D4 G4","As":"A2 E3 A3 D4 E4","A":"A2 E3 A3 C#4 E4",
"Em":"E3 B3 E4 G4","Cj":"C3 G3 B3 E4","Am":"A2 E3 A3 C4 E4","Bs":"B2 F#3 B3 E4","B":"B2 F#3 A3 D#4","Am9":"A2 E3 B3 C4 G4","Fj":"F2 C3 A3 E4","C9":"C3 G3 D4 E4","Gs":"G2 D3 A3 B3 D4","Dm9":"D3 A3 E4 F4","Em7":"E3 B3 D4 G4","Es":"E3 A3 B3 E4",
"G":"G2 D3 B3 D4 G4","Cl":"C3 G3 D4 E4 F#4","Em9":"E3 B3 F#4 G4","D":"D3 A3 D4 F#4","Ds":"D3 A3 D4 G4","Am7":"A2 E3 G3 C4 E4"}
def notes(c): return [m(x) for x in CH[c].split()]
def mel(s,b): # "D4:2 -:1" em tempos
    o=[]; t=0
    for q in s.split():
        n,d=q.split(":"); d=float(d)
        if n!="-": o.append((t*b,m(n),d*b))
        t+=d
    return o
def mk(bpm,bars): b=60/bpm; return b,np.zeros((2,int(round(bars*4*b*SR))))
if W=="1":
    b,X=mk(60,16); P=X.copy(); L=X.copy(); prog=["Dm","Bb","F","C","Gm","Dm","As","A"]
    ML=["A3:1 D4:3 E4:1 F4:3","F4:2 E4:1 D4:5","C4:1 F4:3 G4:1 A4:3","G4:3 E4:1 C4:4","Bb4:3 A4:1 G4:2 D4:2","A4:3 G4:1 F4:4","-:2 D4:2 E4:2 G4:2","E4:3 D4:1 C#4:4"]
    for i,c in enumerate(prog):
        t=i*8*b; ns=notes(c)
        for j,k in enumerate(ns): put(P,strings(hz(k),8*b-.5,r,a=1.6,rel=2.2),t,.17 if j else .15)
        for j,q in enumerate([0,2,3,2,1,3,2,1]): # piano espacado
            if (i+j)%5!=4: put(L,piano(hz(ns[q%len(ns)]+(12 if j in(2,5) else 0)),b,r,.75),t+j*b+r.uniform(0,.015),.17*(1.1 if j==0 else .8),(-.35,.3)[j%2])
        for (tt,k,d) in mel(ML[i],b):
            if i in(0,1,2,3): put(L,horn(hz(k),d*.96,r),t+tt,.20,-.25)
            else: put(P,strings(hz(k+12 if i in(6,) else k),d*.95,r,a=.35,rel=.7,v=6),t+tt,.34); put(L,horn(hz(k-12),d*.95,r),t+tt,.09,-.25)
        put(L,drum(58,1.6,r,.05,.15),t,.20,.1); put(L,drum(58,1.6,r,.05,.15),t+7*b,.09,.1)
        if i>=4: # caixa marcial bem distante
            for bt in range(8):
                for s,g in ((0,1),(.5,.45),(.75,.6)) if bt%2 else ((0,.8),): put(P,noisehit(.16,900,4200,r,.035),t+(bt+s)*b,.012*g,.45)
    X=verb(P,room(3.4,4200,3),.55)+verb(L,room(2.8,4000,4),.42); tg=-20
if W=="2":
    b,X=mk(72,16); P=X.copy(); L=X.copy(); prog=["Em","Cj","Am","Bs","Em","Cj","Am","B"]
    ML=["B3:1 E4:3 F#4:1 G4:3","G4:2 F#4:1 E4:5","-:2 C5:2 B4:1 A4:3","-:2 F#4:3 E4:3","B4:3 A4:1 G4:4","-:4 E4:2 G4:2","A4:3 G4:1 E4:4","F#4:6 -:2"]
    for i,c in enumerate(prog):
        t=i*8*b; ns=notes(c)
        for k in ns[1:]: put(P,strings(hz(k),8*b-.4,r,a=1.9,rel=2,tab=T_WARM,v=4),t,.13)
        for j in range(16): # pulso
            n=int(.32*SR); tt=np.arange(n)/SR; f=hz(ns[0]); x=osc(T_SAW,f*tt)*.5+osc(T_SAW,2*f*tt*1.003)*.5; x=filt(x,lp(520+240*np.sin(TAU*(i*16+j)/128)**2,2))*np.exp(-tt/.13)*np.clip(tt/.006,0,1)*np.clip((.32-tt)/.05,0,1); put(L,x,t+j*b/2,.26*(1 if j%4==0 else .62),(-.15,.15)[j%2])
        for tt,k,d in mel(ML[i],b): put(L,epiano(hz(k),d,r),t+tt,.20)
        if i%2==0: # sonar
            n=int(2.6*SR); tt=np.arange(n)/SR; s=np.sin(TAU*1180*tt)*np.exp(-tt/.5)*np.clip(tt/.01,0,1)*np.clip((2.6-tt)/.3,0,1); put(P,s,t+6*b,.055,.5)
        for j in range(8): put(L,noisehit(.06,5000,10000,r,.012),t+(j+.5)*b,.010,.3)
        put(L,drum(52,.8,r,.05,.6),t,.22); put(L,drum(52,.8,r,.05,.6),t+4.5*b,.13)
    X=verb(P,room(3.6,5000,5),.6)+verb(echo(L,b*.75,.35,3,.22),room(1.8,4500,6),.28); tg=-20
if W=="3":
    b,X=mk(80,16); P=X.copy(); L=X.copy(); A=X.copy(); prog=["Am9","Fj","C9","Gs","Dm9","Fj","Em7","Es"]
    ML=["E4:1 A4:3 B4:1 C5:3","C5:2 B4:1 A4:5","-:4 G4:1 E5:3","D5:3 B4:1 G4:4","-:2 F4:1 A4:1 E5:4","C5:3 B4:1 A4:4","-:2 G4:2 B4:4","A4:3 B4:5"]
    for i,c in enumerate(prog):
        t=i*8*b; ns=notes(c)
        for k in ns: put(P,strings(hz(k),8*b-.3,r,a=2.2,rel=2.4,tab=table([1,.35,.12,.05]),v=5),t,.12); 
        for k in ns[-2:]: put(P,strings(hz(k+12),8*b-.3,r,a=3,rel=2.4,tab=table([1,.1,.2]),v=4),t,.035)
        up=ns[1:]+[ns[1]+12,ns[2]+12]
        for j in range(32):
            q=[0,2,4,1,3,2,4,3][j%8]
            if (j*7+i*3)%5==0: continue
            put(A,glass(hz(up[q%len(up)]+12),r,.35),t+j*b/4,.075*(1.15 if j%8==0 else .8)*(.7+.3*np.sin(TAU*(i*32+j)/128)),.55*np.sin(j*1.7))
        for tt,k,d in mel(ML[i],b): put(L,lead(hz(k),d*.92,r),t+tt,.13,.1)
        n=int(8*b*SR); tt=np.arange(n)/SR; f=hz(ns[0]-12 if ns[0]>45 else ns[0]); s=(np.sin(TAU*f*tt)+.35*np.sin(TAU*2*f*tt))*(.55+.45*np.exp(-((tt/b)%2)*1.4))*np.clip(tt/.02,0,1)*np.clip((8*b-tt)/.08,0,1); put(L,s,t,.10)
        for j in (0,3,4,7): put(L,drum(50,.5,r,.02,1.2),t+j*b,.16 if j in(0,4) else .08)
        for j in range(16): put(L,noisehit(.03,6500,12000,r,.007),t+(j+.5)*b/2,.011 if j%2 else .006,(-.4,.4)[j%2])
    X=verb(P,room(4,7000,8),.55)+verb(echo(A,b*.75,.45,4,.38),room(3,8000,9),.35)+verb(echo(L,b*1.5,.3,2,.18),room(2.6,6500,10),.3); tg=-20
if W=="l":
    b,X=mk(84,16); P=X.copy(); L=X.copy(); prog=["G","Cl","Em9","D","Cl","G","Am7","Ds"]
    ML=["D4:1 G4:3 A4:1 B4:3","B4:2 A4:1 G4:5","-:2 E5:3 D5:1 B4:2","A4:3 F#4:1 D4:4","-:1 E4:1 G4:1 D5:5","B4:3 A4:1 G4:4","C5:3 B4:1 A4:4","G4:3 A4:5"]
    for i,c in enumerate(prog):
        t=i*8*b; ns=notes(c); arp=ns+[ns[1]+12,ns[2]+12]
        for k in ns: put(P,strings(hz(k),8*b-.4,r,a=1.4,rel=2,tab=T_WARM if k<55 else T_STR,v=5),t,.13)
        for j in range(16):
            q=[0,2,3,1,4,3,2,3,0,2,4,3,1,3,2,4][j]
            put(L,harp(hz(arp[q%len(arp)]+(12 if arp[q%len(arp)]<57 else 0)),r),t+j*b/2+r.uniform(0,.008),.15*(1.15 if j%8==0 else .82),.5*np.sin(j*2.1))
        for tt,k,d in mel(ML[i],b): put(L,flute(hz(k+12) if i in(4,5) else hz(k),d*.94,r),t+tt,.135 if i not in(4,5) else .09,-.12)
        for j,g in ((0,1),(3,.5),(4,.8),(6.5,.45)): put(L,drum(82,.6,r,.16,.25),t+j*b,.16*g,.15)
        for j in range(16): put(L,noisehit(.07,4500,9000,r,.018),t+j*b/2,.013 if j%2 else .007,-.4)
    X=verb(P,room(3,5200,11),.5)+verb(L,room(2.3,5500,12),.34); tg=-20
X=np.stack([filt(c,lambda f:hp(38,2)(f)*(1+.35*np.exp(-((np.log2(np.maximum(f,1)/900))**2)/2))) for c in X])
save("mus_"+W,level(X,tg))
