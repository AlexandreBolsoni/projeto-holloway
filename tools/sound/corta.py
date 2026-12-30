import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from lib import *
P=sys.argv[1]; T=0
for a,b in [("1","era1"),("2","era2"),("3","era3"),("l","free")]:
    w=wave.open(OUT+"/ui_"+a+".wav"); x=np.frombuffer(w.readframes(w.getnframes()),"<i2").reshape(-1,w.getnchannels()).mean(1)
    for i,n in enumerate("tap_1 tap_2 tap_3 confirm back denied turn alert".split()):
        s=x[int(i*1.5*SR):int((i+1)*1.5*SR)]; k=np.nonzero(np.abs(s)>12)[0]; e=min(len(s),(k[-1] if len(k) else 100)+400); s=s[:e].copy(); s[-300:]*=np.linspace(1,0,300); d=(s*1.4).clip(-32767,32767).astype("<i2")
        o=wave.open(f"{P}/{b}_{n}.wav","wb"); o.setnchannels(1); o.setsampwidth(2); o.setframerate(SR); o.writeframes(d.tobytes()); o.close(); T+=len(d)*2; print(b,n,"%.2fs"%(len(d)/SR),"pico %.2f"%(abs(d).max()/32768),end="; ")
print("\nMB",T/1048576)
