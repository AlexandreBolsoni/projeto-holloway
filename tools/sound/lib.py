import numpy as np, wave, os, sys
SR=44100; TAU=2*np.pi
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),"wav")
def rng(s): return np.random.default_rng(s)
def hz(m): return 440.0*2**((m-69)/12)
N={"C":0,"C#":1,"D":2,"D#":3,"Eb":3,"E":4,"F":5,"F#":6,"G":7,"G#":8,"A":9,"Bb":10,"B":11}
def m(s): return N[s[:-1]]+12*(int(s[-1])+1)
def filt(x,fn):
    n=x.shape[-1]; return np.fft.irfft(np.fft.rfft(x)*fn(np.fft.rfftfreq(n,1/SR)),n)
def lp(fc,o=4): return lambda f:1/np.sqrt(1+(f/fc)**(2*o))
def hp(fc,o=4): return lambda f:1/np.sqrt(1+(fc/np.maximum(f,1e-3))**(2*o))
def bp(a,b,o=3): return lambda f:lp(b,o)(f)*hp(a,o)(f)
def pink(n,r):
    X=np.fft.rfft(r.standard_normal(n)); f=np.fft.rfftfreq(n,1/SR); X/=np.sqrt(np.maximum(f,20)/20); x=np.fft.irfft(X,n); return x/x.std()
def adsr(n,a,rel,hold=None):
    t=np.arange(n)/SR; d=n/SR; e=np.clip(t/a,0,1); e=e*e*(3-2*e); q=np.clip((d-t)/rel,0,1); return e*q*q*(3-2*q)
def table(amps):
    ph=np.arange(4097)/4096*TAU; w=sum(a*np.sin(k*ph+0.7*k*k) for k,a in enumerate(amps,1)); return w/np.abs(w).max()
def osc(tab,ph): # ph em ciclos
    p=(ph%1.0)*4096; i=p.astype(np.int64); fr=p-i; return tab[i]*(1-fr)+tab[i+1]*fr
def put(buf,x,t,g=1.0,pan=0.0,loop=True):
    """soma mono (ou estereo) na faixa; em laco a cauda volta para o comeco"""
    i=int(round(t*SR)); a=(pan+1)*np.pi/4
    if x.ndim==1: x=np.stack([x*np.cos(a),x*np.sin(a)])*1.2
    n=buf.shape[1]
    if loop:
        idx=(i+np.arange(x.shape[1]))%n
        for s in range(0,x.shape[1],n): buf[:,idx[s:s+n]]+=x[:,s:s+n]*g
    else:
        e=min(n,i+x.shape[1]); 
        if e>i: buf[:,i:e]+=x[:,:e-i]*g
def room(t60=2.6,bright=5000,seed=1,pre=.018):
    r=rng(seed); n=int(SR*t60*1.3); t=np.arange(n)/SR; o=np.zeros((2,n))
    for a,b,q in ((60,400,1.0),(400,2000,.85),(2000,bright,.5)):
        x=np.stack([filt(r.standard_normal(n),bp(a,b)) for _ in range(2)]); o+=x*np.exp(-6.9*t/(t60*q))
    o*=np.clip(t/.03,0,1)**.5; o=np.concatenate([np.zeros((2,int(pre*SR))),o],1); return o/np.sqrt((o**2).sum(1).mean())
def verb(x,ir,wet=.35,loop=True):
    n=x.shape[1]; L=n if loop else n+ir.shape[1]
    k=np.zeros((2,L)); 
    for s in range(0,ir.shape[1],L): p=ir[:,s:s+L]; k[:,:p.shape[1]]+=p
    y=np.fft.irfft(np.fft.rfft(x,L)*np.fft.rfft(k),L); y=y[:,:n]; return x*(1-wet*.5)+y*wet
def echo(x,t,fb=.4,taps=4,wet=.35):
    y=x.copy(); d=int(t*SR); z=x
    for i in range(1,taps+1): z=np.roll(z,d,1)[::-1]*fb if False else np.roll(z[::-1],d,1)*(wet if i==1 else fb); y=y+z
    return y
def kweight(f): return hp(60,2)(f)*(1+.58*(f**2/(f**2+1500**2)))
def lufs(x):
    x=np.atleast_2d(x); y=np.stack([filt(c,kweight) for c in x]); b=int(.4*SR); k=max(1,y.shape[1]//b); p=np.array([(y[:,i*b:(i+1)*b]**2).mean(1).sum() for i in range(k)]); p=p[p>1e-7]
    if len(p)==0:return -99
    g=p[p>p.mean()*.1]; return -.691+10*np.log10(g.mean())
def level(x,target,peak=.84):
    x=x*10**((target-lufs(x))/20); p=np.abs(x).max()
    if p>peak: k=peak*.7; a=np.abs(x); s=np.sign(x); x=np.where(a>k,s*(k+(peak-k)*np.tanh((a-k)/(peak-k))),x)
    return x
def save(name,x):
    x=np.atleast_2d(x); d=(np.clip(x,-1,1)*32767).astype("<i2").T
    w=wave.open(os.path.join(OUT,name+".wav"),"wb"); w.setnchannels(x.shape[0]); w.setsampwidth(2); w.setframerate(SR); w.writeframes(d.tobytes()); w.close()
    print("%-16s %5.2fs LUFS %.1f pico %.2f"%(name,x.shape[1]/SR,lufs(x),np.abs(x).max()),flush=True)
def fades(x,a=.01,b=.05):
    x=np.atleast_2d(x).copy(); n=x.shape[1]; i=int(a*SR); j=int(b*SR); x[:,:i]*=np.linspace(0,1,i)**2; x[:,n-j:]*=np.linspace(1,0,j)**2; return x
def shaped(n,mag,r,ch=1,win=2048):
    """ruido com timbre que muda no tempo; mag(f[None],t[:,None]) -> ganho"""
    hop=win//4; fr=n//hop+5; w=np.hanning(win+1)[:-1]; f=np.fft.rfftfreq(win,1/SR); t=(np.arange(fr)*hop-win/2)/SR; M=mag(f[None,:],t[:,None]); out=[]
    for _ in range(ch):
        Z=(r.standard_normal((fr,len(f)))+1j*r.standard_normal((fr,len(f))))*M; X=np.fft.irfft(Z,win)*w; y=np.zeros(fr*hop+win)
        for i in range(fr): y[i*hop:i*hop+win]+=X[i]
        out.append(y[win:win+n]*np.sqrt(win)/8)
    return out[0] if ch==1 else np.stack(out)
# ---------- instrumentos
T_STR=table([1/k**1.25*np.exp(-k/9) for k in range(1,18)]); T_WARM=table([1/k**1.9 for k in range(1,9)]); T_HD=table([1,.55,.32,.14,.06,.03]); T_HB=table([1,.9,.8,.62,.45,.3,.2,.12,.07]); T_SAW=table([1/k*np.exp(-k/14) for k in range(1,28)])
def strings(f,d,r,a=1.1,rel=1.6,tab=T_STR,v=5):
    n=int((d+rel)*SR); t=np.arange(n)/SR; o=np.zeros((2,n)); e=adsr(n,a,rel)
    for i in range(v):
        p=(i/(v-1)*2-1)*.75; c=2**(r.uniform(-7,7)/1200); vr=r.uniform(4.6,5.6); vib=.0022*np.sin(TAU*vr*t+r.uniform(0,6))*np.clip(t/1.5,0,1)/vr/TAU*TAU
        x=osc(tab,f*c*(t+vib/6)+r.uniform(0,1)); an=(p+1)*np.pi/4; o+=np.stack([x*np.cos(an),x*np.sin(an)])
    return o*e/v*1.5
def horn(f,d,r,rel=.5):
    n=int((d+rel)*SR); t=np.arange(n)/SR; e=adsr(n,.14,rel)*(.82+.18*np.exp(-t/.5)); vib=.0035*np.sin(TAU*4.9*t)*np.clip((t-.5)/.8,0,1); ph=f*t+f*np.cumsum(vib)/SR; ph-=.006*f*np.exp(-t/.05)*.3
    b=np.clip(e,0,1)**2*.55; x=osc(T_HD,ph)*(1-b)+osc(T_HB,ph)*b; br=filt(r.standard_normal(n),bp(500,2500))*.012; return (x+br)*e
def piano(f,d,r,soft=.6):
    n=int(min(6,d+2.6)*SR); t=np.arange(n)/SR; o=np.zeros(n); B=.0004
    for k in range(1,11):
        fk=f*k*np.sqrt(1+B*k*k); 
        if fk>9000: break
        a=1/k**(1.25+soft)*(1+.25*np.sin(k*2.1)); dk=3.4*(220/f)**.35/(1+.42*(k-1))
        for q in (-.35,.35): o+=a*.5*np.sin(TAU*(fk+q*.6)*t+r.uniform(0,.5))*(.75*np.exp(-t/dk*2.6)+.25*np.exp(-t/dk))
    kn=filt(r.standard_normal(n)*np.exp(-t/.012),bp(150,1400))*.35; e=np.clip(t/.004,0,1)*np.clip((n/SR-t)/.5,0,1); return (o+kn)*e
def epiano(f,d,r):
    n=int((d+2.2)*SR); t=np.arange(n)/SR; I=1.5*np.exp(-t/.55)*(300/f)**.3; x=np.sin(TAU*f*t+I*np.sin(TAU*f*t))+.10*np.exp(-t/.09)*np.sin(TAU*f*14*t if f*14<11000 else TAU*f*7*t)
    e=np.exp(-t/1.5)*np.clip(t/.003,0,1)*np.clip((n/SR-t)/.5,0,1); tr=.13*np.sin(TAU*4.6*t); return np.stack([x*e*(1+tr),x*e*(1-tr)])*.8
def harp(f,r,dec=2.4):
    n=int(dec*1.7*SR); t=np.arange(n)/SR; o=np.zeros(n)
    for k in range(1,9):
        if f*k>9000: break
        o+=np.sin(TAU*f*k*(1+.00015*k*k)*t+k)*(abs(np.sin(np.pi*k*.27))/k**1.15)*np.exp(-t*(1+.55*k)/dec*1.6)
    return o*np.clip(t/.002,0,1)*np.clip((n/SR-t)/.3,0,1)*1.3
def glass(f,r,dec=.9):
    n=int(dec*2.6*SR); t=np.arange(n)/SR; x=np.sin(TAU*f*t+.9*np.exp(-t/.12)*np.sin(TAU*f*2*t))*np.exp(-t/dec)+.16*np.sin(TAU*f*3.01*t)*np.exp(-t/.16); return x*np.clip(t/.004,0,1)*np.clip((n/SR-t)/.2,0,1)
def flute(f,d,r,rel=.35):
    n=int((d+rel)*SR); t=np.arange(n)/SR; e=adsr(n,.11,rel); vib=.004*np.sin(TAU*5.2*t)*np.clip((t-.35)/.6,0,1); ph=TAU*(f*t+f*np.cumsum(vib)/SR); x=np.sin(ph)+.22*np.sin(2*ph)+.07*np.sin(3*ph); br=filt(r.standard_normal(n),bp(f*.9,f*3.2,2))*.10; return (x+br)*e*.8
def lead(f,d,r,rel=.9):
    n=int((d+rel)*SR); t=np.arange(n)/SR; e=adsr(n,.18,rel); vib=.003*np.sin(TAU*4.4*t)*np.clip((t-.5)/.8,0,1); ph=TAU*(f*t+f*np.cumsum(vib)/SR); return (np.sin(ph)+.3*np.sin(2*ph+.5*np.sin(ph))+.1*np.sin(4*ph)*np.exp(-t/.4))*e*.75
def drum(f=70,d=.9,r=None,noise=.2,drop=.5):
    n=int(d*SR); t=np.arange(n)/SR; ph=TAU*np.cumsum(f*(1+drop*np.exp(-t/.03)))/SR; x=(np.sin(ph)+.45*np.sin(ph*1.5)*np.exp(-t/.1)+.3*np.sin(ph*1.98)*np.exp(-t/.07))*np.exp(-t/(d*.28)); x+=filt((r or rng(1)).standard_normal(n),bp(120,900))*np.exp(-t/.03)*noise*3; return x*np.clip(t/.002,0,1)*np.clip((d-t)/.05,0,1)
def noisehit(d,a,b,r,dec):
    n=int(d*SR); t=np.arange(n)/SR; x=filt(r.standard_normal(n),bp(a,b)); return x/x.std()*np.exp(-t/dec)*np.clip(t/.001,0,1)*np.clip((d-t)/.02,0,1)
def modes(d,ml,r=None,att=.0006):
    n=int(d*SR); t=np.arange(n)/SR; x=sum(a*np.sin(TAU*f*t+i)*np.exp(-t/dc) for i,(f,a,dc) in enumerate(ml)); return x*np.clip(t/att,0,1)*np.clip((d-t)/.01,0,1)
