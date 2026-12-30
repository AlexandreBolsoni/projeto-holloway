import sys; from lib import *
W=sys.argv[1]; r=rng(5)
def ler(n,a,b,fi=.12,fo=.35):
    w=wave.open(OUT+"/"+n+".wav"); x=np.frombuffer(w.readframes(w.getnframes()),"<i2").reshape(-1,2).T/32768; return fades(x[:,int(a*SR):int(b*SR)],fi,fo)
if W=="ab": # abertura no tempo das cenas do jogo
    S=1.35; T=9*S; n=int(20.5*SR); X=np.zeros((2,n)); P=X.copy(); F=X.copy()
    for i in range(9): # batida em cada troca de cena
        put(P,drum(54+i*.8,1.5,r,.12,.35),i*S,.30+.022*i,0,False); put(P,noisehit(.5,1500,6500,r,.10),i*S,.012+.002*i,0,False)
        k=i%3; f=hz(m(["D4","F4","A4","D4","G4","Bb4","E4","A4","C#5"][i]))
        put(P,horn(f/2,.8,r) if k==0 else epiano(f,.9,r) if k==1 else glass(f*2,r,.6),i*S+.02,(.24,.26,.17)[k],(-.3,.2,.35)[k],False)
        for q in range(4): put(P,drum(96,.28,r,.25,.2),(i+q/4)*S,(.05+.012*i)*(1 if q%2==0 else .55),(-.3,.3)[q%2],False)
    for a,ns in ((0,"D2 A2 D3 F3"),(3*S,"G2 D3 G3 Bb3"),(6*S,"A2 E3 A3 D4")):
        for x in ns.split(): put(P,strings(hz(m(x)),3*S-.2,r,a=1.2,rel=.9),a,.11+.05*a/T,0,False)
    for x in "A4 E4 C#4".split(): put(P,strings(hz(m(x)),1.5*S,r,a=1.6,rel=.3),7.4*S,.12,0,False)
    c=int(1.3*SR); z=np.arange(c)/SR; sw=shaped(c,lambda f,q:bp(300+2400*np.clip(q/1.3,0,1)**2,900+6000*np.clip(q/1.3,0,1)**2,2)(f)*np.clip(q/1.3,0,1)**2.5,r,2); put(F,sw/np.abs(sw).max(),T-1.3,.20,0,False)
    put(F,ler("ev_tq_1",3.4,4.75),0,.95,0,False); put(F,ler("ev_tq_2",4.2,5.6),S,.95,0,False); put(F,ler("ev_tq_3",4.6,6.0),2*S,.95,0,False)
    put(F,ler("ev_ar_1",3.5,5.0),3*S,.8,0,False); put(F,ler("ev_ar_2",4.2,5.75),4*S,.62,0,False); put(F,ler("ev_ar_3",3.7,5.2),5*S,.75,0,False)
    for i,a in enumerate((.12,.12,.12)): put(F,ler("ev_nav_%d"%(i+1),a,a+1.42,.03),(6+i)*S,.72,0,False)
    ag=shaped(int(3*S*SR),lambda f,q:bp(300,2200,2)(f)*(.55+.45*np.sin(TAU*q/2.1)),r,2); put(F,fades(ag/np.abs(ag).max(),.4,.6),6*S,.10,0,False)
    # titulo
    put(P,drum(44,2.6,r,.22,.6),T,.85,0,False); put(P,noisehit(2.4,2500,9000,r,.55),T,.03,0,False); put(F,ler("ev_ar_2",3.9,11.5,.15,2.5),T-.15,.60,0,False)
    for x,g in (("D2",.24),("D3",.18),("A3",.17),("D4",.16),("F#4",.13),("A4",.10)): put(P,strings(hz(m(x)),5.4,r,a=.35,rel=2.6,v=6),T,g,0,False)
    for (t,x,d) in ((.35,"A3",.42),(.8,"D4",1.05),(1.9,"E4",.42),(2.35,"F#4",1.2),(3.6,"A4",2.4)): put(P,horn(hz(m(x)),d,r,.9),T+t,.30,-.15,False); put(P,horn(hz(m(x)-12),d,r,.9),T+t,.14,.2,False)
    X=verb(P,room(3.2,5200,3),.42,False)+verb(F,room(1.6,5000,4),.12,False); save("abertura",level(fades(X,.01,2.2),-19))
if W in "123l":
    n=int(5.6*SR); X=np.zeros((2,n)); ph={"1":"A3 D4 E4 F4","2":"B3 E4 F#4 G4","3":"E4 A4 B4 C5","l":"D4 G4 A4 B4"}[W].split(); ch={"1":"D2 D3 A3 F4","2":"E2 E3 B3 G4","3":"A2 A3 E4 B4","l":"G2 G3 D4 B4"}[W].split(); st=[.25,.60,1.15,1.5]
    put(X,drum({"1":56,"2":50,"3":44,"l":78}[W],1.8,r,.12,.4),.02,.42,0,False)
    for x in ch: put(X,strings(hz(m(x)),3.1,r,a=.7,rel=1.7,tab=T_STR if W in "1l" else T_WARM),.05,.15,0,False)
    for i,(t,x) in enumerate(zip(st,ph)):
        f=hz(m(x)); d=(.32,.5,.32,1.9)[i]
        y={"1":lambda:horn(f,d,r,.7),"2":lambda:epiano(f,d+.6,r),"3":lambda:glass(f*2,r,.8),"l":lambda:harp(f*2,r,2.4)}[W](); put(X,y,t,{"1":.30,"2":.34,"3":.22,"l":.32}[W],-.1,False)
        if W=="l": put(X,flute(f,d,r),t,.16,.15,False)
        if W=="3": put(X,lead(f,d,r),t,.13,.1,False)
    if W=="2": tt=np.arange(int(2*SR))/SR; put(X,np.sin(TAU*1180*tt)*np.exp(-tt/.45)*np.clip(tt/.01,0,1)*np.clip((2-tt)/.2,0,1),2.4,.07,.4,False)
    save("ini_"+W,level(fades(verb(X,room(2.6,5500,6),.4,False),.005,1.1),-20))
