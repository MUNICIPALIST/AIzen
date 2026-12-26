# Общие части для сборки звуков. Запуск из папки, где лежат:
#   dl_sci/ и dl_imp/ — распакованные наборы Kenney «Sci-fi Sounds» и «Impact Sounds» (в git их нет),
#   snd_old/ — прежние звуки, по которым ровняется громкость, snd_new/ — сюда пишется результат.
# blender --background --factory-startup --python make.py
import aud,os,wave,numpy as np
S='dl_sci/Audio/'; OLD='g15/assets/audio/'; R=44100; rng=np.random.default_rng(7)
import subprocess,io
def rd(p):
    s=aud.Sound.file(p); d=s.data().astype(float); d=d.mean(axis=1) if d.ndim>1 else d
    r=int(s.specs[0]); return d if r==R else np.interp(np.arange(int(len(d)*R/r))*r/R,np.arange(len(d)),d)
def k(n,pitch=1.0,start=0.0,dur=None):
    x=rd((S if os.path.exists(S+n+'.ogg') else 'dl_imp/Audio/')+n+'.ogg'); x=x[int(start*R):]
    if pitch!=1: x=np.interp(np.arange(int(len(x)/pitch))*pitch,np.arange(len(x)),x)
    x=x/max(abs(x).max(),1e-9)
    return x if dur is None else env(x[:int(dur*R)],dur)
def env(x,dur,curve=2.0):
    n=len(x); return x*np.clip(1-np.arange(n)/n,0,1)**curve
def filt(x,lo=0,hi=1e9):
    F=np.fft.rfft(x); f=np.fft.rfftfreq(len(x),1/R); g=np.ones_like(f)
    if lo: g*=1/(1+(lo/np.maximum(f,1e-3))**4)
    if hi<R: g*=1/(1+(f/hi)**4)
    return np.fft.irfft(F*g,len(x))
def mix(dur,*L):
    y=np.zeros(int(dur*R))
    for x,g,at in L:
        i=int(at*R); m=min(len(x),len(y)-i); y[i:i+m]+=x[:m]*g
    return y
def rms(x,w=.05):
    w=int(R*w); return max(np.sqrt(np.mean(x[i:i+w]**2)) for i in range(0,max(len(x)-w,1),w//2))
def ear(x):
    F=np.fft.rfft(x); f=np.fft.rfftfreq(len(x),1/R)**2
    g=12194**2*f*f/((f+20.6**2)*np.sqrt((f+107.7**2)*(f+737.9**2))*(f+12194**2))*1.259
    return np.fft.irfft(F*g,len(x))
def put(name,y,loop=False,drive=1.0,out='snd_new/'):
    old=rd(OLD+name+'.wav') if not os.path.exists('snd_old/'+name+'.wav') else rd('snd_old/'+name+'.wav')
    if not loop: # короткое затухание, чтобы не щёлкало в конце
        f=min(int(.015*R),len(y)//4); y=y.copy(); y[-f:]*=np.linspace(1,0,f)
    y=y-y.mean(); y=np.tanh(y/max(abs(y).max(),1e-9)*drive)
    m=(lambda x:np.sqrt(np.mean(x**2))) if loop else rms
    plain=m(old)/max(m(y),1e-9); want=m(old)*np.clip(m(ear(old))/max(m(ear(y)),1e-9)/plain,.5,1.6)
    y*=want/max(m(y),1e-9)
    p=abs(y).max()
    if p>.95: # пик мягко прижать, громкость сохранить как можно ближе
        for _ in range(6):
            y=np.tanh(y/.95)*.95; y*=want/m(y)
            if abs(y).max()<=.97: break
        y=np.clip(y,-.97,.97)
    w=wave.open(out+name+'.wav','wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((y*32767).astype('<i2').tobytes()); w.close()
    print('%-16s было %.3f ухо %.3f | стало %.3f ухо %.3f пик %.2f'%(name,m(old),m(ear(old)),m(y),m(ear(y)),abs(y).max()))
def loop(x,dur,start=.5,fade=.5):
    a=int(start*R); n=int(dur*R); f=int(fade*R); y=x[a:a+n].copy(); assert len(x)>=a+n+f,(len(x)/R)
    t=np.linspace(0,1,f); y[:f]=y[:f]*np.sqrt(t)+x[a+n:a+n+f]*np.sqrt(1-t); return y
